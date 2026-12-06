// Runs every example in examples/**/*.sql on a real PostgreSQL 19 server
// and saves the exact results to generated/examples.json. The site shows
// these results, so every output on the site is real, not typed by hand.
//
// Usage: npm run examples            (every file; the real check)
//        npm run examples -- 5.16    (only examples/5.16.sql, while writing)
// Needs Docker Desktop running. Starts (or reuses) a throwaway container.
//
// Example file format:
//   -- @example <id>
//   SQL statements...
// Mark an example that is meant to fail with "error" after its id:
//   -- @example <id> error
// The run fails if an example errors without the mark, or succeeds with it.
// It also fails if a page uses <Sql id="..."> that no example defines.
//
// A "-- @setup" block runs once before the file's examples and is not shown
// anywhere. Use it for cluster-wide leftovers, such as roles from an earlier run.
//
// Each file gets its own fresh database; its examples run in order, so a
// later example can use a table an earlier one created.

import { execSync } from "node:child_process";
import { readFileSync, readdirSync, writeFileSync, mkdirSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import pg from "pg";

const CONTAINER = "pg19-guide-examples";
const PORT = 55419;
const ROOT = new URL("..", import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, "$1");

const sh = (cmd) => execSync(cmd, { stdio: ["ignore", "pipe", "pipe"] }).toString().trim();

function ensureContainer() {
  const running = sh(`docker ps --filter name=^${CONTAINER}$ --format "{{.Names}}"`);
  if (running) return;
  try {
    sh(`docker rm -f ${CONTAINER}`);
  } catch {}
  sh(
    `docker run -d --name ${CONTAINER} -e POSTGRES_HOST_AUTH_METHOD=trust ` +
      `-e LANG=C.UTF-8 -p 127.0.0.1:${PORT}:5432 postgres:19`,
  );
}

async function connect(database) {
  for (let i = 0; i < 40; i++) {
    const c = new pg.Client({ host: "127.0.0.1", port: PORT, user: "postgres", database });
    try {
      await c.connect();
      return c;
    } catch {
      await new Promise((r) => setTimeout(r, 500));
    }
  }
  throw new Error("Could not connect to PostgreSQL 19");
}

function listSqlFiles(dir) {
  return readdirSync(dir).flatMap((f) => {
    const p = join(dir, f);
    return statSync(p).isDirectory() ? listSqlFiles(p) : p.endsWith(".sql") ? [p] : [];
  });
}

function parseFile(text) {
  const examples = [];
  let cur = null;
  for (const line of text.split(/\r?\n/)) {
    if (/^--\s*@setup\b/.test(line)) {
      cur = { id: "@setup", expectError: false, lines: [] };
      examples.push(cur);
      continue;
    }
    const m = /^--\s*@example\s+(\S+)(\s+error)?/.exec(line);
    if (m) {
      cur = { id: m[1], expectError: !!m[2], lines: [] };
      examples.push(cur);
    } else if (cur) cur.lines.push(line);
  }
  // Comment-only lines at the end of an example belong to whatever follows it
  // (like a "-- ==== 4.2.9 ====" section divider), not to the example.
  for (const e of examples) {
    while (e.lines.length && /^\s*(--.*)?$/.test(e.lines[e.lines.length - 1])) e.lines.pop();
  }
  return examples.map((e) => ({ id: e.id, expectError: e.expectError, sql: e.lines.join("\n").trim() }));
}

// Return every value as PostgreSQL's own text output.
const rawText = { getTypeParser: () => (v) => v };

function listFiles(dir, ext) {
  return readdirSync(dir).flatMap((f) => {
    const p = join(dir, f);
    return statSync(p).isDirectory() ? listFiles(p, ext) : p.endsWith(ext) ? [p] : [];
  });
}

async function main() {
  const problems = [];
  ensureContainer();
  const admin = await connect("postgres");
  const version = (await admin.query("SHOW server_version")).rows[0].server_version;
  const out = { version, generatedAt: new Date().toISOString(), examples: {} };

  // Optional file filter: "npm run examples -- 5.16" runs only examples/5.16.sql
  // and keeps every other file's saved results from generated/examples.json.
  // Meant for quick runs while writing a section; the full run is the check.
  const only = process.argv.slice(2);
  const nameOf = (file) => relative(join(ROOT, "examples"), file).replace(/\\/g, "/").replace(/\.sql$/, "");
  let files = listSqlFiles(join(ROOT, "examples"));
  if (only.length) {
    const missing = only.filter((o) => !files.some((f) => nameOf(f) === o));
    if (missing.length) throw new Error(`No example file: ${missing.join(", ")}`);
    files = files.filter((f) => only.includes(nameOf(f)));
    const saved = JSON.parse(readFileSync(join(ROOT, "generated", "examples.json"), "utf8"));
    if (saved.version !== version) throw new Error(`Saved results are from ${saved.version}, server is ${version}: run the full set`);
    for (const [k, v] of Object.entries(saved.examples)) if (!only.includes(k.slice(0, k.lastIndexOf("/")))) out.examples[k] = v;
    console.log(`Only running: ${only.join(", ")} (other results kept from the last run)`);
  }

  for (const file of files) {
    const name = nameOf(file);
    const db = "ex_" + name.replace(/[^a-z0-9]/gi, "_").toLowerCase();
    await admin.query(`DROP DATABASE IF EXISTS ${db} WITH (FORCE)`);
    await admin.query(`CREATE DATABASE ${db} TEMPLATE template0 ENCODING 'UTF8' LOCALE 'C.UTF-8'`);
    const client = await connect(db);
    let notices = [];
    client.on("notice", (n) => notices.push({ severity: n.severity, message: n.message }));

    for (const ex of parseFile(readFileSync(file, "utf8"))) {
      if (ex.id === "@setup") {
        await client.query(ex.sql);
        continue;
      }
      notices = [];
      const key = `${name}/${ex.id}`;
      const result = { sql: ex.sql, results: [], notices: [], error: null };
      try {
        const res = await client.query({ text: ex.sql, rowMode: "array", types: rawText });
        for (const r of Array.isArray(res) ? res : [res]) {
          result.results.push({
            command: r.command,
            rowCount: r.rowCount,
            fields: (r.fields ?? []).map((f) => f.name),
            rows: r.rows ?? [],
          });
        }
      } catch (e) {
        // A failed multi-statement query is rolled back as a whole by the server.
        result.error = {
          message: e.message,
          code: e.code ?? null,
          position: e.position ? Number(e.position) : null,
          detail: e.detail ?? null,
          hint: e.hint ?? null,
        };
      }
      result.notices = notices;
      out.examples[key] = result;
      const status = result.error ? `ERROR ${result.error.message}` : `${result.results.length} result(s)`;
      const ok = !!result.error === ex.expectError;
      if (!ok) problems.push(`${key}: ${ex.expectError ? "expected an error, but it succeeded" : "unexpected " + status}`);
      console.log(`${ok ? "ok  " : "FAIL"} ${key}: ${status}`);
    }
    await client.end();
  }
  await admin.end();
  if (only.length) {
    // Keep the full run's order (file order), so a partial run leaves a clean diff.
    const rank = new Map(listSqlFiles(join(ROOT, "examples")).map((f, i) => [nameOf(f), i]));
    const fileOf = (k) => k.slice(0, k.lastIndexOf("/"));
    const keys = Object.keys(out.examples);
    keys.sort((a, b) => rank.get(fileOf(a)) - rank.get(fileOf(b)) || keys.indexOf(a) - keys.indexOf(b));
    out.examples = Object.fromEntries(keys.map((k) => [k, out.examples[k]]));
  }
  mkdirSync(join(ROOT, "generated"), { recursive: true });
  writeFileSync(join(ROOT, "generated", "examples.json"), JSON.stringify(out, null, 2) + "\n");
  console.log(`\nPostgreSQL ${version}: ${Object.keys(out.examples).length} examples saved.`);

  // Every <Sql id="..."> on a page must point to a real example.
  const used = new Set();
  for (const page of listFiles(join(ROOT, "app"), ".mdx")) {
    for (const m of readFileSync(page, "utf8").matchAll(/<Sql\s+id="([^"]+)"/g)) {
      used.add(m[1]);
      if (!out.examples[m[1]]) problems.push(`${relative(ROOT, page)}: no example "${m[1]}"`);
    }
  }
  const unused = Object.keys(out.examples).filter((k) => !used.has(k));
  if (unused.length) console.log(`Not used on any page yet: ${unused.join(", ")}`);

  if (problems.length) {
    console.error(`\n${problems.length} problem(s):\n  ` + problems.join("\n  "));
    process.exit(1);
  }
  console.log("All examples behaved as expected.");
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
