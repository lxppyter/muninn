-- 15.3 Parallel Plans
-- Patili Veteriner: 300,000 patients and 2,000,000 visits. Which parts of
-- scans, joins and aggregations can be shared between workers?

-- @example kurulum
CREATE TABLE hastalar (
  id  int PRIMARY KEY,
  tur text NOT NULL
);
INSERT INTO hastalar
SELECT g, (ARRAY['kedi','köpek','kuş','tavşan'])[1 + g % 4] FROM generate_series(1, 300000) AS g;
CREATE TABLE ziyaretler (
  id       bigint PRIMARY KEY,
  hasta_id int NOT NULL,
  ucret    numeric(8,2) NOT NULL,
  tarih    date NOT NULL
);
INSERT INTO ziyaretler
SELECT g, 1 + (g::bigint * 7919) % 300000, 200 + g % 1800, date '2025-01-01' + g % 365
FROM generate_series(1, 2000000) AS g;
ANALYZE hastalar, ziyaretler;
SELECT pg_size_pretty(pg_table_size('hastalar')) AS hastalar, pg_size_pretty(pg_table_size('ziyaretler')) AS ziyaretler;

-- @example paralel-hash
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT h.tur, count(*), sum(z.ucret)
FROM ziyaretler z JOIN hastalar h ON h.id = z.hasta_id
GROUP BY h.tur;

-- @example ortak-olmayan-hash
SET enable_parallel_hash = off;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT h.tur, count(*), sum(z.ucret)
FROM ziyaretler z JOIN hastalar h ON h.id = z.hasta_id
GROUP BY h.tur;
RESET enable_parallel_hash;

-- @example indeks
EXPLAIN (COSTS OFF)
SELECT sum(ucret) FROM ziyaretler WHERE id BETWEEN 100000 AND 700000;

-- @example distinct
EXPLAIN (COSTS OFF)
SELECT count(DISTINCT hasta_id) FROM ziyaretler;

-- @example medyan
EXPLAIN (COSTS OFF)
SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY ucret) FROM ziyaretler;

-- @example ortalama
EXPLAIN (COSTS OFF)
SELECT avg(ucret) FROM ziyaretler;
