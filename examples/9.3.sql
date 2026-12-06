-- 9.3 Mathematical Functions and Operators
-- Hızlı Kargo: delivery rates per branch, boxes per order, rounding of fees.

-- @example kurulum
CREATE TABLE sube_ozet (
    sube         text PRIMARY KEY,
    gonderi      integer NOT NULL,
    teslim       integer NOT NULL
);
INSERT INTO sube_ozet VALUES
    ('Kadıköy',  480, 452),
    ('Çankaya',  310, 301),
    ('Konak',      0,   0);

-- @example tamsayi-bolme
SELECT sube,
       teslim / gonderi * 100        AS oran_yanlis,
       round(teslim * 100.0 / gonderi, 1) AS oran
FROM sube_ozet
WHERE gonderi > 0
ORDER BY sube;

-- @example sifira-bolme error
SELECT sube, teslim * 100.0 / gonderi AS oran
FROM sube_ozet;

-- @example nullif
SELECT sube, round(teslim * 100.0 / NULLIF(gonderi, 0), 1) AS oran
FROM sube_ozet
ORDER BY sube;

-- @example kutu
SELECT 14 / 6          AS tam_bolum,
       14 % 6          AS kalan,
       ceil(14 / 6.0)  AS gereken_kutu,
       div(14, 6)      AS div_fonksiyonu;

-- @example yuvarlama
SELECT round(2.5::numeric) AS numeric_2_5,
       round(2.5::float8)  AS float_2_5,
       round(3.5::float8)  AS float_3_5,
       trunc(-2.7)         AS trunc_eksi,
       floor(-2.7)         AS floor_eksi,
       ceil(-2.7)          AS ceil_eksi;

-- @example rastgele
SELECT setseed(0.42);
SELECT random(1, 6) AS zar, round(random()::numeric, 3) AS sifir_bir_arasi;
