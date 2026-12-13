#!/usr/bin/env node
// db-state.mjs — what is in the database DATABASE_URL names. Read-only.
// Usage: node db-state.mjs [--wait]   (--wait: retry for up to 60 s until Postgres answers)
// Prints key=value lines: reachable, migrated, users, api_keys, events, orders.
import fs from "node:fs";
import pg from "pg";

for (const file of [".env", ".env.example"]) if (fs.existsSync(file)) process.loadEnvFile(file);
const wait = process.argv.includes("--wait");

async function connect() {
  for (let i = 0; ; i++) {
    const client = new pg.Client({ connectionString: process.env.DATABASE_URL });
    try {
      await client.connect();
      return client;
    } catch (err) {
      if (!wait || i >= 30) {
        console.log("reachable=no");
        console.error(`db-state: cannot reach ${new URL(process.env.DATABASE_URL).host}: ${err.message}`);
        process.exit(1);
      }
      await new Promise((r) => setTimeout(r, 2000));
    }
  }
}

const client = await connect();
console.log("reachable=yes");
const count = async (table) => {
  const exists = await client.query("select to_regclass($1) as t", [`public."${table}"`]);
  if (!exists.rows[0].t) return null;
  return Number((await client.query(`select count(*)::int as n from "${table}"`)).rows[0].n);
};
const counts = { users: await count("user"), api_keys: await count("apikey"), events: await count("events"), orders: await count("orders") };
console.log(`migrated=${counts.events === null ? "no" : "yes"}`);
for (const [k, v] of Object.entries(counts)) console.log(`${k}=${v ?? 0}`);
await client.end();
