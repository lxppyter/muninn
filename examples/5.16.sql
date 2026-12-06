-- 5.16 Dependency Tracking
-- Sayfa kitapçısı: books, orders, a view and a view on that view. Then we
-- try to drop things and watch PostgreSQL refuse, or cascade.

-- @example kurulum
CREATE TABLE kitap (
    isbn   text PRIMARY KEY,
    ad     text NOT NULL,
    fiyat  numeric(8,2) NOT NULL
);
CREATE TABLE siparis (
    siparis_no  integer PRIMARY KEY,
    isbn        text REFERENCES kitap,
    adet        integer NOT NULL
);
INSERT INTO kitap VALUES ('978-1', 'Kürk Mantolu Madonna', 180), ('978-2', 'Tutunamayanlar', 420), ('978-3', 'İnce Memed', 260);
INSERT INTO siparis VALUES (1, '978-1', 2), (2, '978-2', 1), (3, '978-1', 1);
CREATE VIEW kitap_satis AS
SELECT k.ad, sum(s.adet) AS satilan
FROM kitap k JOIN siparis s USING (isbn) GROUP BY k.ad;
CREATE VIEW cok_satan AS
SELECT ad FROM kitap_satis WHERE satilan >= 3;
SELECT * FROM cok_satan;

-- ===== DROP refuses =====

-- @example drop-hata error
DROP TABLE kitap;

-- @example bagimlilar
SELECT pg_describe_object(classid, objid, objsubid) AS bagimli,
       pg_describe_object(refclassid, refobjid, refobjsubid) AS neye
FROM pg_depend
WHERE refclassid = 'pg_class'::regclass AND refobjid = 'kitap'::regclass
  AND deptype = 'n'
ORDER BY 1, 2;

-- @example restrict-hata error
DROP TABLE kitap RESTRICT;

-- @example kolon-hata error
ALTER TABLE kitap DROP COLUMN ad;

-- @example kolon-serbest
ALTER TABLE kitap DROP COLUMN fiyat;
SELECT * FROM kitap ORDER BY isbn;

-- @example zincir-hata error
DROP VIEW kitap_satis;

-- ===== Several objects in one DROP =====

-- @example coklu
CREATE TABLE raf (raf_id integer PRIMARY KEY);
CREATE TABLE raf_bolum (bolum_id integer PRIMARY KEY, raf_id integer REFERENCES raf);
DROP TABLE raf, raf_bolum;
SELECT count(*) AS kalan FROM pg_class WHERE relname IN ('raf', 'raf_bolum');

-- ===== Function bodies =====

-- @example metin-govde
CREATE TYPE tur AS ENUM ('roman', 'şiir', 'deneme');
CREATE TABLE tur_notu (tur tur, notu text);
INSERT INTO tur_notu VALUES ('roman', 'Uzun soluklu'), ('şiir', 'Kısa ve yoğun');
CREATE FUNCTION tur_notu_getir(tur) RETURNS text AS
    'SELECT notu FROM tur_notu WHERE tur = $1'
    LANGUAGE sql;
SELECT tur_notu_getir('roman');
DROP TABLE tur_notu;
SELECT proname FROM pg_proc WHERE proname = 'tur_notu_getir';

-- @example metin-govde-cagri error
SELECT tur_notu_getir('roman');

-- @example metin-govde-geri
CREATE TABLE tur_notu (tur tur, notu text);
INSERT INTO tur_notu VALUES ('roman', 'Yeni not');
SELECT tur_notu_getir('roman');

-- @example atomik
CREATE FUNCTION tur_notu_atomik(tur) RETURNS text
BEGIN ATOMIC
    SELECT notu FROM tur_notu WHERE tur = $1;
END;
SELECT tur_notu_atomik('roman');

-- @example atomik-hata error
DROP TABLE tur_notu;

-- @example tip-hata error
DROP TYPE tur;

-- @example tip-cascade
DROP TYPE tur CASCADE;
SELECT attname FROM pg_attribute
WHERE attrelid = 'tur_notu'::regclass AND attnum > 0 AND NOT attisdropped;
SELECT * FROM tur_notu;

-- ===== CASCADE =====

-- @example cascade
DROP TABLE kitap CASCADE;
SELECT relname, relkind FROM pg_class
WHERE relname IN ('kitap', 'siparis', 'kitap_satis', 'cok_satan') ORDER BY relname;

-- @example cascade-sonra
SELECT * FROM siparis ORDER BY siparis_no;
SELECT conname, contype FROM pg_constraint
WHERE conrelid = 'siparis'::regclass ORDER BY conname;
