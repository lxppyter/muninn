# Muninn

**Read the docs. Draw the picture in your mind.**

> *Just the source.* — lxppyter

**Site:** https://lxppyter.github.io/muninn/

Muninn is a Turkish walkthrough of the official PostgreSQL 19 documentation. It follows the docs chapter by chapter, in the same order, and explains every topic with a real-world scenario, interactive visuals and query outputs taken from a real PostgreSQL 19 server.

*Muninn is Odin's raven of memory in Norse mythology: every day it flies over the world and brings back what it has seen.*

Muninn stays with the source: it does not invent its own curriculum, it follows the official documentation and shows what the server really returns.

**A Turkish resource.** The site is written in Turkish only, for Turkish readers; there is no English version of the site. This README explains the project to anyone who does not read Turkish. Technical terms, error messages and outputs stay in their original form, as they are used in the industry. Muninn's aim is to add a high-quality resource, verified with real outputs, to the Turkish technical literature.

> **Desktop only.** Muninn is not built for phones. For the best experience, open it on a computer screen; the layout needs a window at least 768px wide.

[Türkçe](README.md)

![Muninn home page](docs/screenshots/ana-sayfa.png)

## What is inside

- **Scenario first.** Every section opens with a real situation: an error, a question, a business request. Five recurring scenarios carry the examples: a bookshop (Sayfa kitapçısı), a wallet app (Cüzdan), a vet clinic (Patili Veteriner), a hotel (Martı Otel) and a courier company (Hızlı Kargo).
- **Real outputs only.** No result is typed by hand. Every query on the site runs on PostgreSQL 19 and its output, including error messages, is saved and shown as is. Command-line tools (initdb, pg_ctl, psql) are run the same way.
- **Interactive visuals.** More than 30 visuals (joins, set operations, recursion, time zones, row-level security, partition pruning…) let you change the input and see what PostgreSQL does.
- **Roadmap.** The [roadmap page](https://lxppyter.github.io/muninn/yol-haritasi/) orders every lesson in the order a DBA learns it, in 13 stages: from SQL to server setup, from backups to monitoring, from performance to replication. Opened lessons are ticked in your browser and "Kaldığın yer" points to the next one. Every lesson also shows its stage. Stages live in `lib/roadmap.ts`; the build fails if a lesson is missing.
- **Level badges.** Every lesson has a level: Junior (needed from day one), Mid (everyday DBA work and tuning), Senior (internals, high availability, rare but critical topics). The badge shows in the lesson header, the sidebar and search results; levels live in `lib/levels.ts`.
- **Pitfalls and interview questions.** Each section ends with a common mistake, a short summary and an interview question with a model answer.
- **Curated where the docs are huge.** From chapter 9 on, sections are chosen by what is used daily and asked in interviews; the menu keeps the documentation's numbering. Installation (chapters 16–17) and Regression Tests (31) are left out.

![Chapters on the home page](docs/screenshots/ana-sayfa-bolumler.png)

![A lesson page: 8.5 Date/Time Types](docs/screenshots/ders-sayfasi.png)

## Progress

| Part | Chapter | Status |
|---|---|---|
| II. The SQL Language | 4 SQL Syntax | 4 / 4 |
| | 5 Data Definition | 16 / 16 |
| | 6 Data Manipulation | 4 / 4 |
| | 7 Queries | 8 / 8 |
| | 8 Data Types | 22 / 22 |
| | 9 Functions and Operators | 18 / 18 (curated) |
| | 10 Type Conversion | 4 / 4 (curated) |
| | 11 Indexes | 11 / 11 (curated) |
| | 12 Full Text Search | 7 / 7 (curated) |
| | 13 Concurrency Control | 5 / 5 (curated) |
| | 14 Performance Tips | 4 / 4 (curated) |
| | 15 Parallel Query | 4 / 4 (curated) |
| III. Server Administration | 18 Server Setup and Operation | 7 / 7 (curated) |
| | 19 Server Configuration | 12 / 12 (curated) |
| | 20 Client Authentication | 6 / 6 (curated) |
| | 21 Database Roles | 6 / 6 |
| | 22 Managing Databases | 4 / 4 (curated) |
| | 23 Localization | 7 / 7 (curated) |
| | 24 Routine Database Maintenance Tasks | 7 / 7 (curated) |
| | 25 Backup and Restore | 5 / 5 (curated) |
| | 26 High Availability, Load Balancing, and Replication | 6 / 6 (curated) |
| | 27 Monitoring Database Activity | 10 / 10 (curated) |
| | 28 Reliability and the Write-Ahead Log | 5 / 5 (curated) |
| | 29 Logical Replication | 7 / 7 (curated) |
| | 30 Just-in-Time Compilation (JIT) | 4 / 4 |
| V. Server Programming | 36 Extending SQL | 7 / 7 (curated) |
| | 37 Triggers | 2 / 2 (curated) |
| | 38 Event Triggers | 2 / 2 (curated) |
| | 39 The Rule System | 3 / 3 (curated) |
| | 41 PL/pgSQL | 11 / 11 (curated) |
| VI. Reference | Client Applications (psql, pg_dump, pgbench, pg_basebackup…) | 16 / 16 (curated) |
| | Server Applications (initdb, pg_ctl, pg_upgrade, pg_rewind…) | 10 / 10 (curated) |
| VII. Internals | 66 Database Physical Storage | 5 / 5 (curated) |
| VIII. Appendixes | F Additional Modules (pg_stat_statements, auto_explain, pg_buffercache…) | 5 / 5 (curated) |

## What's next

The plan follows this order. Like every page on the site, new content is based on the official documentation, and every output is verified by running it on a real PostgreSQL 19 server.

The planned PostgreSQL scope is complete: developer topics, psql, DBA tools and the missing DBA topics (pg_stat_statements, auto_explain, kernel resources, physical storage) are now on the site. Search, level badges and the roadmap are in too. Next:

1. **Longer term:** Linux, Docker and monitoring (Prometheus, Grafana), the skills a DBA needs alongside PostgreSQL. Widely used PostgreSQL tools (PgBouncer, pgBackRest, Patroni) are under consideration.

## Tech stack

- [Next.js 16](https://nextjs.org) with static export: the site is plain HTML, CSS and JS, no server or database at runtime
- [MDX](https://mdxjs.com) for lesson pages, [Tailwind CSS v4](https://tailwindcss.com) for styling
- Site search: our own title matcher, which ignores Turkish letters and tolerates typos, plus a [Pagefind](https://pagefind.app) full-text index built at compile time (`Ctrl K`)
- [node-postgres](https://node-postgres.com) and a local PostgreSQL 19 Docker container to produce the outputs

## Project structure

```text
app/bolum/<chapter>/<section>/page.mdx   lesson pages
examples/<section>.sql                   every query shown on the site
examples/<section>.sh                    every command-line example (initdb, pg_ctl, psql)
generated/                               outputs saved from PostgreSQL 19
components/                              page blocks and interactive visuals
scripts/                                 run examples, build and check visual data
lib/toc.ts                               table of contents
```

## Running locally

Requirements: Node.js 20+ and Docker (only for regenerating outputs).

```bash
npm ci
npm run dev          # http://localhost:3000
```

The site builds from the saved outputs in `generated/`, so Docker is not needed to read or build it.

### Regenerating outputs

```bash
npm run examples -- 8.5   # run one section's examples
npm run data              # run all examples, build and check visual data
```

`npm run data` starts a `postgres:19` container bound to `127.0.0.1:55419` if it is not running, runs every example in a fresh database, and fails if any query behaves differently from what the page expects. Command-line examples run in a second container from the same image (`pg19-guide-shell`), so servers they start or stop never touch the first one.

### Building

```bash
npm run build        # writes the static site to out/
```

After the build, Pagefind writes the search index to `out/pagefind/`. Full-text search only works on the built site; under `npm run dev` only titles are searched. To try the built site locally:

```bash
npm run serve:out    # http://localhost:3420/muninn/
```

Deploy the `out/` folder to any static host.

## License

Muninn is licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/): you may share and adapt it with attribution, not for commercial purposes, and adaptations must use the same license. Full text in [LICENSE](LICENSE). Muninn is based on the official PostgreSQL documentation, released under the [PostgreSQL License](https://www.postgresql.org/about/licence/).
