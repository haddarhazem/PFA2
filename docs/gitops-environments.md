# Remote state, secrets in AWS, staging + production

Three upgrades on top of the k3s + Argo CD setup (docs/k3s-argocd.md):

| | Before | After |
|---|---|---|
| Terraform state | `terraform.tfstate` on one laptop, no locking | Encrypted, versioned S3 bucket with native locking. CI runs a **real plan** (read-only OIDC role, secret values denied) on every PR and checks for **drift** nightly |
| Server setup | k3s, Argo CD and secrets installed by hand | **cloud-init** does it all on a blank instance; Argo CD manages everything else from git (**app of apps**, Argo CD included); secrets live in **SSM Parameter Store** and reach the cluster through **External Secrets** |
| Environments | One, production | **staging** (every `develop` build, automatically) and **production** (only images that ran in staging, through **Promote to production**, approval required) |

```
develop push -> CI builds image:<sha> -> CD commits it to overlays/staging -> Argo CD -> staging
Promote to production (approval) -> commits the same <sha> to overlays/production -> Argo CD -> production
SSM Parameter Store (/pfa2/<env>/...) -> External Secrets (instance role) -> Kubernetes Secrets
```

**Merge first, then run Part D soon after:** once this is on `develop`, the hand-made `pfa2`
Application still points at the old path `k8s/pfa2` and shows a comparison error. Nothing is
deleted or restarted (Argo CD does not sync what it cannot render), and D1 fixes it.

Run the parts in order. **Laptop** = PowerShell in `C:\Dev\PFA2`; **server** = SSM
session as `deploy`. Production keeps serving throughout; nothing restarts it.

> **PowerShell quoting:** Windows PowerShell splits an argument that starts with `-` and contains
> a `.` (`-backend-config=backend.hcl` reaches Terraform as `-backend-config=backend` + `.hcl`).
> Wrap such arguments in single quotes, as the commands below do.

---

## Part A: remote state (laptop)

**A1. Create the state bucket** (once per AWS account):
```powershell
cd C:\Dev\PFA2\infra\terraform\bootstrap; terraform init; terraform apply
```
Note the `state_bucket` output (`pfa2-tfstate-<account id>`).

**A2. Move the existing state into it.** Copy `backend.hcl.example` to `backend.hcl` and put the bucket name in it, then:
```powershell
cd C:\Dev\PFA2\infra\terraform\aws; terraform init '-backend-config=backend.hcl' -migrate-state
```
Answer `yes` to copy the state. Check it is complete:
```powershell
terraform state list
```
Keep the old local `terraform.tfstate` somewhere safe outside the repo for a week, then delete it.

**A3. Add to `terraform.tfvars`:**
```hcl
tf_state_bucket      = "pfa2-tfstate-<account id>"
allow_secret_seeding = true # part B only
```
```powershell
terraform plan
```
Expected: **only additions/updates in IAM** (`github_plan` role, `instance_params` policy). The
instance is **not** replaced (`user_data` is ignored on the running server). Then `terraform apply`.

**A4. GitHub** → Settings → Secrets and variables → Actions:
- Variables: `TF_STATE_BUCKET` = the bucket, `AWS_TF_PLAN_ROLE_ARN` = `terraform output -raw github_terraform_plan_role_arn`
- Secret: `TF_BUDGET_ALERT_EMAIL` = the email in your tfvars

## Part B: secrets into SSM Parameter Store (server)

```bash
cd /opt/pfa2/repo && GIT_SSH_COMMAND="ssh -i ~/.ssh/argocd_pfa2" git pull --ff-only && bash deploy/scripts/seed-ssm-params.sh
```
It prints the parameter names it wrote (never the values): `/pfa2/production/env/*`,
`/pfa2/staging/env/*` (own Postgres password and JWT secret), both Firebase keys and
`/pfa2/argocd/deploy-key`.

Back on the laptop, set `allow_secret_seeding = false` and `terraform apply` (removes the write permission).

**Seed before Part D.** An ExternalSecret whose parameters do not exist yet creates no Secret and
only retries at its next refresh (15 minutes). If the pods were already waiting, force a retry:
```bash
kubectl -n pfa2-staging annotate externalsecret pfa2-env pfa2-firebase force-sync=$(date +%s) --overwrite
```

