-- 15.1 How Parallel Query Works
-- Cüzdan: the monthly report sums 2,000,000 transactions. One process reads
-- the whole table; with parallel query several processes share the work.

-- @example kurulum
CREATE TABLE islemler (
  id       bigint PRIMARY KEY,
  hesap_id int NOT NULL,
  tutar    numeric(10,2) NOT NULL,
  tarih    date NOT NULL
);
INSERT INTO islemler
SELECT g, 1 + g % 50000, round(((g::bigint * 7919) % 100000) / 100.0, 2), date '2026-01-01' + g % 90
FROM generate_series(1, 2000000) AS g;
ANALYZE islemler;
SELECT pg_size_pretty(pg_table_size('islemler')) AS tablo, count(*) AS satir FROM islemler;

-- @example ayarlar
SELECT name AS ayar, setting AS deger, unit AS birim
FROM pg_settings
WHERE name IN ('max_parallel_workers_per_gather', 'max_parallel_workers', 'max_worker_processes',
               'min_parallel_table_scan_size', 'parallel_setup_cost', 'parallel_tuple_cost')
ORDER BY name;

-- @example paralel
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*), sum(tutar) FROM islemler WHERE tutar > 100;

-- @example tek-surec
SET max_parallel_workers_per_gather = 0;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*), sum(tutar) FROM islemler WHERE tutar > 100;
RESET max_parallel_workers_per_gather;

-- @example dort
SET max_parallel_workers_per_gather = 8;
EXPLAIN (COSTS OFF)
SELECT count(*), sum(tutar) FROM islemler WHERE tutar > 100;
RESET max_parallel_workers_per_gather;

-- @example havuz
SET max_parallel_workers = 1;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*), sum(tutar) FROM islemler WHERE tutar > 100;
RESET max_parallel_workers;

-- @example kucuk
CREATE TABLE hesaplar AS SELECT g AS id, 'Hesap ' || g AS ad FROM generate_series(1, 50000) AS g;
ANALYZE hesaplar;
SELECT pg_size_pretty(pg_table_size('hesaplar')) AS tablo;
EXPLAIN (COSTS OFF) SELECT count(*) FROM hesaplar;
