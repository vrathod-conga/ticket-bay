---
name: run-ticketbay
description: "Start TicketBay from zero: database, demo data, logins. Use when the user says run ticketbay, start the app, start the dev server, set up TicketBay from scratch or on a fresh clone, seed the demo data, reset the database, asks what the admin login or demo password is, or says localhost:3000 won't load or they can't sign in. Installs dependencies, starts Postgres (laptop) or uses the box's db container, migrates, seeds only an empty database, starts npm run dev and checks the storefront, the API and both demo sign-ins. Never reseeds a database that has data without the user's yes, since the seed deletes every account and API key. Not for wrong prices, refunds or failing tests: that is the debug-runbook skill."
---

# Run TicketBay

From a fresh clone to a running app the user can sign in to. The job ends when `check.sh` prints PASS and the user has the URL and the logins.

## Steps

1. **Prepare everything but the server.** Run `.claude/skills/run-ticketbay/scripts/run-ticketbay.sh`. It checks Node against `.nvmrc`, runs `npm ci` if `node_modules` is missing, starts Postgres with `npm run db:up` on a laptop (skips it in the box), runs `npm run db:migrate`, and runs `npm run db:seed` only if the database has no accounts and no orders. Done when it prints `READY`.
2. **Reseed only on request.** If the user asked to reset or reseed and step 1 said "already has data", run `.claude/skills/run-ticketbay/scripts/run-ticketbay.sh --reseed`, show the user its DRY RUN line (how many accounts, API keys and orders it deletes), and wait for a yes. Then run it with `--reseed --yes`. Done when it prints `READY` after `npm run db:seed`.
3. **Start the server.** Run `npm run dev` in the background (it never exits). If port 3000 is taken on a laptop, run `PORT=3100 BETTER_AUTH_URL=http://localhost:3100 npm run dev` instead and export the same `BETTER_AUTH_URL` for step 4. In the box, the port is fixed by `BOX_PORT` at box start: keep 3000 inside. Done when the dev server prints `Ready`.
4. **Check it.** Run `.claude/skills/run-ticketbay/scripts/check.sh`. Done when it prints `PASS`. On `FAIL`, its message names the cause; fix that, then run it again (at most 3 times, then report the output).
5. **Hand over.** Give the user this, with their port:

   ```
   Storefront  http://localhost:3000
   Dashboard   http://localhost:3000/admin
   Customer    anna@ticketbay.test / ticketbay-demo   (has orders under My orders)
   Admin       admin@ticketbay.test / ticketbay-demo   (the /admin dashboard)
   Stop        Ctrl-C the dev server; npm run db:down stops Postgres (laptop)
   ```

   Done when the user has the URLs and both logins.

To see what the database holds without changing it: `node .claude/skills/run-ticketbay/scripts/db-state.mjs` (prints `users`, `api_keys`, `events`, `orders`).

## Gotchas

- **Never reseed a database that has data without asking.** `npm run db:seed` runs `TRUNCATE orders, "user" CASCADE`: every account the user signed up, their sessions and their API keys (`tb_…`, used by MCP clients and Hermes) are gone, and order numbers restart at TB-00001. `docker compose down -v` deletes the whole volume: same rule.
- **Never run `npm run db:up` or `docker compose` inside the box.** The box has its own Postgres, the `db` container (`DATABASE_URL=…@db:5432`), and plain `./box` has no Docker. `run-ticketbay.sh` detects the box from that URL.
- **Never put real secrets in `.env`.** The values in `.env.example` are local-only and the scripts read it when there is no `.env`; you do not need to copy it. The fake payment provider refuses `sk_live_` keys.
- **Sign-in fails with "Invalid origin" (403):** the browser is on `http://127.0.0.1:<port>` or a port other than `BETTER_AUTH_URL`. Open `http://localhost:<port>`, the exact origin in `BETTER_AUTH_URL`.
- **Sign-in fails with 401 for the demo accounts:** the database was seeded and then someone deleted the accounts, or it was never seeded. Check with `db-state.mjs`; `users=0` means step 1 seeds it.
- **The demo data moves with the clock.** The seed places events and orders relative to the current hour, so an old seed shows events in the past and closed early-bird windows. Reseed (step 2) to get the 8 upcoming events back.
- **Port 5432 taken on a laptop** (another Postgres): `npm run db:up` fails to bind. Put `POSTGRES_PORT=5433` in `.env` and the same port in its `DATABASE_URL`.
- **Box on another port:** `BOX_PORT=3100 ./box` at box start; a running box keeps its port (see `.devcontainer/README.md`).

Last verified: 2026-12-13 with Claude Code (in the box: from empty node_modules and an empty db to PASS)
