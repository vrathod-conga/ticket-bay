---
name: run-ticketbay
description: "Start TicketBay from zero: database, demo data, logins. Use when the user says run TicketBay, start the app, set up TicketBay from scratch, fresh clone get it running, reset the database, reseed the demo data, what's the login, what's the admin password, sign-in fails with Invalid origin, or port 3000 is taken. Detects box or host, starts Postgres, migrates, seeds only an empty database, runs npm run dev, checks it answers, and prints the URLs and demo accounts. Never reseeds a database with data without the user's yes, never deletes the Postgres volume, never runs db:up inside the box. Not for finding why TicketBay behaves wrong (debug-runbook) or running the test suites."
---

# Run TicketBay

Get TicketBay serving at http://localhost:3000 with the demo data, and hand the user the logins. Run every script from the repo root.

## Steps

1. **Check the machine.** Run `.claude/skills/run-ticketbay/scripts/preflight.sh` (add `--port N` for another port). Done when it prints `preflight passed (box)` or `preflight passed (host)`. On `FAIL`, apply the fix its line names and run it again; if the fix is outside the repo (start Docker, `nvm use`), tell the user and stop.
2. **Decide on the seed.** Read the `info  mode=… db=…` line. `db=0 events`, `unmigrated` or `unknown` → seed. `db=N events` → keep the data, unless the user asked to reset or reseed: then ask once, "Reseed wipes every account, API key and order. Go?", and pass `--reseed` only after a yes. Done when you know whether to pass `--reseed`.
3. **Start it.** Run `.claude/skills/run-ticketbay/scripts/run-ticketbay.sh [--port N] [--reseed]` in the background (it ends in `npm run dev`, which never exits). For setup without a server, add `--no-dev`. Done when its output shows `==> npm run dev` and Next prints `Ready`.
4. **Prove it runs.** Run `.claude/skills/run-ticketbay/scripts/check-running.sh [--port N]`. Done when it prints `ok    8 events` and the login block.
5. **Report.** Give the user the block `check-running.sh` printed: the URLs, both accounts, the password `ticketbay-demo`, the discount codes. Only asked for the login? Give the block without starting anything.

## Box or host

| | Box (`DATABASE_URL` host is `db`) | Host |
|---|---|---|
| Postgres | the box's own, `db:5432`, always running | `npm run db:up` (docker-compose, volume `ticketbay-pg`) |
| Install | `npm ci` | `npm install` |
| Other port | on the host: `BOX_PORT=3100 ./box`; inside the app stays on 3000 | `--port 3100` sets `PORT` and `BETTER_AUTH_URL` together |
| Postgres port taken | cannot happen | `POSTGRES_PORT=5433` in `.env` and the same port in its `DATABASE_URL` |

Config: no `.env` is needed. The scripts and `npm run dev` read `.env`, then fill the gaps from `.env.example`.

## Gotchas

- **`npm run db:seed` truncates every account, session, API key and order.** Each `tb_…` key from Settings → Developers dies, and every MCP client or Hermes config using it gets `401`. Never reseed a database with data without the user's yes.
- **Never run `docker compose down -v`** unless the user asked to delete the data: it drops the `ticketbay-pg` volume. `npm run db:down` stops Postgres and keeps the data.
- **Never run `npm run db:up` inside the box.** The box has no Docker socket and does not need one. A connection error there means the `db` container is down: on the host, run `./box` again.
- **"Invalid origin" (403) at sign-in** means the address is not the one in `BETTER_AUTH_URL`. Open `http://localhost:<port>`, never `http://127.0.0.1:<port>`. On a port other than 3000 on the host, `BETTER_AUTH_URL` must match: use `--port`, never `PORT=` alone.
- **Never put a real secret in `.env`.** `BETTER_AUTH_SECRET` and `STRIPE_SECRET_KEY` are local-only values. The fake payment provider refuses `sk_live_` keys.
- **The seed is relative to the current hour.** Order dates, early-bird windows and code expiry move with the clock, and order numbers restart at TB-00001 on every reseed. A different date after a reseed is expected.
- **Port 3000 taken** usually means a dev server from an earlier run. Run `check-running.sh` first: if it passes, use that server instead of starting a second one. If it fails, the server belongs to the user's terminal: ask them to stop it (Ctrl-C there), then go back to step 1.
- **A 500 with `Can't resolve 'tw-animate-css'`** (or another package that is in `node_modules`) means the dev server started before `npm ci` finished and cached the miss. Restart the dev server; reinstalling changes nothing.

Last verified: 2026-12-22 in the box (Node 22.24.0)
