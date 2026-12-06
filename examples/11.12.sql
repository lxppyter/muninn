-- 11.12 Examining Index Usage
-- Hızlı Kargo: shipments table with three indexes. Which ones are used,
-- why the planner sometimes ignores an index, and what stale statistics do.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
SET default_statistics_target = 1000;   -- ANALYZE reads every row: stable estimates
CREATE TABLE gonderiler (
  id        bigint PRIMARY KEY,
  il        text NOT NULL,
  durum     text NOT NULL,
  olusturma timestamptz NOT NULL,
  agirlik   numeric(6,2) NOT NULL
) WITH (autovacuum_enabled = false);
INSERT INTO gonderiler
SELECT g,
       CASE WHEN g % 2 = 0 THEN 'İstanbul'
            WHEN g % 1000 = 1 THEN 'Bursa'
            ELSE (ARRAY['Ankara','İzmir','Antalya','Adana'])[1 + (g / 2) % 4] END,
       CASE WHEN g % 10 = 0 THEN 'yolda' ELSE 'teslim' END,
       timestamptz '2026-01-01 00:00+03' + g * interval '2 minutes',
       1 + (g::bigint * 7919) % 3000 / 100.0
FROM generate_series(1, 200000) AS g;
CREATE INDEX gonderi_il ON gonderiler (il);
CREATE INDEX gonderi_durum ON gonderiler (durum);
CREATE INDEX gonderi_olusturma ON gonderiler (olusturma);
ANALYZE gonderiler;
SELECT il, count(*) FROM gonderiler GROUP BY il ORDER BY count(*) DESC;

-- @example az-satir
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, agirlik FROM gonderiler WHERE il = 'Bursa';

-- @example cok-satir
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, agirlik FROM gonderiler WHERE durum = 'teslim';

-- @example zorla
SET enable_seqscan = off;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, agirlik FROM gonderiler WHERE durum = 'teslim';
RESET enable_seqscan;
SELECT relpages AS tablo_sayfasi FROM pg_class WHERE relname = 'gonderiler';

-- @example tahmin
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler WHERE il = 'Bursa';

-- @example bayat-kurulum
UPDATE gonderiler SET durum = 'iade' WHERE id % 3 = 0;

-- @example bayat
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, agirlik FROM gonderiler WHERE durum = 'iade';

-- @example analyze
DO $$ BEGIN PERFORM pg_stat_force_next_flush(); END $$;  -- index statistics are visible in the next example
ANALYZE gonderiler;
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, agirlik FROM gonderiler WHERE durum = 'iade';


-- @example kullanim
SELECT indexrelname AS indeks, idx_scan AS tarama,
       pg_size_pretty(pg_relation_size(indexrelid)) AS boyut
FROM pg_stat_user_indexes
WHERE relname = 'gonderiler'
ORDER BY idx_scan DESC, indexrelname;
