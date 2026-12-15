#!/usr/bin/env bash
set -euo pipefail
net="excuses-net-$$"
db="db-$$"
app="api-$$"
pw=$(openssl rand -hex 16)
docker network create "$net"
cleanup(){
  docker rm -f "$app" "$db" >/dev/null 2>&1 || true
  docker network rm "$net" >/dev/null
}
trap cleanup EXIT
docker run -d --name "$db" --network "$net" --network-alias db -e POSTGRES_PASSWORD="$pw" -e POSTGRES_DB=excuses postgres:16-alpine
for i in {1..40}; do
  docker exec "$db" pg_isready -h 127.0.0.1 -U postgres && break
  sleep 1
done
docker run --rm --network "$net" -e PGPASSWORD="$pw" postgres:16-alpine psql -h db -U postgres -d excuses -Atc 'select 1' | grep -x 1
docker run -d --name "$app" --network "$net" -p 127.0.0.1::3000 -e DATABASE_URL="postgres://postgres:$pw@db:5432/excuses" excuses:ci
url="http://$(docker port "$app" 3000/tcp)"
docker exec "$app" whoami | grep -x node
curl -fsS --retry 20 --retry-delay 1 --retry-all-errors "$url/health" | jq -e '.status=="ok"'
curl -fsS "$url/version" | jq -e --arg sha "${GITHUB_SHA:-local}" '.commit==$sha'
curl -fsS "$url/excuses" | jq -e 'length>0'
curl -fsS "$url/excuses/random" | jq -e '.text | length>0'