## Part C: staging DNS and HTTPS

**C1. name.com:** add an `A` record `staging` → `56.228.112.245` (same IP as production).

**C2. Server:**
```bash
sudo cp /opt/pfa2/repo/deploy/nginx/staging.invoicesapp.software.conf /etc/nginx/sites-available/pfa2-staging && sudo ln -sf /etc/nginx/sites-available/pfa2-staging /etc/nginx/sites-enabled/pfa2-staging && sudo nginx -t && sudo systemctl reload nginx
```
Once `nslookup staging.invoicesapp.software` returns the IP:
```bash
sudo certbot --nginx -d staging.invoicesapp.software --redirect --non-interactive --agree-tos -m <your email>
```

## Part D: app of apps (server)

**D1. Hand the cluster to the root application:**
```bash
kubectl apply -f /opt/pfa2/repo/k8s/argocd/root.yaml && sleep 60 && kubectl -n argocd get applications
```
Expected within a few minutes: `root`, `argocd`, `external-secrets`, `platform`, `pfa2`,
`pfa2-staging`. The existing `pfa2` app is adopted (same name) and now reads
`k8s/pfa2/overlays/production`; its pods are not restarted.

**D2. The secret store can reach Parameter Store:**
```bash
kubectl get clustersecretstore aws-parameter-store
```
`STATUS Valid`, `READY True`.

**D3. Production secrets switch to External Secrets.** The two Secrets were created by hand
during the migration, so External Secrets does not own them yet:
```bash
kubectl -n pfa2 get externalsecret
```
If they are not `SecretSynced`, delete the hand-made copies. The running pods keep the values they
started with, and External Secrets recreates both Secrets within seconds:
```bash
kubectl -n pfa2 delete secret pfa2-env pfa2-firebase && sleep 20 && kubectl -n pfa2 get externalsecret,secret
```

**D4. Staging comes up** (first start pulls the image and loads the OCR models, ~3 minutes):
```bash
kubectl -n pfa2-staging get pods -w
```
If `postgres-0` waits on a missing `pfa2-env` Secret, the parameters were seeded after the first
sync: run the `force-sync` command from Part B. Then:
```bash
curl -s http://127.0.0.1:30801/api/v1/health; echo && curl -s https://staging.invoicesapp.software/api/v1/health; echo
```

**D5. Monitoring scrapes staging too:**
```bash
cp /opt/pfa2/repo/deploy/monitoring/prometheus/prometheus.yml /opt/pfa2/monitoring/prometheus/prometheus.yml && curl -s -X POST localhost:9090/-/reload && sleep 20 && curl -s localhost:9090/api/v1/targets | grep -o '"job":"[^"]*"\|"health":"[^"]*"'
```

## Part E: the release flow (GitHub)

1. Settings → Environments → `production` → **Required reviewers**: add yourself. Leave the
   `staging` environment (used by Backend CD) without reviewers, or every staging deploy waits. (On a free
   account this option only exists for public repositories.)
2. A push to `develop` touching `backend/` now ends with a `deploy(staging): backend <sha>` commit.
3. Actions → **Promote to production** → Run workflow (empty input = what staging runs) → approve.
   It commits `promote(production): backend <sha>`; Argo CD rolls production.
4. Rollback: same workflow with an older `image_tag`.

---

## Rebuilding the server from scratch

What a new instance gets with no manual step (`infra/terraform/aws/templates/`):
packages and hardening, k3s (pinned), the deploy key from Parameter Store, Argo CD, the root
application (which brings back External Secrets, the secret store, staging and production),
NGINX and Let's Encrypt for both domains.

```powershell
terraform apply '-replace=aws_instance.app'
```

Not covered yet, plan for it before replacing a server that holds real data:
- **PostgreSQL data** lives on the node's disk. Dump it first (`kubectl -n pfa2 exec postgres-0 -- pg_dump ...`)
  and restore after; automated S3 backups are the next improvement.
- **Monitoring** (Prometheus/Grafana) still runs in Docker on the current server and is not
  recreated; moving it into the cluster is the next step.
- Staging uses the same Firebase project as production (separate Postgres, separate accounts).
