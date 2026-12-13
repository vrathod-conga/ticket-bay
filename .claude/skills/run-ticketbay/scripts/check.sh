#!/usr/bin/env bash
# check.sh — is the running dev server healthy? Storefront, API, and a demo sign-in. Read-only.
# Usage: check.sh   (waits up to 90 s for the server to answer at BETTER_AUTH_URL)
set -euo pipefail
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
source "$(dirname "$SELF")/env.sh"
case "${1:-}" in -h|--help) sed -n '2,3p' "$SELF"; exit 0 ;; "") ;; *) echo "usage: $0" >&2; exit 2 ;; esac

url="$(env_value BETTER_AUTH_URL)"
fail() { echo "FAIL: $*" >&2; exit 1; }

echo "== waiting for $url"
for i in $(seq 1 45); do
  curl -fsS -o /dev/null "$url/" 2>/dev/null && break
  [ "$i" -lt 45 ] || fail "nothing answers at $url: is npm run dev running, on the port in BETTER_AUTH_URL?"
  sleep 2
done
echo "storefront answers"

events="$(curl -fsS "$url/api/v1/events" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const j=JSON.parse(s);process.stdout.write(String((Array.isArray(j)?j:j.events??[]).length))})')"
[ "$events" -gt 0 ] || fail "/api/v1/events lists no events: run run-ticketbay.sh (the seed did not run)"
echo "api lists $events events"

for email in anna@ticketbay.test admin@ticketbay.test; do
  code="$(curl -sS -o /dev/null -w '%{http_code}' -X POST "$url/api/auth/sign-in/email" \
    -H 'content-type: application/json' -H "origin: $url" \
    -d "{\"email\":\"$email\",\"password\":\"ticketbay-demo\"}")"
  [ "$code" = 200 ] || fail "sign-in as $email answered $code (401: account missing, reseed needed; 403: origin is not $url)"
  echo "sign-in ok: $email"
done
echo "PASS"
