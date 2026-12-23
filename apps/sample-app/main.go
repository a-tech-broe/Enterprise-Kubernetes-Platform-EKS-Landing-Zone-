// Command sample-app is a minimal HTTP service that shows what the platform
// expects from an application: health endpoints, Prometheus metrics, JSON logs
// and a graceful shutdown.
package main

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
)

// version is set at build time with -ldflags.
var version = "dev"

func newHandler(logger *slog.Logger) http.Handler {
	m := newMetrics()

	app := http.NewServeMux()
	app.HandleFunc("GET /{$}", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		if err := json.NewEncoder(w).Encode(map[string]string{
			"app":     "sample-app",
			"version": version,
		}); err != nil {
			logger.Error("write response", "error", err)
		}
	})

	// Probes and scrapes stay out of the request metrics, so that they cannot
	// hide user-facing errors during a canary analysis.
	root := http.NewServeMux()
	root.HandleFunc("GET /healthz", ok)
	root.HandleFunc("GET /readyz", ok)
	root.HandleFunc("GET /metrics", m.serve)
	root.Handle("/", m.instrument(app))
	return root
}

func ok(w http.ResponseWriter, _ *http.Request) {
	w.WriteHeader(http.StatusOK)
}

func run(logger *slog.Logger) error {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	addr := ":8080"
	if port := os.Getenv("PORT"); port != "" {
		addr = ":" + port
	}

	srv := &http.Server{
		Addr:              addr,
		Handler:           newHandler(logger),
		ReadHeaderTimeout: 5 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	errs := make(chan error, 1)
	go func() { errs <- srv.ListenAndServe() }()
	logger.Info("listening", "addr", addr, "version", version)

	select {
	case err := <-errs:
		return err
	case <-ctx.Done():
	}

	logger.Info("shutting down")
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	return srv.Shutdown(shutdownCtx)
}

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	if err := run(logger); err != nil && !errors.Is(err, http.ErrServerClosed) {
		logger.Error("server failed", "error", err)
		os.Exit(1)
	}
}
