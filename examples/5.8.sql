-- 5.8 Modifying Tables
-- Cüzdan has 100,000 accounts and the requirements keep changing.
-- Patili Kliniği shows what happens when other objects depend on a column.

-- ===== The table we will change =====

-- @example kurulum
CREATE TABLE hesap (
    hesap_no  integer PRIMARY KEY,
    sahibi    text NOT NULL,
    bakiye    numeric(10,2) NOT NULL DEFAULT 0,
    telefon   text
);
INSERT INTO hesap
SELECT i, 'Müşteri ' || i, (i % 1000) * 1.5, '0532' || lpad(i::text, 7, '0')
FROM generate_series(1, 100000) AS i;
SELECT * FROM hesap ORDER BY hesap_no LIMIT 3;

-- ===== 5.8.1 Adding a column =====

-- @example kolon-ekle
ALTER TABLE hesap ADD COLUMN eposta text;
SELECT hesap_no, sahibi, eposta FROM hesap ORDER BY hesap_no LIMIT 3;

-- @example sabit-varsayilan
ALTER TABLE hesap ADD COLUMN para_birimi text NOT NULL DEFAULT 'TRY';
SELECT hesap_no, para_birimi FROM hesap ORDER BY hesap_no LIMIT 3;

-- @example missing-deger
SELECT attname AS kolon, atthasmissing AS eksik_deger_var, attmissingval AS eksik_deger
FROM pg_attribute
WHERE attrelid = 'hesap'::regclass AND attname IN ('eposta', 'para_birimi');

-- @example degisken-varsayilan
ALTER TABLE hesap ADD COLUMN kayit_ani timestamptz DEFAULT clock_timestamp();
SELECT count(DISTINCT kayit_ani) > 1 AS farkli_degerler_var,
       min(kayit_ani) < max(kayit_ani) AS ilk_son_farkli,
       count(*) AS satir
FROM hesap;

-- @example now-varsayilan
ALTER TABLE hesap ADD COLUMN guncellendi timestamptz DEFAULT now();
SELECT count(DISTINCT guncellendi) AS farkli_deger, count(*) AS satir FROM hesap;

-- @example kisitli-kolon error
ALTER TABLE hesap ADD COLUMN gunluk_limit numeric DEFAULT 0 CHECK (gunluk_limit > 0);

-- @example kisitli-kolon-tamam
ALTER TABLE hesap ADD COLUMN gunluk_limit numeric DEFAULT 5000 CHECK (gunluk_limit > 0);
SELECT hesap_no, gunluk_limit FROM hesap ORDER BY hesap_no LIMIT 2;

-- ===== 5.8.2 Removing a column =====

-- @example kolon-sil
ALTER TABLE hesap DROP COLUMN kayit_ani;
SELECT attnum, attname, attisdropped
FROM pg_attribute
WHERE attrelid = 'hesap'::regclass AND attnum > 0
ORDER BY attnum;

-- @example klinik-kurulum
CREATE TABLE sahip (
    sahip_id  integer PRIMARY KEY,
    ad        text NOT NULL,
    tc_no     text UNIQUE
);
CREATE TABLE hayvan (
    ad        text,
    sahip_tc  text REFERENCES sahip (tc_no)
);
INSERT INTO sahip VALUES (1, 'Elif', '111'), (2, 'Kerem', '222');
INSERT INTO hayvan VALUES ('Pamuk', '111');
SELECT * FROM hayvan;

-- @example fk-kolon-sil error
ALTER TABLE sahip DROP COLUMN tc_no;

-- @example fk-kolon-cascade
ALTER TABLE sahip DROP COLUMN tc_no CASCADE;
SELECT conname, contype FROM pg_constraint
WHERE conrelid IN ('sahip'::regclass, 'hayvan'::regclass)
ORDER BY conname;

