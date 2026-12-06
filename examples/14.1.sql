-- 14.1 Using EXPLAIN
-- Sayfa kitapçısı: 20,000 customers and 300,000 orders. The order history
-- screens are slow; we read the plans line by line.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
SET default_statistics_target = 1000;   -- ANALYZE reads every row: stable estimates
CREATE TABLE musteriler (
  id    int PRIMARY KEY,
  ad    text NOT NULL,
  sehir text NOT NULL
);
INSERT INTO musteriler
SELECT g, 'Müşteri ' || g,
       CASE WHEN g % 1000 = 0 THEN 'Sinop'
            WHEN g % 2 = 0 THEN 'İstanbul'
            ELSE (ARRAY['Ankara','İzmir','Bursa'])[1 + g % 3] END
FROM generate_series(1, 20000) AS g;
CREATE TABLE siparisler (
  id         bigint PRIMARY KEY,
  musteri_id int NOT NULL REFERENCES musteriler,
  tarih      date NOT NULL,
  tutar      numeric(8,2) NOT NULL
);
INSERT INTO siparisler
SELECT g, 1 + (g::bigint * 7919) % 20000,
       date '2025-01-01' + (g % 365),
       10 + (g::bigint * 104729) % 99000 / 100.0
FROM generate_series(1, 300000) AS g;
CREATE INDEX siparis_musteri ON siparisler (musteri_id);
ANALYZE musteriler, siparisler;
SELECT (SELECT count(*) FROM musteriler) AS musteri, (SELECT count(*) FROM siparisler) AS siparis;

-- @example temel
EXPLAIN SELECT * FROM siparisler WHERE tutar > 900;

-- @example maliyet
SELECT relpages AS sayfa, reltuples::bigint AS satir,
       relpages * current_setting('seq_page_cost')::numeric
       + reltuples::numeric * current_setting('cpu_tuple_cost')::numeric
       + reltuples::numeric * current_setting('cpu_operator_cost')::numeric AS hesaplanan_maliyet
FROM pg_class WHERE relname = 'siparisler';

-- @example analyze
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT * FROM siparisler WHERE tutar > 900;

-- @example nested-loop
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT m.ad, s.tarih, s.tutar
FROM musteriler m JOIN siparisler s ON s.musteri_id = m.id
WHERE m.sehir = 'Sinop';

-- @example hash-join
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT m.sehir, sum(s.tutar)
FROM musteriler m JOIN siparisler s ON s.musteri_id = m.id
WHERE m.sehir = 'İstanbul'
GROUP BY m.sehir;

-- @example sort-disk
SET work_mem = '4MB';
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT * FROM siparisler ORDER BY tutar DESC, id;

-- @example sort-bellek
SET work_mem = '64MB';
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT * FROM siparisler ORDER BY tutar DESC, id;
RESET work_mem;

-- @example limit
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT * FROM siparisler ORDER BY tutar DESC, id LIMIT 10;

-- @example analyze-delete
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
DELETE FROM siparisler WHERE tarih = '2025-01-01';

-- @example analyze-delete-sonra
SELECT count(*) AS kalan_1_ocak FROM siparisler WHERE tarih = '2025-01-01';
