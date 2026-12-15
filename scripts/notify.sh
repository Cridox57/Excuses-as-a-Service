#!/usr/bin/env bash
set -eu
[[ -n ${WEBHOOK:-} ]] || { echo "Webhook Discord absent"; exit 0; }
link="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
curl -fsS -H 'Content-Type: application/json' --data "$(jq -nc --arg content "$1 $GITHUB_SHA $link" '{content:$content}')" "$WEBHOOK"
