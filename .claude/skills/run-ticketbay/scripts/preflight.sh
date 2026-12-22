#!/usr/bin/env bash
# preflight.sh — check what TicketBay needs before it starts: box or host, Node 22, Docker, free ports.
# Usage: .claude/skills/run-ticketbay/scripts/preflight.sh [--port N] [--no-dev]   (read-only; exit 1 on a blocker)
set -euo pipefail

PORT=3000; DEV=1
while [ $# -gt 0 ]; do
  case "$1" in
    --port) PORT="${2:?--port needs a number}"; shift 2 ;;
    --no-dev) DEV=0; shift ;;
    -h|--help) sed -n '2,3p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

cd "$(git rev-parse --show-toplevel)"
HERE=.claude/skills/run-ticketbay/scripts
FAIL=0
ok()  { echo "ok    $*"; }
bad() { echo "FAIL  $*"; FAIL=1; }

# Is something listening on this TCP port on localhost? (node, so it works on macOS and Linux)
port_busy() {
  node -e 'const s=require("net").connect({host:"127.0.0.1",port:+process.argv[1]});
    s.on("connect",()=>{s.end();process.exit(0)});s.on("error",()=>process.exit(1));' "$1"
}

command -v node >/dev/null || { echo "FAIL  node not found: install Node $(cat .nvmrc) (nvm use reads .nvmrc)"; exit 1; }
NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
if [ "$NODE_MAJOR" = "$(cat .nvmrc)" ]; then ok "node $(node -v)"
else bad "node $(node -v), need $(cat .nvmrc).x: run nvm use"; fi

STATE="$(node "$HERE/db-state.mjs")"
MODE="$(echo "$STATE" | sed -E 's/^mode=([a-z]+).*/\1/')"
echo "info  $STATE"

if [ "$MODE" = box ]; then
  ok "in the box: Postgres is db:5432, skip npm run db:up"
  [ "$DEV" -eq 0 ] || [ "$PORT" = 3000 ] || bad "in the box the app listens on 3000; change the outside port on the host with BOX_PORT=$PORT ./box"
else
  if command -v docker >/dev/null && docker info >/dev/null 2>&1; then ok "docker is running"
  else bad "docker is not running: start Docker Desktop or the Docker daemon"; fi
  PG_PORT="$(node -e 'for (const f of [".env", ".env.example"]) if (require("fs").existsSync(f)) process.loadEnvFile(f);
    console.log(process.env.POSTGRES_PORT || 5432)')"
  if port_busy "$PG_PORT" && ! docker compose ps --status running -q postgres 2>/dev/null | grep -q .; then
    bad "port $PG_PORT is taken by another Postgres: put POSTGRES_PORT=5433 in .env and the same port in its DATABASE_URL"
  else ok "postgres port $PG_PORT"; fi
fi

if [ "$DEV" -eq 0 ]; then ok "app port not checked (--no-dev)"
elif port_busy "$PORT"; then bad "port $PORT is taken (a dev server already running?): stop it, or use --port 3100"
else ok "app port $PORT is free"; fi

if [ "$FAIL" -eq 0 ]; then echo "preflight passed ($MODE)"; else echo "preflight failed"; exit 1; fi
