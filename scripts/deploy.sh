#!/usr/bin/env bash
set -euo pipefail
: "${APP_URL:?}" "${RENDER_DEPLOY_HOOK:?}" "${IMAGE:?}"
sha=${IMAGE##*:sha-}
[[ $sha =~ ^[0-9a-f]{40}$ ]]
curl -fsS --max-time 30 -X POST -G --data-urlencode "imgURL=$IMAGE" "$RENDER_DEPLOY_HOOK" >/dev/null
end=$((SECONDS+180))
while (( SECONDS < end )); do
  if curl -fsS --max-time 5 "${APP_URL%/}/version" | jq -e --arg sha "$sha" '.commit==$sha'; then
    curl -fsS "${APP_URL%/}/health" | jq -e '.status=="ok"'
    exit 0
  fi
  sleep 5
done
echo "Version attendue absente : $sha" >&2
exit 1
