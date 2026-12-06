-- 11.9 Index-Only Scans and Covering Indexes
-- Martı Otel: the guest page shows a guest's past stays (date and amount).
-- 300 000 reservations; each row also carries a long note.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
CREATE TABLE rezervasyonlar (
  id         bigint PRIMARY KEY,
  misafir_id int NOT NULL,
  giris      date NOT NULL,
  toplam     numeric(10,2) NOT NULL,
  notlar     text NOT NULL
) WITH (autovacuum_enabled = false);
INSERT INTO rezervasyonlar
SELECT g, g % 30000 + 1, date '2024-01-01' + g / 300, 1000 + (g % 97) * 50,
       repeat('Deniz manzaralı oda istendi. ', 6)
FROM generate_series(1, 300000) AS g;
CREATE INDEX rez_misafir ON rezervasyonlar (misafir_id);
ANALYZE rezervasyonlar;
SELECT count(*) AS rezervasyon, count(DISTINCT misafir_id) AS misafir FROM rezervasyonlar;

-- @example index-scan
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT giris, toplam FROM rezervasyonlar WHERE misafir_id = 4242;

-- @example yalniz-indeks
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM rezervasyonlar WHERE misafir_id = 4242;

-- @example vacuum
VACUUM rezervasyonlar;

-- @example vacuum-sonra
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM rezervasyonlar WHERE misafir_id = 4242;

-- @example include
CREATE INDEX rez_misafir_kapsayan ON rezervasyonlar (misafir_id) INCLUDE (giris, toplam);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT giris, toplam FROM rezervasyonlar WHERE misafir_id = 4242;

-- @example guncelleme
UPDATE rezervasyonlar SET toplam = toplam + 100 WHERE id IN (4241, 34241);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT giris, toplam FROM rezervasyonlar WHERE misafir_id = 4242;

-- @example boyut
SELECT indexrelid::regclass AS indeks,
       pg_size_pretty(pg_relation_size(indexrelid)) AS boyut
FROM pg_index
WHERE indrelid = 'rezervasyonlar'::regclass
ORDER BY pg_relation_size(indexrelid);

-- @example tablo-boyut
SELECT pg_size_pretty(pg_relation_size('rezervasyonlar')) AS tablo,
       relpages AS sayfa, reltuples::bigint AS satir
FROM pg_class WHERE relname = 'rezervasyonlar';
