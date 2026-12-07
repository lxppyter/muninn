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
// An example is sent to the server as one message, like running a whole
// query window in pgAdmin: PostgreSQL runs its statements as one implicit
// transaction, and an error rolls all of them back. Mark it "tek-tek" to send
// its statements one by one instead, like pasting them into psql: each one
// commits on its own, an error does not stop the rest, and commands that
// cannot run in a transaction (CREATE DATABASE) work. ("error" then means
// that at least one statement fails.)
//   -- @example <id> tek-tek error
//
// A "-- @setup" block runs once before the file's examples and is not shown
// anywhere. Use it for cluster-wide leftovers, such as roles from an earlier run.
//
// Each file gets its own fresh database; its examples run in order, so a
// later example can use a table an earlier one created.
//
// Command-line examples live in examples/<section>.sh with the same markers,
// written as shell comments:
//   # @example <id>          (add "error" when the command should exit non-zero)
//   initdb -D /srv/sayfa/data
// They run in a second container (pg19-guide-shell) made from the same image
// plus the PostgreSQL 18 binaries (scripts/shell-container.Dockerfile), so servers started, stopped or crashed there never touch the server the SQL
// examples use. (In the main container the server is process 1, and it treats
// any other server process ending there as a crash of its own.)
// Each example runs with bash as the postgres user, and its combined stdout
// and stderr is saved exactly, with one exception: the dots pg_ctl prints
// while it waits ("waiting for server to start.... done") depend on timing, so
// a run of dots there is saved as "....". Before and after each .sh file,
// every server started from /srv is killed and /srv is emptied, so put data
// directories under /srv. Pages show them with <Komut id="...">.

import { execSync, spawnSync } from "node:child_process";
import { readFileSync, readdirSync, writeFileSync, mkdirSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import pg from "pg";

const CONTAINER = "pg19-guide-examples";
const SHELL_CONTAINER = "pg19-guide-shell";
const SHELL_IMAGE = "muninn-shell:19";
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

// The shell container only runs commands: tini as process 1 reaps whatever
// the examples start, and nothing else runs until an example starts it.
function ensureShellContainer() {
  try {
    sh(`docker image inspect ${SHELL_IMAGE}`);
  } catch {
    console.log(`Building ${SHELL_IMAGE} (once; downloads the PostgreSQL 18 packages)...`);
    execSync(`docker build -q -t ${SHELL_IMAGE} -f scripts/shell-container.Dockerfile scripts`, { cwd: ROOT, stdio: "inherit" });
  }
  const running = sh(`docker ps --filter name=^${SHELL_CONTAINER}$ --format "{{.Image}}"`);
  if (running === SHELL_IMAGE) return;
  try {
    sh(`docker rm -f ${SHELL_CONTAINER}`);
  } catch {}
  sh(`docker run -d --init --name ${SHELL_CONTAINER} -e LANG=C.UTF-8 --entrypoint sleep ${SHELL_IMAGE} infinity`);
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
    return statSync(p).isDirectory() ? listSqlFiles(p) : /\.(sql|sh)$/.test(p) ? [p] : [];
  });
}

// Runs a bash script in the shell container; returns combined output and exit code.
function runInContainer(script, user = "postgres") {
  const r = spawnSync("docker", ["exec", "-i", "-u", user, SHELL_CONTAINER, "bash", "-s"], {
    input: "exec 2>&1\n" + script + "\n",
    encoding: "utf8",
  });
  if (r.error) throw r.error;
  return { output: (r.stdout ?? "").replace(/\s+$/, ""), exitCode: r.status };
}

const RESET_SRV = `pkill -9 -f '^/usr/lib/postgresql/[0-9]+/bin/postgres -D /srv/'
sleep 1
# A server killed with -9 leaves its dynamic shared memory behind; without this
# the container's 64 MB /dev/shm fills up after a few hundred lab servers.
rm -f /dev/shm/PostgreSQL.*
rm -rf /srv/* && chown postgres:postgres /srv`;

