-- 11.4 Indexes and ORDER BY
-- Sayfa kitapçısı: "newest 10 books", "most expensive 3", and a category
-- page sorted by price, over 100 000 books. Some prices are not set yet.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
SET TIME ZONE 'Europe/Istanbul';
CREATE TABLE kitaplar (
  id          int PRIMARY KEY,
  ad          text NOT NULL,
  kategori_id int NOT NULL,
  fiyat       numeric(8,2),
  eklenme     timestamptz NOT NULL
);
INSERT INTO kitaplar
SELECT g, 'Kitap ' || g, g % 50 + 1,
       CASE WHEN g % 1000 = 0 THEN NULL ELSE ((g::bigint * 7919) % 90000) / 100.0 + 50 END,
       timestamptz '2024-01-01 00:00+03' + g * interval '15 minutes'
FROM generate_series(1, 100000) AS g;
ANALYZE kitaplar;
SELECT count(*), count(fiyat) AS fiyatli FROM kitaplar;

-- @example sirasiz
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, ad FROM kitaplar ORDER BY eklenme DESC LIMIT 10;

-- @example indeksli
CREATE INDEX kitaplar_eklenme ON kitaplar (eklenme);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, ad FROM kitaplar ORDER BY eklenme DESC LIMIT 10;

-- @example null-tuzak
SELECT ad, fiyat FROM kitaplar ORDER BY fiyat DESC, id LIMIT 3;

-- @example nulls-last
SELECT ad, fiyat FROM kitaplar ORDER BY fiyat DESC NULLS LAST, id LIMIT 3;

-- @example nulls-plan
CREATE INDEX kitaplar_fiyat ON kitaplar (fiyat);
EXPLAIN (COSTS OFF) SELECT ad, fiyat FROM kitaplar ORDER BY fiyat DESC LIMIT 3;
EXPLAIN (COSTS OFF) SELECT ad, fiyat FROM kitaplar ORDER BY fiyat DESC NULLS LAST LIMIT 3;

-- @example nulls-indeks
DROP INDEX kitaplar_fiyat;
CREATE INDEX kitaplar_fiyat_desc ON kitaplar (fiyat DESC NULLS LAST);
EXPLAIN (COSTS OFF) SELECT ad, fiyat FROM kitaplar ORDER BY fiyat DESC NULLS LAST LIMIT 3;

-- @example karisik-yon
CREATE INDEX kitaplar_kat_fiyat ON kitaplar (kategori_id, fiyat);
EXPLAIN (COSTS OFF)
SELECT id, fiyat FROM kitaplar WHERE kategori_id IN (7, 8) ORDER BY kategori_id, fiyat DESC LIMIT 10;
EXPLAIN (COSTS OFF)
SELECT id, fiyat FROM kitaplar WHERE kategori_id = 7 ORDER BY fiyat DESC LIMIT 10;
