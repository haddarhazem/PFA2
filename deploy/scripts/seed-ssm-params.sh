#!/usr/bin/env bash
# One-time migration of the server's secrets into AWS SSM Parameter Store,
# where External Secrets (and a rebuilt server's cloud-init) read them.
#
# Run on the server as `deploy`, while Terraform has allow_secret_seeding=true:
#   bash /opt/pfa2/repo/deploy/scripts/seed-ssm-params.sh
#
# Writes (all SecureString, encrypted with the account's aws/ssm KMS key):
#   /pfa2/production/env/<KEY>              every line of /opt/pfa2/.env
#   /pfa2/production/firebase-service-account
#   /pfa2/staging/env/<KEY>                 same, with its OWN Postgres password and JWT secret
#   /pfa2/staging/firebase-service-account
#   /pfa2/argocd/deploy-key                 the read-only GitHub deploy key
# Values never appear on a command line: they are passed through files.
set -euo pipefail

REGION="${AWS_REGION:-eu-north-1}"
PREFIX="${PARAM_PREFIX:-/pfa2}"
ENV_FILE="${ENV_FILE:-/opt/pfa2/.env}"
FIREBASE_FILE="${FIREBASE_FILE:-/opt/pfa2/credentials/firebase-service-account.json}"
DEPLOY_KEY="${DEPLOY_KEY:-$HOME/.ssh/argocd_pfa2}"
export PATH="$PATH:/snap/bin"

command -v aws >/dev/null || { echo "Installing the AWS CLI"; sudo snap install aws-cli --classic; }

WORK=$(mktemp -d)
chmod 700 "$WORK"
trap 'rm -rf "$WORK"' EXIT

put() { # put <name> <file holding the value>
  aws ssm put-parameter --region "$REGION" --name "$1" --type SecureString \
    --tier Intelligent-Tiering --overwrite --value "file://$2" --output text --query Version >/dev/null
  echo "  wrote $1"
}

seed_env() { # seed_env <environment> <env file>
  local env=$1 file=$2 key value
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue ;; esac
    key=${line%%=*}
    value=${line#*=}
    printf '%s' "$value" > "$WORK/value"
    put "$PREFIX/$env/env/$key" "$WORK/value"
  done < "$file"
}

echo "Production"
seed_env production "$ENV_FILE"
sudo cat "$FIREBASE_FILE" > "$WORK/firebase.json"
put "$PREFIX/production/firebase-service-account" "$WORK/firebase.json"

echo "Staging (separate database password and JWT secret)"
OLD_PG=$(grep -E '^POSTGRES_PASSWORD=' "$ENV_FILE" | cut -d= -f2-)
NEW_PG=$(openssl rand -hex 24)
NEW_JWT=$(openssl rand -hex 32)
while IFS= read -r line || [ -n "$line" ]; do
  case "$line" in
    POSTGRES_PASSWORD=*) echo "POSTGRES_PASSWORD=$NEW_PG" ;;
    JWT_SECRET_KEY=*) echo "JWT_SECRET_KEY=$NEW_JWT" ;;
    DATABASE_URL=*) echo "${line//$OLD_PG/$NEW_PG}" ;;
    *) echo "$line" ;;
  esac
done < "$ENV_FILE" > "$WORK/staging.env"
seed_env staging "$WORK/staging.env"
# Staging shares the Firebase project (same service account): note it in the README.
put "$PREFIX/staging/firebase-service-account" "$WORK/firebase.json"

echo "Argo CD deploy key"
put "$PREFIX/argocd/deploy-key" "$DEPLOY_KEY"

echo
echo "Parameter names now in $PREFIX (values not shown):"
aws ssm get-parameters-by-path --region "$REGION" --path "$PREFIX" --recursive \
  --query 'Parameters[].Name' --output text | tr '\t' '\n' | sort
echo
echo "Done. Set allow_secret_seeding = false again and terraform apply."
