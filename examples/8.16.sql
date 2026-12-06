-- 8.16 Composite Types
-- Sayfa kitapçısı: a delivery address has the same three parts everywhere
-- it is used.

-- @example kurulum
CREATE TYPE adres AS (
    sehir       text,
    ilce        text,
    posta_kodu  text
);
CREATE TABLE musteri (
    musteri_no  integer PRIMARY KEY,
    ad          text NOT NULL,
    teslimat    adres
);
INSERT INTO musteri VALUES
    (1, 'Elif',  ROW('İstanbul', 'Kadıköy', '34710')),
    (2, 'Burak', ('Ankara', 'Çankaya', '06690'));
SELECT ad, teslimat FROM musteri ORDER BY musteri_no;

-- @example alan
SELECT ad, (teslimat).sehir, (teslimat).ilce
FROM musteri ORDER BY musteri_no;

-- @example parantez-hata error
SELECT teslimat.sehir FROM musteri;

-- @example satir-tipi
SELECT m AS satir, pg_typeof(m) AS tip
FROM musteri AS m WHERE musteri_no = 1;
