# env.sh — sourced by the other scripts: repo root, env lookup, box detection.
# Same order as scripts/local-env.ts: the environment, then .env, then .env.example.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
cd "$ROOT"

env_value() {
  local key="$1" f v
  if [ -n "${!key:-}" ]; then echo "${!key}"; return; fi
  for f in .env .env.example; do
    [ -f "$f" ] || continue
    v="$(grep -E "^${key}=" "$f" | tail -n 1 | cut -d= -f2-)"
    if [ -n "$v" ]; then echo "$v"; return; fi
  done
}

# The box (.devcontainer/compose.yaml) points DATABASE_URL at its own `db` container.
in_box() { [[ "$(env_value DATABASE_URL)" == *@db:* ]]; }
