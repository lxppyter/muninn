-- 5.1 Table Basics
-- The Sayfa bookshop moves its stock list from a spreadsheet into PostgreSQL.

-- ===== The docs' own tables =====

-- @example ilk-tablo
CREATE TABLE my_first_table (
    first_column text,
    second_column integer
);

SELECT column_name, data_type, ordinal_position
FROM information_schema.columns
WHERE table_name = 'my_first_table'
ORDER BY ordinal_position;

-- @example products
CREATE TABLE products (
    product_no integer,
    name text,
    price numeric
);

SELECT * FROM products;

-- @example products-dolu
INSERT INTO products VALUES (1, 'Kalem', 12.50), (2, 'Defter', 40);
SELECT * FROM products ORDER BY product_no;

-- ===== Data types guard the column =====

-- @example tip-korur error
INSERT INTO products VALUES (3, 'Silgi', 'ucuz');

-- @example tip-yuvarlar
INSERT INTO products VALUES (3.7, 'Silgi', 8);
SELECT product_no, name FROM products ORDER BY product_no;

-- @example tip-metin-3-7 error
INSERT INTO products VALUES ('3.7', 'Silgi', 8);

-- @example tarih-stili
SHOW DateStyle;
SELECT '06.12.2026'::date AS mdy_ile;
SET DateStyle = 'ISO, DMY';
SELECT '06.12.2026'::date AS dmy_ile;
RESET DateStyle;

-- @example tip-anlam
SELECT name || ' (stokta)' AS metin_islemi,
       price * 2           AS sayi_islemi
FROM products
ORDER BY product_no;

-- @example tip-anlam-hata error
SELECT name * 2 FROM products;

-- @example metin-sayi
CREATE TABLE sayi_metin (metin text, sayi integer);
INSERT INTO sayi_metin VALUES ('9', 9), ('10', 10), ('100', 100);

SELECT metin, sayi,
       metin < '10' AS metin_10dan_kucuk_mu,
       sayi  < 10   AS sayi_10dan_kucuk_mu
FROM sayi_metin
ORDER BY metin;

-- @example metin-sayi-sirala
SELECT array_agg(metin ORDER BY metin) AS metne_gore,
       array_agg(sayi  ORDER BY sayi)  AS sayiya_gore
FROM sayi_metin;

-- ===== Frequently used types =====

-- @example sik-tipler
CREATE TABLE stok (
    isbn     text,
    ad       text,
    adet     integer,
    fiyat    numeric,
    gelis    date,
    raf_saat time,
    kayit    timestamp
);

INSERT INTO stok VALUES
  ('9780441013593', 'Dune', 4, 250.00, '2026-12-01', '09:30', '2026-12-01 09:31:12'),
  ('9789750719387', 'Sefiller', 2, 180.50, '2026-12-02', '14:00', '2026-12-02 14:05:00');

SELECT ad, adet * fiyat AS stok_degeri, gelis + 30 AS iade_son_gun, kayit - gelis AS gecen
FROM stok
ORDER BY ad;

-- @example cok-kelimeli-tip
CREATE TABLE olcum (
    deger  double precision,
    not_   character varying(20),
    zaman  timestamp with time zone
);

SELECT column_name, data_type
FROM information_schema.columns
WHERE table_name = 'olcum'
ORDER BY ordinal_position;

-- ===== No guaranteed row order =====

-- @example sira-kurulum
CREATE TABLE raf (id integer, kitap text);
INSERT INTO raf VALUES (1, 'Dune'), (2, 'Sefiller'), (3, 'Simyacı');
SELECT * FROM raf;

-- @example sira-update
UPDATE raf SET kitap = 'Dune (2. baskı)' WHERE id = 1;
SELECT * FROM raf;

-- @example sira-order-by
SELECT * FROM raf ORDER BY id;

-- ===== Identical rows are allowed =====

-- @example ayni-satir
CREATE TABLE sepet (kitap text, adet integer);
INSERT INTO sepet VALUES ('Dune', 1), ('Dune', 1), ('Sefiller', 2);
SELECT * FROM sepet;

-- @example ayni-satir-sil
DELETE FROM sepet WHERE kitap = 'Dune' AND adet = 1;
SELECT * FROM sepet;

-- @example ctid-sil
INSERT INTO sepet VALUES ('Dune', 1), ('Dune', 1);
SELECT ctid, * FROM sepet;
DELETE FROM sepet
WHERE ctid = (SELECT min(ctid) FROM sepet WHERE kitap = 'Dune');
SELECT ctid, * FROM sepet;

-- ===== Names =====

-- @example ad-katlama
CREATE TABLE Kitaplar (Ad text);
CREATE TABLE "Yazarlar" ("Ad" text);
SELECT tablename FROM pg_tables
WHERE schemaname = 'public' AND tablename IN ('kitaplar', 'Kitaplar', 'Yazarlar')
ORDER BY tablename;

-- @example ad-katlama-hata error
SELECT * FROM Yazarlar;

-- ===== Column limit =====

-- @example kolon-1600
DO $$
BEGIN
  EXECUTE (SELECT format('CREATE TABLE genis (%s)', string_agg(format('k%s bigint', i), ', '))
           FROM generate_series(1, 1600) AS i);
END
$$;
SELECT count(*) AS kolon_sayisi
FROM information_schema.columns
WHERE table_name = 'genis';

-- @example kolon-1601 error
DO $$
BEGIN
  EXECUTE (SELECT format('CREATE TABLE daha_genis (%s)', string_agg(format('k%s bigint', i), ', '))
           FROM generate_series(1, 1601) AS i);
END
$$;

-- @example satir-sigmaz error
DO $$
BEGIN
  EXECUTE (SELECT format('INSERT INTO genis VALUES (%s)', string_agg('1', ', '))
           FROM generate_series(1, 1600));
END
$$;

-- @example satir-sigar
INSERT INTO genis (k1, k1600) VALUES (1, 1600);
SELECT k1, k2, k1599, k1600 FROM genis;

-- ===== DROP TABLE =====

-- @example drop
DROP TABLE my_first_table;
DROP TABLE products;

-- @example drop-yok error
DROP TABLE products;

-- @example drop-if-exists
DROP TABLE IF EXISTS products;

-- @example betik
DROP TABLE IF EXISTS kampanya;
CREATE TABLE kampanya (kitap text, indirim integer);
DROP TABLE IF EXISTS kampanya;
CREATE TABLE kampanya (kitap text, indirim integer);
SELECT count(*) AS kampanya_tablosu FROM pg_tables WHERE tablename = 'kampanya';
