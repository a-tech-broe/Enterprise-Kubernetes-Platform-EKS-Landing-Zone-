# Runbook

## First-time setup

You need an AWS account, administrator credentials for step 2, and a domain you control.

1. **Replace the placeholders.**
   - `platform.example.com` in `infra/terraform/platform/envs/*.tfvars` and `deploy/sample-app/*.yaml`
   - `111122223333` in `deploy/sample-app/values.yaml` (your AWS account ID)
   - Check the regions and CIDR ranges in the `.tfvars` files. All environments share one region, taken from the `AWS_REGION` variable below.

2. **Bootstrap the account.**

   ```sh
   cd infra/terraform/bootstrap
   terraform init
   terraform apply -var github_repository=OWNER/REPO
   ```

   The state for this step is a local file, `terraform.tfstate`. Keep it somewhere safe, or add an S3 backend that points at the new bucket and run `terraform init -migrate-state`.

3. **Configure GitHub.**
   - Add every value from the `github_variables` output as a repository variable, plus `ACME_EMAIL` for Let's Encrypt.
   - Create the environments `dev`, `qa`, `uat` and `prod`. **Add required reviewers to each one.** They are the approval step; without them, a push to `main` applies to dev straight away. Limit each environment to the `main` branch.
   - Allow GitHub Actions to push to `main` if the branch is protected. Deploys are commits.
   - Under Settings > Actions > General, allow GitHub Actions to create pull requests, for release-please.
   - Optional secrets: `SLACK_WEBHOOK_URL`, `INFRACOST_API_KEY`, and `ARGOCD_REPO_TOKEN` (a read-only token, required if the repository is private).

4. **Deploy.** Run the *Infrastructure* workflow for `dev`, review the plan in the job summary, and approve it.

5. **Delegate DNS.** Create an NS record for the environment's domain in the parent zone, using the `name_servers` output. TLS certificates are not issued until this resolves.

6. **Release the sample app.** Push a change under `apps/sample-app`. Until the first release, its pods fail to pull the placeholder tag `unreleased`.

If AWS rejects the GitHub sign-in with `Not authorized to perform sts:AssumeRoleWithWebIdentity`, the repository may use a different OIDC subject format. Set `github_subject_prefix` in bootstrap to match the `sub` claim shown in CloudTrail.

## Everyday tasks

**Promote a release.** Run the *Application* workflow with the app, target environment and image tag (the commit SHA).

**Open a shell on the management host.**

```sh
aws ssm start-session --target "$(terraform output -raw management_instance_id)"
sudo -i
kubectl get nodes
```

**Open Grafana or Argo CD.** Neither is public. On the management host, forward a port:

```sh
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
kubectl port-forward -n argocd svc/argo-cd-argocd-server 8443:443
```

Then, on your machine, tunnel to it (3000 for Grafana, 8443 for Argo CD):

```sh
aws ssm start-session --target INSTANCE_ID --document-name AWS-StartPortForwardingSession \
  --parameters portNumber=3000,localPortNumber=3000
```

The passwords are in the cluster:

```sh
kubectl get secret -n monitoring grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d
kubectl get secret -n argocd argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
```

**Run Ansible from your machine.** You need the AWS CLI, the Session Manager plugin and `jq`.

```sh
terraform -chdir=infra/terraform/platform output -json platform | jq '{platform: .}' > infra/ansible/platform.json
cd infra/ansible
pip install -r requirements.txt && ansible-galaxy collection install -r requirements.yml
AWS_REGION=us-east-1 ansible-playbook playbooks/site.yml -e @platform.json \
  -e platform_repo_url=https://github.com/OWNER/REPO.git -e platform_acme_email=you@example.com
```

**Upgrade Kubernetes.** Go one minor version at a time. Change `kubernetes_version` in the platform variables, `tools_kubectl_version` in the `tools` role and the image tag in `cluster-autoscaler.yaml.j2`, then run the *Infrastructure* workflow.

**Upgrade a chart.** Change its version in `infra/ansible/roles/platform/defaults/main.yml`. For the AWS Load Balancer Controller and Karpenter, also compare the IAM policies with the upstream release.

**Destroy an environment.** Run the *Destroy environment* workflow. Prod is protected: set `protect_from_deletion = false` and apply that first.

## Known limits

- All environments read `charts/web-service` from `main`, so a chart change reaches prod as soon as it merges.
- A deploy role can create IAM roles named after its environment and attach any policy to them. Add a permissions boundary if the people who can approve deploys should not have that power.
- Loki, Tempo and Prometheus each run a single replica. Logs and traces are stored in S3; metrics are on one EBS volume.
