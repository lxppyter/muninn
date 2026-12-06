-- 11.1 Indexes: Introduction
-- Cüzdan: the "my transactions" screen looks up one account among 200 000
-- rows. First without an index, then with one.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
CREATE TABLE islemler (
  id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  hesap_id int NOT NULL,
  tutar    numeric(10,2) NOT NULL,
  zaman    timestamptz NOT NULL
);
INSERT INTO islemler (hesap_id, tutar, zaman)
SELECT g % 5000 + 1, (g % 900) + 10, timestamptz '2026-01-01' + g * interval '2 minutes'
FROM generate_series(1, 200000) AS g;
ANALYZE islemler;
SELECT count(*) AS islem, count(DISTINCT hesap_id) AS hesap FROM islemler;

-- @example indekssiz
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT * FROM islemler WHERE hesap_id = 42;

-- @example olustur
CREATE INDEX islemler_hesap_idx ON islemler (hesap_id);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT * FROM islemler WHERE hesap_id = 42;

-- @example cok-satir
EXPLAIN (COSTS OFF)
SELECT * FROM islemler WHERE hesap_id > 100;

-- @example boyut
SELECT pg_size_pretty(pg_relation_size('islemler'))           AS tablo,
       pg_size_pretty(pg_relation_size('islemler_pkey'))      AS pkey,
       pg_size_pretty(pg_relation_size('islemler_hesap_idx')) AS hesap_idx;

-- @example concurrently
CREATE INDEX CONCURRENTLY islemler_zaman_idx ON islemler (zaman);

-- @example gecerli
SELECT indexrelid::regclass AS indeks, indisvalid AS gecerli
FROM pg_index
WHERE indrelid = 'islemler'::regclass
ORDER BY 1;