-- @example cascade-sonrasi
INSERT INTO hayvan VALUES ('Boncuk', '999');
SELECT * FROM hayvan ORDER BY ad;

-- ===== 5.8.3 Adding a constraint =====

-- @example kisit-ekle-hata error
UPDATE hesap SET bakiye = -20 WHERE hesap_no = 42;
ALTER TABLE hesap ADD CONSTRAINT bakiye_eksi_olamaz CHECK (bakiye >= 0);

-- @example eksi-hesaplar
UPDATE hesap SET bakiye = -20 WHERE hesap_no IN (42, 77);
SELECT hesap_no, bakiye FROM hesap WHERE bakiye < 0 ORDER BY hesap_no;

-- @example not-valid
ALTER TABLE hesap ADD CONSTRAINT bakiye_eksi_olamaz CHECK (bakiye >= 0) NOT VALID;
SELECT conname, convalidated FROM pg_constraint WHERE conname = 'bakiye_eksi_olamaz';

-- @example not-valid-yeni-satir error
INSERT INTO hesap (hesap_no, sahibi, bakiye) VALUES (100001, 'Yeni', -5);

-- @example not-valid-eski-satir
SELECT hesap_no, bakiye FROM hesap WHERE hesap_no IN (42, 77) ORDER BY hesap_no;

-- @example validate-hata error
ALTER TABLE hesap VALIDATE CONSTRAINT bakiye_eksi_olamaz;

-- @example validate-tamam
UPDATE hesap SET bakiye = 0 WHERE bakiye < 0;
ALTER TABLE hesap VALIDATE CONSTRAINT bakiye_eksi_olamaz;
SELECT conname, convalidated FROM pg_constraint WHERE conname = 'bakiye_eksi_olamaz';

-- @example tablo-kisitlari
ALTER TABLE hesap ADD CHECK (sahibi <> '');
ALTER TABLE hesap ADD CONSTRAINT telefon_tekil UNIQUE (telefon);
SELECT conname AS kisit, pg_get_constraintdef(oid) AS tanim
FROM pg_constraint
WHERE conrelid = 'hesap'::regclass
ORDER BY conname;

-- @example set-not-null error
UPDATE hesap SET eposta = 'm' || hesap_no || '@ornek.com' WHERE hesap_no > 10;
ALTER TABLE hesap ALTER COLUMN eposta SET NOT NULL;

-- @example set-not-null-tekrar
ALTER TABLE hesap ALTER COLUMN sahibi SET NOT NULL;
ALTER TABLE hesap ALTER COLUMN sahibi SET NOT NULL;
SELECT count(*) AS sahibi_not_null_sayisi FROM pg_constraint
WHERE conrelid = 'hesap'::regclass AND contype = 'n' AND conkey = ARRAY[2::int2];

-- ===== 5.8.4 Removing a constraint =====

-- @example kisit-sil
ALTER TABLE hesap DROP CONSTRAINT hesap_sahibi_check;
SELECT conname FROM pg_constraint WHERE conrelid = 'hesap'::regclass AND contype = 'c' ORDER BY conname;

-- @example pk-sil error
CREATE TABLE hareket (
    hareket_id  integer PRIMARY KEY,
    hesap_no    integer REFERENCES hesap
);
ALTER TABLE hesap DROP CONSTRAINT hesap_pkey;

-- @example drop-not-null
ALTER TABLE hesap ALTER COLUMN telefon DROP NOT NULL;
ALTER TABLE hesap ALTER COLUMN bakiye DROP NOT NULL;
SELECT attname, attnotnull FROM pg_attribute
WHERE attrelid = 'hesap'::regclass AND attname IN ('telefon', 'bakiye')
ORDER BY attname;

-- ===== 5.8.5 Changing a default =====

-- @example default-degis
ALTER TABLE hesap ALTER COLUMN para_birimi SET DEFAULT 'EUR';
INSERT INTO hesap (hesap_no, sahibi) VALUES (100002, 'Hans');
SELECT para_birimi, count(*) FROM hesap GROUP BY para_birimi ORDER BY para_birimi;

