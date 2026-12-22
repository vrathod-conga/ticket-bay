#!/usr/bin/env bash
# check-running.sh — confirm the dev server answers with the 8 demo events, then print the URLs and logins.
# Usage: .claude/skills/run-ticketbay/scripts/check-running.sh [--port N]   (read-only; waits up to 60 s)
set -euo pipefail

PORT=3000
while [ $# -gt 0 ]; do
  case "$1" in
    --port) PORT="${2:?--port needs a number}"; shift 2 ;;
    -h|--help) sed -n '2,3p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

BASE="http://localhost:$PORT"
BODY=""
for _ in $(seq 1 30); do
  BODY="$(curl -fsS "$BASE/api/v1/events" 2>/dev/null)" && break
  BODY=""
  sleep 2
done
[ -n "$BODY" ] || { echo "FAIL  no answer from $BASE/api/v1/events after 60 s: read the dev server output" >&2; exit 1; }

COUNT="$(printf '%s' "$BODY" | node -e 'let s = ""; process.stdin.on("data", (d) => (s += d)).on("end", () => {
  const j = JSON.parse(s); const list = Array.isArray(j) ? j : (j.events ?? j.data ?? []); console.log(list.length); })')"
if [ "$COUNT" = 8 ]; then echo "ok    $COUNT events from $BASE/api/v1/events"
else echo "FAIL  expected 8 events, got $COUNT: the database was changed or never seeded" >&2; exit 1; fi

cat <<INFO

TicketBay is running.
  Storefront  $BASE
  Dashboard   $BASE/admin
  Customer    anna@ticketbay.test / ticketbay-demo   (orders under My orders)
  Admin       admin@ticketbay.test / ticketbay-demo  (the /admin dashboard)
  Codes       WELCOME10, STUDENT15 work; CRAFT20 capped; SUMMER25 expired; LAUNCH50 inactive
Open localhost, never 127.0.0.1: sign-in there fails with "Invalid origin".
INFO
