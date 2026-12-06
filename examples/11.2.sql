-- 11.2 Index Types
-- Hızlı Kargo: 300 000 shipments. Each question the operations team asks
-- fits a different index type.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
SET TIME ZONE 'Europe/Istanbul';
CREATE TABLE gonderiler (
  id        bigint PRIMARY KEY,
  takip     text NOT NULL,
  olusturma timestamptz NOT NULL,
  desi      int NOT NULL,
  etiketler text[] NOT NULL,
  pencere   tstzrange NOT NULL
);
INSERT INTO gonderiler
SELECT g,
       'HK-' || g,
       timestamptz '2026-01-01 00:00+03' + g * interval '1 minute',
       (g::bigint * 7919) % 1000,
       CASE g % 50 WHEN 0 THEN '{kirilacak,sigortali}'::text[]
                   WHEN 1 THEN '{kirilacak}'::text[]
                   ELSE '{}'::text[] END,
       tstzrange(timestamptz '2026-01-01 00:00+03' + g * interval '1 minute' + interval '1 day',
                 timestamptz '2026-01-01 00:00+03' + g * interval '1 minute' + interval '1 day 2 hours')
FROM generate_series(1, 300000) AS g;
ANALYZE gonderiler;
SELECT count(*), min(olusturma), max(olusturma) FROM gonderiler;

-- @example btree
CREATE INDEX gonderiler_olusturma_btree ON gonderiler (olusturma);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler
WHERE olusturma >= '2026-03-01 09:00+03' AND olusturma < '2026-03-01 09:30+03'
ORDER BY olusturma;

-- @example hash
CREATE INDEX gonderiler_takip_hash ON gonderiler USING hash (takip);
EXPLAIN (COSTS OFF) SELECT * FROM gonderiler WHERE takip = 'HK-123456';

-- @example hash-aralik
EXPLAIN (COSTS OFF) SELECT * FROM gonderiler WHERE takip > 'HK-299990';

-- @example gin
CREATE INDEX gonderiler_etiket_gin ON gonderiler USING gin (etiketler);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM gonderiler WHERE etiketler @> '{sigortali}';

-- @example gist
CREATE INDEX gonderiler_pencere_gist ON gonderiler USING gist (pencere);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM gonderiler
WHERE pencere && tstzrange('2026-03-02 09:00+03', '2026-03-02 09:10+03');

-- @example brin
DROP INDEX gonderiler_olusturma_btree;
CREATE INDEX gonderiler_olusturma_brin ON gonderiler USING brin (olusturma);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM gonderiler
WHERE olusturma >= '2026-03-01 09:00+03' AND olusturma < '2026-03-01 09:30+03';

-- @example boyutlar
CREATE INDEX gonderiler_olusturma_btree ON gonderiler (olusturma);
SELECT c.relname AS indeks, am.amname AS tip,
       pg_size_pretty(pg_relation_size(c.oid)) AS boyut
FROM pg_index AS i
JOIN pg_class AS c ON c.oid = i.indexrelid
JOIN pg_am AS am ON am.oid = c.relam
WHERE i.indrelid = 'gonderiler'::regclass
ORDER BY pg_relation_size(c.oid) DESC;

-- @example brin-karisik
DROP INDEX gonderiler_olusturma_btree;
CREATE INDEX gonderiler_desi_brin ON gonderiler USING brin (desi);
SET enable_seqscan = off;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM gonderiler WHERE desi = 500;
RESET enable_seqscan;
