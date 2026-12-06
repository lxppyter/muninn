-- 5.4 Generated Columns
-- Sayfa prints shelf prices with VAT included; the VAT price should never
-- drift from the base price.

-- ===== The docs' example =====

-- @example dok-people
CREATE TABLE people (
    name      text,
    height_cm numeric,
    height_in numeric GENERATED ALWAYS AS (height_cm / 2.54)
);
INSERT INTO people (name, height_cm) VALUES ('Ece', 170), ('Mert', 182.5);
SELECT * FROM people ORDER BY name;

-- ===== Sayfa's price table =====

-- @example kurulum
CREATE TABLE fiyat (
    kitap      text,
    net        numeric(8,2),
    kdv_orani  numeric(4,2) DEFAULT 0.10,
    kdvli      numeric GENERATED ALWAYS AS (round(net * (1 + kdv_orani), 2)) STORED,
    raf_etiketi text GENERATED ALWAYS AS (upper(kitap) || ' · ' || net::text || ' TL') VIRTUAL
);
INSERT INTO fiyat (kitap, net) VALUES ('Dune', 250), ('Sefiller', 180);
SELECT * FROM fiyat ORDER BY kitap;

-- @example guncelleme
UPDATE fiyat SET net = 275 WHERE kitap = 'Dune';
UPDATE fiyat SET kdv_orani = 0.20 WHERE kitap = 'Sefiller';
SELECT * FROM fiyat ORDER BY kitap;

-- @example kolon-bilgisi
SELECT column_name, is_generated, generation_expression
FROM information_schema.columns
WHERE table_name = 'fiyat'
ORDER BY ordinal_position;

-- @example tur-bilgisi
SELECT attname AS kolon,
       CASE attgenerated WHEN 's' THEN 'STORED' WHEN 'v' THEN 'VIRTUAL' ELSE '-' END AS tur
FROM pg_attribute
WHERE attrelid = 'fiyat'::regclass AND attnum > 0 AND NOT attisdropped
ORDER BY attnum;

-- @example varsayilan-tur
SELECT CASE attgenerated WHEN 's' THEN 'STORED' WHEN 'v' THEN 'VIRTUAL' END AS height_in_turu
FROM pg_attribute
WHERE attrelid = 'people'::regclass AND attname = 'height_in';

-- ===== Cannot be written =====

-- @example yazma-hata error
INSERT INTO fiyat (kitap, net, kdvli) VALUES ('Simyacı', 120, 999);

-- @example yazma-default
INSERT INTO fiyat (kitap, net, kdvli) VALUES ('Simyacı', 120, DEFAULT);
SELECT kitap, net, kdvli FROM fiyat WHERE kitap = 'Simyacı';

-- @example guncelleme-hata error
UPDATE fiyat SET kdvli = 100 WHERE kitap = 'Dune';

-- @example null-taban
INSERT INTO fiyat (kitap, net) VALUES ('Vakıf', NULL);
SELECT kitap, net, kdvli, raf_etiketi FROM fiyat WHERE kitap = 'Vakıf';

-- ===== Stored vs virtual: when and where =====

-- @example plan
EXPLAIN (VERBOSE, COSTS OFF)
SELECT kdvli, raf_etiketi FROM fiyat;

-- @example boyut
CREATE TABLE b_stored (
    metin text,
    uzun  text GENERATED ALWAYS AS (repeat(metin, 20)) STORED
);
CREATE TABLE b_virtual (
    metin text,
    uzun  text GENERATED ALWAYS AS (repeat(metin, 20)) VIRTUAL
);
INSERT INTO b_stored  (metin) SELECT 'kitap' FROM generate_series(1, 10000);
INSERT INTO b_virtual (metin) SELECT 'kitap' FROM generate_series(1, 10000);
SELECT 'STORED' AS tur, pg_size_pretty(pg_relation_size('b_stored')) AS boyut
UNION ALL
SELECT 'VIRTUAL', pg_size_pretty(pg_relation_size('b_virtual'));

-- @example indeks-stored
CREATE INDEX ON fiyat (kdvli);
SELECT indexname FROM pg_indexes WHERE tablename = 'fiyat';

