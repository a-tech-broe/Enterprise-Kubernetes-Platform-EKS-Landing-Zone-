# Enterprise-Kubernetes-Platform-EKS-Landing-Zone-
A Fortune 500 company wants a reusable Kubernetes platform where developers only push code.  Everything else is automated.

**Status:** the code is complete and passes static checks, but it has not yet been applied to an AWS account. Start with the [runbook](docs/runbook.md).

## Layout

| Path | Contents |
| --- | --- |
| `infra/terraform/bootstrap` | Run once per AWS account: state bucket, lock table, GitHub OIDC roles, ECR |
| `infra/terraform/platform` | One environment: VPC, EKS, IAM, EFS, Route 53, CloudWatch, management host |
| `infra/terraform/modules` | Modules used by both |
| `infra/ansible` | Sets up the management host and installs everything inside the cluster |
| `charts/web-service` | Helm chart shared by all applications |
| `apps/<app>` | Application source and Dockerfile |
| `deploy/<app>` | Settings and image tag for each environment |
| `.github/workflows` | Pipelines: infrastructure, application, destroy, release |

## How it works

- **Private by default.** The Kubernetes API has no public endpoint. Ansible connects to the management host through SSM, so there are no SSH keys or open ports.
- **Terraform creates AWS resources, Ansible installs Helm charts.** For controllers such as Karpenter, Terraform creates the IAM roles and queues and Ansible installs the release.
- **Deploys go through git.** The app pipeline commits an image tag, Argo CD applies it, and Argo Rollouts shifts traffic. A high error rate or pods that never become ready return traffic to the old version, and the pipeline then reverts the commit.
- **Images are built once** and promoted from dev to prod by tag.
- **Two autoscalers, separate jobs.** Cluster Autoscaler scales the small tainted node group that runs core controllers. Karpenter scales everything else.

## Adding an application

1. Add `apps/<app>/` with a Dockerfile that has a `test` stage and builds for arm64. The app must listen on 8080, serve `/healthz` and `/readyz`, run as a non-root user, and expose `http_requests_total{code}` on `/metrics` for canary analysis.
2. Copy `deploy/sample-app/` to `deploy/<app>/` and change the repository and host names.
3. Add the name to `applications` in `infra/terraform/bootstrap` and apply it to create the ECR repository.

After that, developers only push code.

## Original specification

GitHub

      │

GitHub Actions

      │

Terraform

      │

AWS

├── VPC
├── EKS
├── Managed Node Groups
├── IAM Roles
├── ECR
├── ALB Controller
├── Metrics Server
├── Cluster Autoscaler
├── Karpenter
├── EFS
├── EBS CSI
├── CloudWatch
└── Route53

Terraform provisions

* Enterprise VPC
* EKS Cluster
* Managed Node Groups
* IAM OIDC
* ECR
* Security Groups
* EFS
* KMS
* CloudWatch
* IAM Roles
* ALB Controller
* Cluster Autoscaler
* Karpenter
* ExternalDNS

Ansible configures

Provision a separate management EC2 server.

Install

* kubectl
* Helm
* AWS CLI
* eksctl
* ArgoCD CLI
* Prometheus CLI
* Grafana provisioning
* Terraform
* Docker

Then automatically

Deploy

* Prometheus
* Grafana
* Loki
* Tempo
* Alertmanager
* ArgoCD
* Cert Manager
* ExternalDNS
* NGINX Ingress
* Metrics Server

⸻

GitHub Actions

Pipeline 1
Terraform Validate

↓

Terraform Plan

↓

Approval

↓

Terraform Apply

↓

Run Ansible

↓

Verify Cluster

Pipeline 2

Application Deployment
Developer Push

↓

Build Docker Image

↓

Unit Tests

↓

Scan Image (Trivy)

↓

Push to ECR

↓

Update Helm Chart

↓

Deploy to EKS

↓

Smoke Test

↓

Slack Notification

Pipeline 3

Destroy Environment
Approval

↓

Terraform Destroy

↓

Cleanup

Bonus Enterprise Features

Add these to make your portfolio stand out:

* Multi-environment (Dev/QA/UAT/Prod)
* Terraform remote backend (S3 + DynamoDB)
* GitHub OIDC authentication (no AWS keys)
* Checkov security scans
* TFLint
* Trivy image scanning
* Dependabot
* Semantic versioning
* Reusable GitHub Actions workflows
* Terraform modules
* Dynamic Ansible inventory
* CloudWatch dashboards
* Cost estimation
* Automatic rollback
* Blue/Green deployment
* Canary deployment
* Slack or Microsoft Teams notifications
