-- 5.2 Default Values
-- The Sayfa bookshop's online orders (siparis): most columns fill themselves.
-- scripts/build-visual-data.mjs uses the "kurulum" block of this file too.

-- @example kurulum
CREATE TABLE siparis (
    kitap  text,
    adet   integer DEFAULT 1,
    durum  text    DEFAULT 'yeni',
    notlar text
);

INSERT INTO siparis (kitap) VALUES ('Dune');
SELECT * FROM siparis;

-- ===== Defaults fill missing columns =====

-- @example dok-products
CREATE TABLE products (
    product_no integer,
    name text,
    price numeric DEFAULT 9.99
);

INSERT INTO products (product_no, name) VALUES (1, 'Kalem');
SELECT * FROM products;

-- @example varsayilan-gorme
SELECT column_name, column_default
FROM information_schema.columns
WHERE table_name = 'siparis'
ORDER BY ordinal_position;

-- ===== Asking for the default explicitly =====

-- @example default-kelimesi
INSERT INTO products VALUES (2, 'Defter', DEFAULT);
SELECT * FROM products ORDER BY product_no;

-- @example default-update
UPDATE products SET price = 25 WHERE product_no = 2;
SELECT * FROM products ORDER BY product_no;
UPDATE products SET price = DEFAULT WHERE product_no = 2;
SELECT * FROM products ORDER BY product_no;

-- @example default-values
INSERT INTO products DEFAULT VALUES;
SELECT * FROM products ORDER BY product_no NULLS LAST;

-- @example null-ezer
INSERT INTO products VALUES (3, 'Silgi', NULL);
SELECT * FROM products WHERE product_no = 3;

-- ===== Default is an expression, evaluated at insert time =====

-- @example zaman-kurulum
CREATE TABLE kayit_defteri (
    olay   text,
    zaman  timestamptz DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE kurulus AS SELECT clock_timestamp() AS an;
SELECT column_default FROM information_schema.columns
WHERE table_name = 'kayit_defteri' AND column_name = 'zaman';

-- @example zaman-ekleme
INSERT INTO kayit_defteri (olay) VALUES ('ilk sipariş');
SELECT olay,
       zaman > (SELECT an FROM kurulus) AS tablo_kurulduktan_sonra_mi
FROM kayit_defteri;

-- @example zaman-ayni-islem
CREATE TABLE iki_saat (
    sira    integer,
    islem   timestamptz DEFAULT now(),
    duvar   timestamptz DEFAULT clock_timestamp()
);
BEGIN;
INSERT INTO iki_saat (sira) VALUES (1);
SELECT pg_sleep(0.2);
INSERT INTO iki_saat (sira) VALUES (2);
COMMIT;
SELECT count(DISTINCT islem) AS farkli_now,
       count(DISTINCT duvar) AS farkli_clock,
       max(duvar) - min(duvar) >= interval '0.2 second' AS duvar_saati_ilerledi
FROM iki_saat;

-- @example her-satir-ayri
CREATE TABLE kupon (kod text DEFAULT md5(random()::text), kitap text);
INSERT INTO kupon (kitap) VALUES ('Dune'), ('Sefiller'), ('Simyacı');
SELECT count(*) AS satir, count(DISTINCT kod) AS farkli_kod, max(length(kod)) AS kod_uzunlugu
FROM kupon;

-- ===== The 'now' trap =====

-- @example now-tuzagi
CREATE TABLE yanlis_saat (
    olay   text,
    dogru  timestamp DEFAULT now(),
    yanlis timestamp DEFAULT 'now'
);
SELECT column_name,
       column_default,
       column_default LIKE '%now()%' AS her_eklemede_hesaplanir
FROM information_schema.columns
WHERE table_name = 'yanlis_saat' AND column_name IN ('dogru', 'yanlis')
ORDER BY column_name;
SELECT pg_sleep(1.1);

-- @example now-tuzagi-sonuc
INSERT INTO yanlis_saat (olay) VALUES ('sonra eklendi');
SELECT olay,
       dogru - yanlis >= interval '1 second' AS yanlis_kolon_geride_kaldi
FROM yanlis_saat;

-- ===== What a default may not contain =====

-- @example default-tip-hata error
CREATE TABLE fiyat_listesi (fiyat numeric DEFAULT 'ucuz');

-- @example default-kolon-hata error
CREATE TABLE fatura (tutar numeric, kdv numeric DEFAULT tutar * 0.20);

-- @example default-altsorgu-hata error
CREATE TABLE fatura (tutar numeric DEFAULT (SELECT max(price) FROM products));

-- ===== Defaults only act on INSERT =====

-- @example update-dokunmaz
CREATE TABLE stok_hareket (kitap text, adet integer, degisti timestamptz DEFAULT now());
INSERT INTO stok_hareket (kitap, adet) VALUES ('Dune', 4);
CREATE TABLE onceki AS SELECT degisti FROM stok_hareket;
SELECT pg_sleep(0.5);

-- @example update-dokunmaz-sonuc
UPDATE stok_hareket SET adet = 3 WHERE kitap = 'Dune';
SELECT adet, degisti = (SELECT degisti FROM onceki) AS degisti_ayni_kaldi
FROM stok_hareket;

-- ===== Serial numbers: nextval and SERIAL =====

-- @example nextval
CREATE SEQUENCE urun_no_seq;
CREATE TABLE urun (
    urun_no integer DEFAULT nextval('urun_no_seq'),
    ad      text
);
INSERT INTO urun (ad) VALUES ('Kalem'), ('Defter'), ('Silgi');
SELECT * FROM urun ORDER BY urun_no;

-- @example nextval-bosluk
BEGIN;
INSERT INTO urun (ad) VALUES ('Gönye');
ROLLBACK;
INSERT INTO urun (ad) VALUES ('Cetvel');
SELECT * FROM urun ORDER BY urun_no;

-- @example nextval-elle
INSERT INTO urun (urun_no, ad) VALUES (6, 'Pergel');
INSERT INTO urun (ad) VALUES ('Kalemtıraş');
SELECT * FROM urun ORDER BY urun_no, ad;

-- @example serial
CREATE TABLE products2 (
    product_no SERIAL,
    name text
);
SELECT column_name, column_default, is_nullable
FROM information_schema.columns
WHERE table_name = 'products2'
ORDER BY ordinal_position;

-- @example serial-dizi
SELECT pg_get_serial_sequence('products2', 'product_no') AS bagli_dizi;

-- @example serial-silinir
DROP TABLE products2;
SELECT to_regclass('products2_product_no_seq') AS dizi_hala_var_mi;
