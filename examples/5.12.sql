-- 5.12 Inheritance
-- Sayfa kitapçısı sells books, magazines and stationery. Every product has
-- a code, a name and a price; books and magazines add their own columns.

-- @setup
-- Roles are cluster-wide, so a role from an earlier run may still exist.
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'sayfa_kasiyer') THEN
        DROP OWNED BY sayfa_kasiyer;
        DROP ROLE sayfa_kasiyer;
    END IF;
END $$;

-- ===== Setup =====

-- @example kurulum
CREATE TABLE urun (
    urun_id  integer PRIMARY KEY,
    ad       text NOT NULL,
    fiyat    numeric CHECK (fiyat > 0)
);
CREATE TABLE kitap (
    yazar    text,
    sayfa    integer
) INHERITS (urun);
CREATE TABLE dergi (
    sayi     integer
) INHERITS (urun);
INSERT INTO urun VALUES (1, 'Ayraç', 25), (2, 'Defter', 60);
INSERT INTO kitap VALUES (10, 'Dune', 450, 'Frank Herbert', 712),
                         (11, 'Kürk Mantolu Madonna', 180, 'Sabahattin Ali', 160);
INSERT INTO dergi VALUES (20, 'Bilim Dünyası', 90, 214);

-- @example kitap-kolonlari
SELECT * FROM kitap ORDER BY urun_id;

-- ===== Querying =====

-- @example hepsi
SELECT urun_id, ad, fiyat FROM urun ORDER BY urun_id;

-- @example only
SELECT urun_id, ad, fiyat FROM ONLY urun ORDER BY urun_id;

-- @example yildiz
SELECT count(*) FROM urun*;

-- @example tableoid
SELECT tableoid, urun_id, ad FROM urun ORDER BY urun_id;

-- @example regclass
SELECT tableoid::regclass AS tablo, urun_id, ad FROM urun ORDER BY urun_id;

-- ===== INSERT goes exactly where you say =====

-- @example insert-yonlenmez error
INSERT INTO urun (urun_id, ad, fiyat, yazar) VALUES (12, 'Simyacı', 210, 'Paulo Coelho');

-- @example insert-ebeveyne
INSERT INTO urun (urun_id, ad, fiyat) VALUES (12, 'Simyacı', 210);
SELECT tableoid::regclass AS tablo, urun_id, ad FROM urun WHERE urun_id = 12;
DELETE FROM urun WHERE urun_id = 12;

-- ===== Constraints =====

-- @example check-miras error
INSERT INTO kitap (urun_id, ad, fiyat) VALUES (13, 'Bedava Kitap', 0);

-- @example notnull-miras error
INSERT INTO kitap (urun_id, ad, fiyat) VALUES (13, NULL, 120);

-- @example pk-miras-yok
INSERT INTO kitap (urun_id, ad, fiyat) VALUES (1, 'Nutuk', 300);
INSERT INTO kitap (urun_id, ad, fiyat) VALUES (10, 'Dune (2. baskı)', 480);
SELECT tableoid::regclass AS tablo, urun_id, ad FROM urun
WHERE urun_id IN (1, 10) ORDER BY urun_id, tablo;

-- @example kisitlar
SELECT conrelid::regclass AS tablo, conname, contype, conislocal, coninhcount
FROM pg_constraint
WHERE conrelid IN ('urun'::regclass, 'kitap'::regclass)
ORDER BY tablo, contype;

-- @example fk-yok error
CREATE TABLE siparis (siparis_no integer, urun_id integer REFERENCES urun);
INSERT INTO siparis VALUES (1, 11);

-- @example temizle
DELETE FROM kitap WHERE ad IN ('Nutuk', 'Dune (2. baskı)');
SELECT tableoid::regclass AS tablo, urun_id, ad FROM urun ORDER BY urun_id;

-- ===== UPDATE, DELETE and ALTER reach the children =====

-- @example update-hepsi
UPDATE urun SET fiyat = fiyat + 10 RETURNING tableoid::regclass AS tablo, ad, fiyat;

-- @example update-only
UPDATE ONLY urun SET fiyat = fiyat - 10 RETURNING tableoid::regclass AS tablo, ad, fiyat;

-- @example alter-yayilir
ALTER TABLE urun ADD COLUMN stok integer NOT NULL DEFAULT 0;
SELECT urun_id, ad, stok FROM dergi;

-- @example rename-yayilir
ALTER TABLE urun RENAME COLUMN stok TO adet;
SELECT attrelid::regclass AS tablo, attname, attislocal, attinhcount
FROM pg_attribute
WHERE attname = 'adet' ORDER BY tablo;

-- @example rename-only-hata error
ALTER TABLE ONLY urun RENAME COLUMN adet TO miktar;

-- @example cocuktan-silinmez error
ALTER TABLE kitap DROP COLUMN fiyat;

-- @example ebeveyn-silinmez error
DROP TABLE urun;

-- ===== Linking and unlinking =====

-- @example no-inherit
ALTER TABLE dergi NO INHERIT urun;
SELECT count(*) AS urun_satirlari FROM urun;
SELECT urun_id, ad FROM dergi;

-- @example inherit
ALTER TABLE dergi INHERIT urun;
SELECT count(*) AS urun_satirlari FROM urun;

-- @example inherit-notnull error
CREATE TABLE plak (urun_id integer, ad text, fiyat numeric, adet integer);
ALTER TABLE plak INHERIT urun;

-- @example inherit-tip error
CREATE TABLE plak (urun_id integer NOT NULL, ad text NOT NULL, fiyat text, adet integer NOT NULL);
ALTER TABLE plak INHERIT urun;

-- @example inherit-check error
CREATE TABLE plak (urun_id integer NOT NULL, ad text NOT NULL, fiyat numeric, adet integer NOT NULL);
ALTER TABLE plak INHERIT urun;

-- @example like
CREATE TABLE ekitap (LIKE urun INCLUDING CONSTRAINTS, dosya_mb numeric);
ALTER TABLE ekitap INHERIT urun;
INSERT INTO ekitap VALUES (30, 'Dune (e-kitap)', 220, 0, 4.2);
SELECT tableoid::regclass AS tablo, urun_id, ad FROM urun ORDER BY urun_id;

-- ===== Multiple inheritance =====

-- @example coklu
CREATE TABLE stoklu (ad text NOT NULL, raf text);
CREATE TABLE sergi_kitabi (imzali boolean) INHERITS (kitap, stoklu);
SELECT attname, attinhcount FROM pg_attribute
WHERE attrelid = 'sergi_kitabi'::regclass AND attnum > 0
ORDER BY attnum;

-- @example coklu-catisma error
CREATE TABLE etiketli (ad varchar(20));
CREATE TABLE etiketli_kitap () INHERITS (kitap, etiketli);

-- ===== Privileges =====

-- @example yetki
CREATE ROLE sayfa_kasiyer;
GRANT SELECT ON urun TO sayfa_kasiyer;
SET ROLE sayfa_kasiyer;
SELECT tableoid::regclass AS tablo, count(*) FROM urun GROUP BY tablo ORDER BY tablo;
RESET ROLE;

-- @example yetki-cocuk error
SET ROLE sayfa_kasiyer;
SELECT * FROM kitap;
