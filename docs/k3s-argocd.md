# Migrating the backend to k3s + Argo CD (GitOps)

Before: GitHub Actions pushed releases to the server (SSM Run Command, `docker compose`).
After: the server pulls. Argo CD on k3s watches `k8s/pfa2` on `develop`; CD only
commits the new image tag there.

```
push to develop ─► Backend CI: test, build, push ghcr.io/.../pfa2-backend:<sha>
                ─► Backend CD: promote :latest, commit newTag=<sha> to k8s/pfa2
Argo CD (on k3s) ─► sees the commit ─► rolling update (maxUnavailable 0)
internet ─► NGINX :443 (TLS, certbot) ─► NodePort 30800 ─► backend pod ─► db (StatefulSet)
```

Same EC2 instance, same domain and certificate. Only the runtime changes.

Everything below runs on the server as `deploy` (SSM session, then `sudo -iu deploy`),
unless it says "laptop" or "GitHub". Run one block at a time and check the result.

**Downtime:** only in step 6, about 2 minutes.
**Rollback:** see the end. The Compose stack and its database volume are kept.

---

## 0. Merge the branch first

Argo CD and the clone below read `develop`, so merge the PR that adds `k8s/`
before starting. Merging is safe: nothing changes on the server until
`DEPLOY_TARGET` is switched to `gitops` in step 8.

## 1. Preflight

```bash
free -h && df -h / && docker ps --format '{{.Names}}  {{.Status}}'
```

You want about 3 GB of free RAM (swap counts) and 8 GB of free disk.

Back up the database (also the data you restore in step 6):

```bash
cd /opt/pfa2 && docker exec pfa2-db sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists' > ~/pfa2-backup-pre-k3s.sql && ls -lh ~/pfa2-backup-pre-k3s.sql
```

## 2. Install k3s

Traefik and the built-in load balancer are off: host NGINX keeps doing TLS.

```bash
curl -sfL https://get.k3s.io | INSTALL_K3S_CHANNEL=stable INSTALL_K3S_EXEC="--disable=traefik --disable=servicelb --write-kubeconfig-mode=600" sh -
```

Give `deploy` its own kubeconfig:

```bash
mkdir -p ~/.kube && sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config && sudo chown deploy:deploy ~/.kube/config && chmod 600 ~/.kube/config && echo 'export KUBECONFIG=$HOME/.kube/config' >> ~/.bashrc && export KUBECONFIG=$HOME/.kube/config
```

```bash
kubectl get nodes -o wide
```

Expect one node, `Ready`.

## 3. Secrets (from the files already on the server, never into git)

```bash
kubectl create namespace pfa2
```

`.env` → `pfa2-env` (lines must be plain `KEY=value`, no `export`, no quotes):

```bash
grep -cE '^export |="|='"'" /opt/pfa2/.env
```

must print `0`. Then:

```bash
kubectl -n pfa2 create secret generic pfa2-env --from-env-file=/opt/pfa2/.env
```

Firebase service account → `pfa2-firebase` (mounted at `/app/credentials`, same path as with Compose):

```bash
kubectl -n pfa2 create secret generic pfa2-firebase --from-file=/opt/pfa2/credentials/
```

Registry credentials, only if Docker is logged in to GHCR on this server:

```bash
grep -q ghcr.io ~/.docker/config.json && kubectl -n pfa2 create secret generic ghcr-pull --type=kubernetes.io/dockerconfigjson --from-file=.dockerconfigjson=$HOME/.docker/config.json || echo "no GHCR login: fine if the package is public"
```

```bash
kubectl -n pfa2 get secrets
```

## 4. Read-only repo access for Argo CD

```bash
ssh-keygen -t ed25519 -N "" -f ~/.ssh/argocd_pfa2 -C argocd-pfa2 && cat ~/.ssh/argocd_pfa2.pub
```

**GitHub:** repo → Settings → Deploy keys → Add deploy key. Title `argocd-pfa2`,
paste the `.pub` line, leave "Allow write access" **unticked**.

Clone the manifests with that key:

```bash
GIT_SSH_COMMAND="ssh -i ~/.ssh/argocd_pfa2 -o StrictHostKeyChecking=accept-new" git clone --depth 1 --branch develop git@github.com:haddarhazem/PFA2.git /opt/pfa2/repo && ls /opt/pfa2/repo/k8s
```

## 5. Install Argo CD and register the app

```bash
kubectl apply -k /opt/pfa2/repo/k8s/argocd --server-side --force-conflicts
```

```bash
kubectl -n argocd rollout status deploy/argocd-server --timeout=5m && kubectl -n argocd rollout status deploy/argocd-repo-server --timeout=5m
```

Give Argo CD the deploy key:

```bash
kubectl -n argocd create secret generic repo-pfa2 --from-literal=type=git --from-literal=url=git@github.com:haddarhazem/PFA2.git --from-file=sshPrivateKey=$HOME/.ssh/argocd_pfa2 && kubectl -n argocd label secret repo-pfa2 argocd.argoproj.io/secret-type=repository
```