-- @example indeks-virtual error
CREATE INDEX ON fiyat (raf_etiketi);

-- ===== Expression rules =====

-- @example volatile-hata error
CREATE TABLE kupon (kod text GENERATED ALWAYS AS (md5(random()::text)) STORED);

-- @example zaman-hata error
CREATE TABLE siparis (
    tarih date,
    gecen integer GENERATED ALWAYS AS (current_date - tarih) STORED
);

-- @example tarih-metin-hata error
CREATE TABLE etkinlik (
    ad    text,
    tarih date,
    baslik text GENERATED ALWAYS AS (ad || ' ' || tarih) STORED
);

-- @example tarih-metin-cozum
CREATE TABLE etkinlik (
    ad    text,
    tarih date,
    yil   integer GENERATED ALWAYS AS (extract(year FROM tarih)) STORED
);
INSERT INTO etkinlik (ad, tarih) VALUES ('Kitap fuarı', '2026-11-14');
SELECT * FROM etkinlik;

-- @example altsorgu-hata error
CREATE TABLE fatura (
    kitap text,
    tutar numeric GENERATED ALWAYS AS ((SELECT max(net) FROM fiyat)) STORED
);

-- @example zincir-hata error
CREATE TABLE zincir (
    a integer,
    b integer GENERATED ALWAYS AS (a * 2) STORED,
    c integer GENERATED ALWAYS AS (b + 1) STORED
);

-- @example sistem-kolon-hata error
CREATE TABLE adres (x integer, yer text GENERATED ALWAYS AS (ctid::text) STORED);

-- @example tableoid
CREATE TABLE kaynak_tablo (x integer, nereden regclass GENERATED ALWAYS AS (tableoid::regclass) STORED);
INSERT INTO kaynak_tablo (x) VALUES (1);
SELECT * FROM kaynak_tablo;

-- @example varsayilan-ile-hata error
CREATE TABLE ikili (a integer, b integer DEFAULT 0 GENERATED ALWAYS AS (a * 2) STORED);

-- ===== Virtual columns and user-defined functions =====

-- @example kullanici-fonksiyon
CREATE FUNCTION kdv_ekle(n numeric) RETURNS numeric
LANGUAGE sql IMMUTABLE
RETURN round(n * 1.10, 2);

CREATE TABLE f_stored (net numeric, kdvli numeric GENERATED ALWAYS AS (kdv_ekle(net)) STORED);
INSERT INTO f_stored (net) VALUES (100);
SELECT * FROM f_stored;

-- @example kullanici-fonksiyon-virtual error
CREATE TABLE f_virtual (net numeric, kdvli numeric GENERATED ALWAYS AS (kdv_ekle(net)) VIRTUAL);

-- ===== Inheritance =====

-- @example kalitim
CREATE TABLE urun (
    ad    text,
    net   numeric,
    kdvli numeric GENERATED ALWAYS AS (net * 1.10) STORED
);
CREATE TABLE ithal_urun (
    kdvli numeric GENERATED ALWAYS AS (net * 1.20) STORED
) INHERITS (urun);
INSERT INTO urun (ad, net) VALUES ('Dune', 100);
INSERT INTO ithal_urun (ad, net) VALUES ('Dune (İngilizce)', 100);
SELECT tableoid::regclass AS tablo, ad, net, kdvli FROM urun ORDER BY ad;

-- @example kalitim-virtual
CREATE TABLE urun_v (
    ad    text,
    net   numeric,
    kdvli numeric GENERATED ALWAYS AS (net * 1.10) VIRTUAL
);
CREATE TABLE ithal_urun_v (
    kdvli numeric GENERATED ALWAYS AS (net * 1.20) VIRTUAL
) INHERITS (urun_v);
INSERT INTO ithal_urun_v (ad, net) VALUES ('Dune (İngilizce)', 100);
SELECT 'üst tablodan' AS okunan, kdvli FROM urun_v
UNION ALL
SELECT 'alt tablodan', kdvli FROM ithal_urun_v;

-- @example kalitim-tur-hata error
CREATE TABLE urun_karisik (
    kdvli numeric GENERATED ALWAYS AS (net * 1.20) VIRTUAL
) INHERITS (urun);
