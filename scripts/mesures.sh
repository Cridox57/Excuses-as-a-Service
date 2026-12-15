#!/usr/bin/env bash
set -euo pipefail
docker version
# Image mono-étape conservant les outils de compilation.
sed '/^FROM node:24-alpine$/,$d;s/ && npm prune --omit=dev//' Dockerfile > "$RUNNER_TEMP/avant"
printf '%s\n' 'EXPOSE 3000' 'CMD ["node","dist/main.js"]' >> "$RUNNER_TEMP/avant"
docker build -f "$RUNNER_TEMP/avant" -t excuses:avant .
docker build --build-arg GIT_SHA="$GITHUB_SHA" -t excuses:ci .
before=$(docker image inspect excuses:avant --format '{{.Size}}')
after=$(docker image inspect excuses:ci --format '{{.Size}}')
echo "TAILLES $before $after"
test "$before" -gt "$after"
# Modification éphémère pour contrôler le cache de la couche des dépendances.
cp src/main.ts "$RUNNER_TEMP/main.ts"
trap 'cp "$RUNNER_TEMP/main.ts" src/main.ts' EXIT
echo '// Essai du cache' >> src/main.ts
docker build --progress=plain -t excuses:cache . 2>&1 | tee "$RUNNER_TEMP/build.log"
awk '/RUN npm ci$/ {id=$1} id && $1==id && /CACHED/ {ok=1} END {exit !ok}' "$RUNNER_TEMP/build.log"
echo "CACHE npm ci OK"
echo "VALIDATION $GITHUB_SHA"
bash scripts/smoke.sh
old=d992a542a89ac2fcbe0c9451c0927952c3e60f0e
image="ghcr.io/cridox57/excuses-as-a-service:sha-$old"
docker pull "$image"
docker tag "$image" excuses:ci
GITHUB_SHA="$old" bash scripts/smoke.sh
echo "RETOUR IMAGE GHCR $old OK"
