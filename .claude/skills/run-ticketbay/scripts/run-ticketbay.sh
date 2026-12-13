#!/usr/bin/env bash
# run-ticketbay.sh — get TicketBay ready to serve: dependencies, Postgres, migrations, demo data.
# Usage: run-ticketbay.sh [--reseed [--yes]]   (--reseed alone is a dry run: it prints what it would delete)
set -euo pipefail
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
source "$(dirname "$SELF")/env.sh"
SKILL="$(dirname "$SELF")"

RESEED=0
YES=0
for a in "$@"; do
  case "$a" in
    --reseed) RESEED=1 ;;
    --yes) YES=1 ;;
    -h|--help) sed -n '2,3p' "$SELF"; exit 0 ;;
    *) echo "unknown argument: $a (usage: $0 [--reseed [--yes]])" >&2; exit 2 ;;
  esac
done
[ "$YES" -eq 0 ] || [ "$RESEED" -eq 1 ] || { echo "--yes only goes with --reseed" >&2; exit 2; }

step() { echo; echo "== $*"; }

step "1/5 Node"
major="$(node -p 'process.versions.node.split(".")[0]')"
[ "$major" = "$(cat .nvmrc)" ] || { echo "Node $major found, .nvmrc wants $(cat .nvmrc): run 'nvm use' first" >&2; exit 1; }
echo "node $(node -v)"

step "2/5 Dependencies"
if [ -d node_modules/next ] && [ -d node_modules/pg ]; then
  echo "node_modules present"
else
  echo "+ npm ci"; npm ci
fi

step "3/5 Postgres"
if in_box; then
  echo "in the box: using its own db container (no npm run db:up here)"
else
  docker info >/dev/null 2>&1 || { echo "Docker is not running: start Docker Desktop or the Docker Engine, then run this again" >&2; exit 1; }
  echo "+ npm run db:up"; npm run db:up
fi
node "$SKILL/db-state.mjs" --wait >/dev/null
echo "reachable at $(env_value DATABASE_URL | sed -E 's#^.*@##')"

step "4/5 Migrations"
echo "+ npm run db:migrate"; npm run db:migrate

step "5/5 Demo data"
state="$(node "$SKILL/db-state.mjs")"
get() { echo "$state" | grep "^$1=" | cut -d= -f2; }
users="$(get users)"; keys="$(get api_keys)"; orders="$(get orders)"
if [ "$users" = 0 ] && [ "$orders" = 0 ]; then
  echo "+ npm run db:seed (database is empty)"; npm run db:seed
elif [ "$RESEED" -eq 0 ]; then
  echo "database already has data: $users accounts, $keys API keys, $orders orders. Not reseeding."
elif [ "$YES" -eq 0 ]; then
  echo "DRY RUN: npm run db:seed would delete $users accounts (with their sessions), $keys API keys and $orders orders,"
  echo "then recreate the demo data. Run again with --reseed --yes to do it."
  exit 0
else
  echo "+ npm run db:seed (deleting $users accounts, $keys API keys, $orders orders)"; npm run db:seed
fi

url="$(env_value BETTER_AUTH_URL)"
echo
echo "READY. Start the server: npm run dev   (then: $SKILL/check.sh)"
echo "  storefront  $url"
echo "  dashboard   $url/admin"
echo "  customer    anna@ticketbay.test / ticketbay-demo"
echo "  admin       admin@ticketbay.test / ticketbay-demo"