Register the application. From here on, Argo CD owns `k8s/pfa2`:

```bash
kubectl apply -f /opt/pfa2/repo/k8s/argocd/application.yaml
```

Watch it come up. PostgreSQL first (sync wave 0), then the backend (wave 1).
The first backend start downloads models, which takes up to 3 minutes:

```bash
kubectl -n pfa2 get pods -w
```

Stop with Ctrl+C once `postgres-0` and `backend-…` are both `1/1 Running`.

```bash
curl -s http://127.0.0.1:30800/api/v1/health; echo
```

The new stack is healthy, still on an empty database. Production traffic
still goes to Compose.

## 6. Cut-over (about 2 minutes of downtime)

Stop the Compose backend, so nothing writes to the old database any more:

```bash
cd /opt/pfa2 && docker compose -f docker-compose.prod.yml stop backend
```

Fresh dump, restored into PostgreSQL on k3s (`--clean` replaces the empty tables):

```bash
docker exec pfa2-db sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists' > ~/pfa2-cutover.sql && kubectl -n pfa2 exec -i postgres-0 -- sh -c 'psql -q -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < ~/pfa2-cutover.sql
```

Restart the backend pod so it reconnects to the restored data. A deleted pod
is replaced by the Deployment, and Argo CD sees no drift:

```bash
kubectl -n pfa2 delete pod -l app.kubernetes.io/name=backend && kubectl -n pfa2 rollout status deploy/backend --timeout=5m
```

Point NGINX at the NodePort:

```bash
F=$(sudo grep -rl "proxy_pass http://127.0.0.1:8000" /etc/nginx/sites-enabled/ /etc/nginx/conf.d/ 2>/dev/null | head -1) && echo "$F" && sudo sed -i 's|proxy_pass http://127.0.0.1:8000;|proxy_pass http://127.0.0.1:30800;|' "$F" && sudo nginx -t && sudo systemctl reload nginx
```

```bash
curl -s https://invoicesapp.software/api/v1/health; echo
```

Then sign in on the app and open an invoice: your data should be there.

Stop the old database too. Its volume `pfa2_postgres_data` is kept for rollback:

```bash
docker compose -f docker-compose.prod.yml stop db
```

## 7. Monitoring follows the backend

Prometheus now scrapes the NodePort through `host.docker.internal`:

```bash
cp /opt/pfa2/repo/deploy/monitoring/prometheus/prometheus.yml /opt/pfa2/monitoring/prometheus/prometheus.yml && cp /opt/pfa2/repo/deploy/docker-compose.monitoring.yml /opt/pfa2/ && docker compose -f docker-compose.prod.yml -f docker-compose.monitoring.yml up -d --no-deps prometheus
```

```bash
curl -s localhost:9090/api/v1/targets | grep -o '"job":"[^"]*"\|"health":"[^"]*"'
```

`pfa2-backend` should be `up` again.

## 8. Turn on GitOps deploys

**GitHub:** repo → Settings → Secrets and variables → Actions → Variables:
set `DEPLOY_TARGET` to `gitops`.

The next push to `develop` that touches `backend/` builds an image. CD then
commits `deploy(k8s): backend <sha>` to `develop`, and Argo CD rolls it out.
If `develop` is a protected branch that blocks direct pushes, allow
`github-actions[bot]` to bypass the rule, or the commit step fails.

Rollback to an older release: Actions → Backend CD → Run workflow →
`image_tag = <old sha>`. It is a commit, so it is visible in git history too.

## 9. Argo CD UI (laptop)

Admin password (on the server; keep it out of chats and screenshots):

```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

Tunnel (laptop, PowerShell), and leave it open:

```powershell
aws ssm start-session --region eu-north-1 --target i-03916ade8d3fdecef --document-name AWS-StartPortForwardingSession --parameters portNumber=30443,localPortNumber=8443
```

Open https://localhost:8443 (self-signed certificate: accept the warning) and
log in as `admin`. After `terraform apply`, the same command is also available
as `terraform output -raw argocd_tunnel_command`.

## Useful commands

```bash
kubectl -n pfa2 get pods,svc,pvc
kubectl -n pfa2 logs deploy/backend -f --tail 20     # replaces docker logs pfa2-backend
kubectl -n argocd get applications                    # SYNC / HEALTH of the pfa2 app
kubectl top pods -A                                   # memory per pod (metrics-server ships with k3s)
```

## Rollback to Compose

```bash
F=$(sudo grep -rl "proxy_pass http://127.0.0.1:30800" /etc/nginx/sites-enabled/ /etc/nginx/conf.d/ | head -1) && sudo sed -i 's|proxy_pass http://127.0.0.1:30800;|proxy_pass http://127.0.0.1:8000;|' "$F" && sudo nginx -t && sudo systemctl reload nginx && cd /opt/pfa2 && docker compose -f docker-compose.prod.yml start db backend
```

Then set `DEPLOY_TARGET` back to `aws-ssm`. Data written while on k3s stays in
the k3s database; dump it from `postgres-0` first if you need it.