function parseShell(text) {
  const examples = [];
  let cur = null;
  for (const line of text.split(/\r?\n/)) {
    const m = /^#\s*@example\s+(\S+)(\s+error)?/.exec(line);
    if (m) {
      cur = { id: m[1], expectError: !!m[2], lines: [] };
      examples.push(cur);
    } else if (cur) cur.lines.push(line);
  }
  for (const e of examples) {
    while (e.lines.length && /^\s*(#.*)?$/.test(e.lines[e.lines.length - 1])) e.lines.pop();
  }
  return examples.map((e) => ({ id: e.id, expectError: e.expectError, command: e.lines.join("\n").trim() }));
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
    const m = /^--\s*@example\s+(\S+)((?:\s+(?:error|tek-tek))*)\s*$/.exec(line);
    if (m) {
      const flags = m[2].trim().split(/\s+/);
      cur = { id: m[1], expectError: flags.includes("error"), oneByOne: flags.includes("tek-tek"), lines: [] };
      examples.push(cur);
    } else if (cur) cur.lines.push(line);
  }
  // Comment-only lines at the end of an example belong to whatever follows it
  // (like a "-- ==== 4.2.9 ====" section divider), not to the example.
  for (const e of examples) {
    while (e.lines.length && /^\s*(--.*)?$/.test(e.lines[e.lines.length - 1])) e.lines.pop();
  }
  return examples.map((e) => ({ id: e.id, expectError: e.expectError, oneByOne: !!e.oneByOne, sql: e.lines.join("\n").trim() }));
}

// Split a script into statements at top-level semicolons, skipping quoted
// text, dollar-quoted bodies and comments. Each statement keeps its ";".
function splitStatements(sql) {
  const out = [];
  let start = 0;
  for (let i = 0; i < sql.length; i++) {
    const c = sql[i];
    if (c === "-" && sql[i + 1] === "-") {
      const nl = sql.indexOf("\n", i);
      i = nl === -1 ? sql.length : nl;
    } else if (c === "'" || c === '"') {
      i++;
      while (i < sql.length && sql[i] !== c) i++;
    } else if (c === "$") {
      const tag = /^\$[A-Za-z_]*\$/.exec(sql.slice(i));
      if (tag) {
        const end = sql.indexOf(tag[0], i + tag[0].length);
        i = end === -1 ? sql.length : end + tag[0].length - 1;
      }
    } else if (c === ";") {
      out.push(sql.slice(start, i + 1).trim());
      start = i + 1;
    }
  }
  const rest = sql.slice(start).trim();
  if (rest && !/^(--[^\n]*\s*)*$/.test(rest)) out.push(rest);
  return out;
}

// Send one message and describe what came back: its results or its error.
async function runOne(client, sql) {
  const result = { results: [], error: null };
  try {
    const res = await client.query({ text: sql, rowMode: "array", types: rawText });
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
  return result;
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
  const nameOf = (file) => relative(join(ROOT, "examples"), file).replace(/\\/g, "/").replace(/\.(sql|sh)$/, "");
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
    if (file.endsWith(".sh")) {
      ensureShellContainer();
      runInContainer(RESET_SRV, "root");
      for (const ex of parseShell(readFileSync(file, "utf8"))) {
        const key = `${name}/${ex.id}`;
        if (out.examples[key]) problems.push(`${key}: defined in both .sql and .sh`);
        const { output, exitCode } = runInContainer(ex.command);
        out.examples[key] = {
          kind: "shell",
          command: ex.command,
          output: output.replace(/(waiting for server to [a-z ]+?)\.+/g, "$1...."),
          exitCode,
        };
        const ok = (exitCode !== 0) === ex.expectError;
        if (!ok) problems.push(`${key}: ${ex.expectError ? "expected a non-zero exit, got 0" : `unexpected exit ${exitCode}\n${output}`}`);
        console.log(`${ok ? "ok  " : "FAIL"} ${key}: exit ${exitCode}`);
      }
      runInContainer(RESET_SRV, "root");
      continue;
    }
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
      let result;
      if (ex.oneByOne) {
        result = { sql: ex.sql, steps: [], results: [], notices: [], error: null };
        for (const st of splitStatements(ex.sql)) {
          notices = [];
          const r = await runOne(client, st);
          result.steps.push({ sql: st, ...r, notices });
        }
      } else {
        result = { sql: ex.sql, ...(await runOne(client, ex.sql)), notices: [] };
        result.notices = notices;
      }
      out.examples[key] = result;
      const failed = result.steps ? result.steps.filter((st) => st.error) : result.error ? [result] : [];
      const status = failed.length
        ? `ERROR ${failed.map((f) => f.error.message).join(" | ")}`
        : result.steps
          ? `${result.steps.length} statement(s) one by one`
          : `${result.results.length} result(s)`;
      const ok = failed.length > 0 === ex.expectError;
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
    for (const m of readFileSync(page, "utf8").matchAll(/<(?:Sql|Komut)\s+id="([^"]+)"/g)) {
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
