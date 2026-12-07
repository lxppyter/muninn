-- 19.4 Resource Consumption
-- Hızlı Kargo: 1,000,000 shipments. Memory settings: what work_mem really
-- limits, how many times one query uses it, and temp_file_limit.

-- @example ayarlar
SELECT name, setting, unit
FROM pg_settings
WHERE name IN ('shared_buffers', 'huge_pages', 'huge_pages_status', 'work_mem', 'hash_mem_multiplier',
               'maintenance_work_mem', 'autovacuum_work_mem', 'temp_file_limit',
               'io_method', 'effective_io_concurrency')
ORDER BY name;

-- @example kurulum
CREATE TABLE gonderiler (
  id       int PRIMARY KEY,
  musteri  int NOT NULL,
  sube     int NOT NULL,
  agirlik  numeric(8,2) NOT NULL
);
INSERT INTO gonderiler
SELECT g, 1 + (g::bigint * 7919) % 200000, 1 + g % 300, 1 + (g::bigint * 31) % 5000 / 100.0
FROM generate_series(1, 1000000) AS g;
CREATE TABLE subeler (id int PRIMARY KEY, il text NOT NULL);
INSERT INTO subeler SELECT g, 'il ' || (g % 81) FROM generate_series(1, 300) AS g;
SET default_statistics_target = 1000;
ANALYZE gonderiler, subeler;
SELECT pg_size_pretty(pg_table_size('gonderiler')) AS boyut;

-- @example sort-disk
SET LOCAL max_parallel_workers_per_gather = 0;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT musteri, agirlik FROM gonderiler ORDER BY agirlik DESC, id;

-- @example sort-bellek
SET LOCAL max_parallel_workers_per_gather = 0;
SET LOCAL work_mem = '128MB';
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT musteri, agirlik FROM gonderiler ORDER BY agirlik DESC, id;

-- @example coklu
SET LOCAL max_parallel_workers_per_gather = 0;
SET LOCAL work_mem = '64MB';
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT g.musteri, count(*), sum(g.agirlik)
FROM gonderiler g JOIN subeler s ON s.id = g.sube
WHERE s.il <> 'il 0'
GROUP BY g.musteri
ORDER BY sum(g.agirlik) DESC;

-- @example temp-limit error
SET LOCAL max_parallel_workers_per_gather = 0;
SET LOCAL temp_file_limit = '5MB';
SELECT musteri, agirlik FROM gonderiler ORDER BY agirlik DESC, id OFFSET 999999;
