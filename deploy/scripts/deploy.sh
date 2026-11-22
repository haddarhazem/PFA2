#!/usr/bin/env bash
# Release a new backend image on the server, with health check and rollback.
#
# Used by .github/workflows/backend-cd.yml (over SSM or SSH), and can be run
# by hand on the server:
#   IMAGE_TAG=<commit-sha> bash deploy.sh
#
# Environment:
#   IMAGE_TAG   (required) image tag to deploy, normally the commit SHA
#   DEPLOY_DIR  (optional) directory holding docker-compose.prod.yml, default /opt/pfa2
#   GHCR_USER / GHCR_PAT (optional) only needed if the GHCR package is private
set -euo pipefail

: "${IMAGE_TAG:?IMAGE_TAG is required}"
DEPLOY_DIR="${DEPLOY_DIR:-/opt/pfa2}"
CONTAINER="pfa2-backend"
COMPOSE="docker compose -f docker-compose.prod.yml"

cd "$DEPLOY_DIR"

if [ -n "${GHCR_PAT:-}" ]; then
  # Token via stdin so it never appears in the process list
  echo "$GHCR_PAT" | docker login ghcr.io -u "${GHCR_USER:?GHCR_USER is required with GHCR_PAT}" --password-stdin
fi

PREV_TAG=$(cat .deployed_tag 2>/dev/null || echo "")
echo "Previous release: ${PREV_TAG:-none} -> new release: $IMAGE_TAG"

# 1. Pull while the old container keeps serving traffic
export IMAGE_TAG
$COMPOSE pull backend

# 2. Swap only the backend container (database untouched)
$COMPOSE up -d --no-deps backend

# 3. Wait for the Docker HEALTHCHECK (/api/v1/health also checks PostgreSQL)
STATUS="starting"
for i in $(seq 1 30); do
  STATUS=$(docker inspect -f '{{.State.Health.Status}}' "$CONTAINER" 2>/dev/null || echo "missing")
  [ "$STATUS" = "healthy" ] && break
  echo "Waiting for backend to become healthy ($i/30): $STATUS"
  sleep 10
done

if [ "$STATUS" != "healthy" ]; then
  echo "New release is unhealthy, last logs:"
  docker logs --tail 100 "$CONTAINER" || true
  if [ -n "$PREV_TAG" ]; then
    echo "Rolling back to $PREV_TAG"
    IMAGE_TAG="$PREV_TAG" $COMPOSE up -d --no-deps backend
  fi
  exit 1
fi

echo "$IMAGE_TAG" > .deployed_tag
echo "Deployed $IMAGE_TAG"

# 4. Remove only dangling layers; tagged releases stay available for rollback
docker image prune -f
