package main

import (
	"encoding/json"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func get(t *testing.T, h http.Handler, path string) *httptest.ResponseRecorder {
	t.Helper()
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, path, nil))
	return rec
}

func testHandler() http.Handler {
	return newHandler(slog.New(slog.NewTextHandler(io.Discard, nil)))
}

func TestStatusCodes(t *testing.T) {
	h := testHandler()
	for path, want := range map[string]int{
		"/":        http.StatusOK,
		"/healthz": http.StatusOK,
		"/readyz":  http.StatusOK,
		"/metrics": http.StatusOK,
		"/missing": http.StatusNotFound,
	} {
		if got := get(t, h, path).Code; got != want {
			t.Errorf("GET %s = %d, want %d", path, got, want)
		}
	}
}

func TestRootReportsVersion(t *testing.T) {
	var body map[string]string
	if err := json.Unmarshal(get(t, testHandler(), "/").Body.Bytes(), &body); err != nil {
		t.Fatal(err)
	}
	if body["version"] != version {
		t.Errorf("version = %q, want %q", body["version"], version)
	}
}

func TestMetricsCountOnlyAppRequests(t *testing.T) {
	h := testHandler()
	for _, path := range []string{"/", "/", "/missing", "/healthz"} {
		get(t, h, path)
	}

	body := get(t, h, "/metrics").Body.String()
	for _, want := range []string{
		`http_requests_total{code="200"} 2`,
		`http_requests_total{code="404"} 1`,
	} {
		if !strings.Contains(body, want) {
			t.Errorf("metrics missing %q in:\n%s", want, body)
		}
	}
}
