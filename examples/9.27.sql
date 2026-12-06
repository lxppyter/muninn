-- 9.27 Set Returning Functions
-- Sayfa kitapçısı: tags are stored as arrays, co-authors as a comma list,
-- and a test table needs 100 000 books.

-- @example sayilar
SELECT * FROM generate_series(1, 5) AS n;

-- @example adim
SELECT n FROM generate_series(0, 100, 25) AS n;

-- @example tarihler
SELECT g::date AS kampanya_gunu
FROM generate_series(date '2026-12-01', date '2026-12-31', interval '7 days') AS g;

-- @example ay-sonu
SELECT g::date AS odeme
FROM generate_series(timestamp '2026-01-31', timestamp '2026-05-31', interval '1 month') AS g;

-- @example ay-sonu-dogru
SELECT (date '2026-01-31' + n * interval '1 month')::date AS odeme
FROM generate_series(0, 4) AS n;

-- @example kurulum
CREATE TABLE kitaplar (
  ad       text PRIMARY KEY,
  yazarlar text NOT NULL,
  etiketler text[] NOT NULL
);
INSERT INTO kitaplar VALUES
  ('Suç ve Ceza',  'Dostoyevski',                    '{roman,klasik,rus}'),
  ('Sapiens',      'Harari',                         '{tarih,bilim}'),
  ('Kozmos',       'Carl Sagan',                     '{bilim,klasik}'),
  ('İyi Alametler', 'Terry Pratchett, Neil Gaiman',  '{roman,mizah}');
SELECT * FROM kitaplar ORDER BY ad;

-- @example unnest
SELECT etiket, count(*) AS kitap
FROM kitaplar, unnest(etiketler) AS etiket
GROUP BY etiket
ORDER BY kitap DESC, etiket;

-- @example ordinality
SELECT k.ad, e.etiket, e.sira
FROM kitaplar AS k,
     unnest(k.etiketler) WITH ORDINALITY AS e(etiket, sira)
WHERE k.ad IN ('Suç ve Ceza', 'Sapiens')
ORDER BY k.ad, e.sira;

-- @example string-to-table
SELECT k.ad, y AS yazar
FROM kitaplar AS k, string_to_table(k.yazarlar, ', ') AS y
ORDER BY y;

-- @example test-verisi
SELECT setseed(0.27);
CREATE TABLE deneme_kitaplar AS
SELECT g                              AS id,
       'Kitap ' || g                  AS ad,
       random(50, 500)                AS fiyat,
       date '2020-01-01' + random(0, 2000) AS basim
FROM generate_series(1, 100000) AS g;
SELECT count(*), min(fiyat), max(fiyat), min(basim), max(basim)
FROM deneme_kitaplar;