-- @example default-sil
ALTER TABLE hesap ALTER COLUMN eposta DROP DEFAULT;
ALTER TABLE hesap ALTER COLUMN para_birimi DROP DEFAULT;
SELECT attname, atthasdef FROM pg_attribute
WHERE attrelid = 'hesap'::regclass AND attname IN ('eposta', 'para_birimi')
ORDER BY attname;

-- ===== 5.8.6 Changing a data type =====

-- @example tip-genislet
ALTER TABLE hesap ALTER COLUMN bakiye TYPE numeric(14,2);
SELECT format_type(atttypid, atttypmod) AS tip FROM pg_attribute
WHERE attrelid = 'hesap'::regclass AND attname = 'bakiye';

-- @example tip-hata error
ALTER TABLE hesap ALTER COLUMN telefon TYPE bigint;

-- @example tip-using
ALTER TABLE hesap ALTER COLUMN telefon TYPE bigint USING telefon::bigint;
SELECT hesap_no, telefon FROM hesap ORDER BY hesap_no LIMIT 3;

-- @example tip-veri-hata error
UPDATE hesap SET sahibi = 'Müşteri 1 (VIP)' WHERE hesap_no = 1;
ALTER TABLE hesap ALTER COLUMN sahibi TYPE varchar(12);

-- @example tip-default-hata error
CREATE TABLE kart (
    kart_no  text,
    cvv      text DEFAULT 'yok'
);
INSERT INTO kart VALUES ('4000', '123');
ALTER TABLE kart ALTER COLUMN cvv TYPE integer USING cvv::integer;

-- @example tip-default-cozum
CREATE TABLE kart (
    kart_no  text,
    cvv      text DEFAULT 'yok'
);
INSERT INTO kart VALUES ('4000', '123');
ALTER TABLE kart ALTER COLUMN cvv DROP DEFAULT;
ALTER TABLE kart ALTER COLUMN cvv TYPE integer USING cvv::integer;
SELECT * FROM kart;

-- @example tip-kisit-surpriz
CREATE TABLE kupon (
    kod     text,
    oran    numeric CHECK (oran <= 0.5)
);
INSERT INTO kupon VALUES ('YAZ', 0.25);
ALTER TABLE kupon ALTER COLUMN oran TYPE integer;
SELECT * FROM kupon;
SELECT pg_get_constraintdef(oid) AS kisit FROM pg_constraint WHERE conrelid = 'kupon'::regclass AND contype = 'c';

-- ===== 5.8.7 / 5.8.8 Renaming =====

-- @example gorunum
CREATE VIEW zengin_hesaplar AS
    SELECT hesap_no, sahibi, bakiye FROM hesap WHERE bakiye > 1400;
SELECT count(*) FROM zengin_hesaplar;

-- @example kolon-adi
ALTER TABLE hesap RENAME COLUMN sahibi TO musteri_adi;
SELECT * FROM zengin_hesaplar ORDER BY hesap_no LIMIT 2;

-- @example gorunum-tanimi
SELECT pg_get_viewdef('zengin_hesaplar') AS tanim;

-- @example tablo-adi
ALTER TABLE hesap RENAME TO cuzdan_hesap;
SELECT count(*) FROM zengin_hesaplar;

-- @example eski-ad error
SELECT count(*) FROM hesap;

-- @example kisit-adi-kalir
SELECT conname FROM pg_constraint WHERE conrelid = 'cuzdan_hesap'::regclass AND contype = 'p';

-- ===== Locks =====

-- @example kilit
BEGIN;
ALTER TABLE cuzdan_hesap ALTER COLUMN eposta SET DEFAULT '';
SELECT mode FROM pg_locks WHERE relation = 'cuzdan_hesap'::regclass AND granted;
COMMIT;
