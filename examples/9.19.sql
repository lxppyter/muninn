-- 9.19 Conditional Expressions
-- Sayfa kitapçısı: the shop page shows a stock label, a discounted price
-- with a floor, and a one-row summary per category.

-- @example kurulum
CREATE TABLE kitaplar (
  ad       text PRIMARY KEY,
  kategori text NOT NULL,
  fiyat    numeric(8,2) NOT NULL,
  stok     int NOT NULL,
  indirim  numeric(3,2),          -- 0.20 = %20; NULL = indirim yok
  yazar    text
);
INSERT INTO kitaplar VALUES
  ('Suç ve Ceza',      'roman',  320.00,  0, 0.20, 'Dostoyevski'),
  ('Kürk Mantolu Madonna', 'roman', 150.00, 3, NULL, 'Sabahattin Ali'),
  ('Nutuk',            'tarih',  280.00, 12, 0.10, 'Atatürk'),
  ('Sapiens',          'tarih',  390.00,  4, 0.50, 'Harari'),
  ('Kozmos',           'bilim',  240.00,  8, NULL, '  '),
  ('Kısa Tarih',       'bilim',   60.00,  0, 0.30, NULL);
SELECT * FROM kitaplar ORDER BY ad;

-- @example case
SELECT ad, stok,
       CASE
         WHEN stok = 0 THEN 'Tükendi'
         WHEN stok < 5 THEN 'Az kaldı'
         ELSE 'Stokta'
       END AS durum
FROM kitaplar
ORDER BY stok;

-- @example case-sira
SELECT ad, stok,
       CASE
         WHEN stok < 5 THEN 'Az kaldı'
         WHEN stok = 0 THEN 'Tükendi'
         ELSE 'Stokta'
       END AS durum
FROM kitaplar
ORDER BY stok;

-- @example case-basit
SELECT ad,
       CASE kategori
         WHEN 'roman' THEN 'Edebiyat'
         WHEN 'tarih' THEN 'Tarih'
       END AS raf
FROM kitaplar
ORDER BY ad;

-- @example coalesce
SELECT ad, fiyat, indirim,
       round(fiyat * (1 - indirim), 2)              AS coalesce_olmadan,
       round(fiyat * (1 - coalesce(indirim, 0)), 2) AS satis_fiyati
FROM kitaplar
ORDER BY ad;

-- @example coalesce-tip error
SELECT coalesce(indirim, 'yok') FROM kitaplar;

-- @example nullif
SELECT ad, yazar,
       coalesce(yazar, 'Bilinmiyor')               AS yalniz_coalesce,
       coalesce(nullif(trim(yazar), ''), 'Bilinmiyor') AS nullif_ile
FROM kitaplar
WHERE kategori = 'bilim'
ORDER BY ad;

-- @example greatest
SELECT ad,
       round(fiyat * (1 - coalesce(indirim, 0)), 2)                    AS indirimli,
       greatest(round(fiyat * (1 - coalesce(indirim, 0)), 2), 100.00) AS taban_100,
       least(stok, 5)                                    AS sepete_en_fazla
FROM kitaplar
ORDER BY ad;

-- @example ozet
SELECT kategori,
       count(*)                                 AS kitap,
       count(*) FILTER (WHERE stok = 0)         AS tukenen,
       sum(CASE WHEN indirim IS NOT NULL THEN 1 ELSE 0 END) AS indirimli,
       sum(stok * fiyat)                        AS stok_degeri
FROM kitaplar
GROUP BY kategori
ORDER BY kategori;

-- @example sirala
SELECT ad, kategori
FROM kitaplar
ORDER BY CASE kategori WHEN 'tarih' THEN 1 WHEN 'roman' THEN 2 ELSE 3 END, ad;
