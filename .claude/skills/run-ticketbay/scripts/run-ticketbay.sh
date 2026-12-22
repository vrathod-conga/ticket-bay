#!/usr/bin/env bash
# run-ticketbay.sh — install, start the database, migrate, seed an empty database, then run npm run dev.
# Usage: .claude/skills/run-ticketbay/scripts/run-ticketbay.sh [--port N] [--reseed] [--no-dev]
#   --reseed  wipe and reseed even if data exists (deletes every account, API key and order)
#   --no-dev  set everything up, but do not start the dev server
set -euo pipefail

PORT=3000; RESEED=0; DEV=1
while [ $# -gt 0 ]; do
  case "$1" in
    --port) PORT="${2:?--port needs a number}"; shift 2 ;;
    --reseed) RESEED=1; shift ;;
    --no-dev) DEV=0; shift ;;
    -h|--help) sed -n '2,5p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

cd "$(git rev-parse --show-toplevel)"
HERE=.claude/skills/run-ticketbay/scripts
step() { echo; echo "==> $*"; }

step "preflight"
if [ "$DEV" -eq 1 ]; then "$HERE/preflight.sh" --port "$PORT"; else "$HERE/preflight.sh" --no-dev; fi
MODE="$(node "$HERE/db-state.mjs" | sed -E 's/^mode=([a-z]+).*/\1/')"

if [ ! -d node_modules ]; then
  step "install dependencies"
  if [ "$MODE" = box ]; then npm ci; else npm install; fi
fi

if [ "$MODE" = host ]; then
  step "start Postgres (docker compose, waits until healthy)"
  npm run db:up
fi

step "migrate"
npm run db:migrate

STATE="$(node "$HERE/db-state.mjs")"
echo "$STATE"
case "$STATE" in
  *"db=0 events"*)
    step "seed (empty database)"
    npm run db:seed ;;
  *" events"*)
    if [ "$RESEED" -eq 1 ]; then
      step "reseed (--reseed: wipes every account, API key and order)"
      npm run db:seed
    else
      echo "==> seed skipped: the database already has data (accounts, API keys and orders kept). Use --reseed to wipe it."
    fi ;;
  *) echo "database not ready after migrate: $STATE" >&2; exit 1 ;;
esac

if [ "$DEV" -eq 1 ]; then
  step "npm run dev on http://localhost:$PORT"
  if [ "$MODE" = host ] && [ "$PORT" != 3000 ]; then
    export PORT BETTER_AUTH_URL="http://localhost:$PORT"
  fi
  exec npm run dev
fi
