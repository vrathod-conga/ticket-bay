#!/usr/bin/env node
// db-state.mjs — print the database state as one line: mode=<box|host> db=<unreachable|unmigrated|N events>.
// Usage: node .claude/skills/run-ticketbay/scripts/db-state.mjs   (run from the repo root; read-only)
// Reads DATABASE_URL like the npm scripts do: the environment, then .env, then .env.example.
import fs from "node:fs";
import { createRequire } from "node:module";

for (const file of [".env", ".env.example"]) if (fs.existsSync(file)) process.loadEnvFile(file);
const url = process.env.DATABASE_URL;
if (!url) {
  console.log("mode=unknown db=no-DATABASE_URL");
  process.exit(0);
}
const mode = new URL(url).hostname === "db" ? "box" : "host";

let pg;
try {
  pg = createRequire(process.cwd() + "/")("pg");
} catch {
  console.log(`mode=${mode} db=unknown (no node_modules yet)`);
  process.exit(0);
}

const client = new pg.Client({ connectionString: url, connectionTimeoutMillis: 3000 });
try {
  await client.connect();
} catch {
  console.log(`mode=${mode} db=unreachable`);
  process.exit(0);
}
try {
  const { rows } = await client.query("select count(*)::int as n from events");
  console.log(`mode=${mode} db=${rows[0].n} events`);
} catch {
  console.log(`mode=${mode} db=unmigrated`);
} finally {
  await client.end();
}
