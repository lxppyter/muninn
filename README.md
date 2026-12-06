# Muninn

**Read the docs. Draw the picture in your mind.**

> *Just the source.* — lxppyter

Muninn is a Turkish walkthrough of the official PostgreSQL 19 documentation. It follows the docs chapter by chapter, in the same order, and explains every topic with a real-world scenario, interactive visuals and query outputs taken from a real PostgreSQL 19 server.

*Muninn is Odin's raven of memory in Norse mythology: every day it flies over the world and brings back what it has seen.*

Muninn stays with the source: it does not invent its own curriculum, it follows the official documentation and shows what the server really returns.

> **Desktop only.** Muninn is not built for phones. For the best experience, open it on a computer screen; the layout needs a window at least 768px wide.

[Türkçe](README.tr.md)

![Muninn home page](docs/screenshots/ana-sayfa.png)

## What is inside

- **Scenario first.** Every section opens with a real situation: an error, a question, a business request. Five recurring scenarios carry the examples: a bookshop (Sayfa kitapçısı), a wallet app (Cüzdan), a vet clinic (Patili Veteriner), a hotel (Martı Otel) and a courier company (Hızlı Kargo).
- **Real outputs only.** No result is typed by hand. Every query on the site runs on PostgreSQL 19 and its output, including error messages, is saved and shown as is.
- **Interactive visuals.** More than 30 visuals (joins, set operations, recursion, time zones, row-level security, partition pruning…) let you change the input and see what PostgreSQL does.
- **Pitfalls and interview questions.** Each section ends with a common mistake, a short summary and an interview question with a model answer.
- **Curated where the docs are huge.** From chapter 9 on, sections are chosen by what is used daily and asked in interviews; the menu keeps the documentation's numbering.

![Chapters on the home page](docs/screenshots/ana-sayfa-bolumler.png)

![A lesson page: 8.5 Date/Time Types](docs/screenshots/ders-sayfasi.png)

## Progress

| Part | Chapter | Status |
|---|---|---|
| II. The SQL Language | 4 SQL Syntax | 3 / 3 |
| | 5 Data Definition | 16 / 16 |
| | 6 Data Manipulation | 4 / 4 |
| | 7 Queries | 8 / 8 |
| | 8 Data Types | 22 / 22 |
| | 9 Functions and Operators | 18 / 18 (curated) |
| | 10–15 | planned |
| III. Server Administration | 16–31 | planned |

## Tech stack

- [Next.js 16](https://nextjs.org) with static export: the site is plain HTML, CSS and JS, no server or database at runtime
- [MDX](https://mdxjs.com) for lesson pages, [Tailwind CSS v4](https://tailwindcss.com) for styling
- [node-postgres](https://node-postgres.com) and a local PostgreSQL 19 Docker container to produce the outputs

## Project structure

```text
app/bolum/<chapter>/<section>/page.mdx   lesson pages
examples/<section>.sql                   every query shown on the site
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

`npm run data` starts a `postgres:19` container bound to `127.0.0.1:55419` if it is not running, runs every example in a fresh database, and fails if any query behaves differently from what the page expects.

### Building

```bash
npm run build        # writes the static site to out/
```

Deploy the `out/` folder to any static host.
