-- 5.5 Constraints
-- Three scenarios: the Cüzdan wallet (CHECK), the Patili veterinary clinic
-- (NOT NULL, UNIQUE, PRIMARY KEY, FOREIGN KEY) and Martı Otel (EXCLUDE).

-- ===== 5.5.1 Check constraints: Cüzdan =====

-- @example cuzdan-kurulum
CREATE TABLE hesap (
    sahibi  text,
    bakiye  numeric(10,2) CHECK (bakiye >= 0)
);
INSERT INTO hesap VALUES ('Deniz', 500), ('Arda', 40);
SELECT * FROM hesap ORDER BY sahibi;

-- @example eksi-bakiye error
UPDATE hesap SET bakiye = bakiye - 100 WHERE sahibi = 'Arda';

-- @example transfer-yarim error
UPDATE hesap SET bakiye = bakiye + 100 WHERE sahibi = 'Deniz';
UPDATE hesap SET bakiye = bakiye - 100 WHERE sahibi = 'Arda';

-- @example transfer-sonrasi
SELECT * FROM hesap ORDER BY sahibi;

-- @example isimli-kisit
CREATE TABLE hesap2 (
    sahibi  text,
    bakiye  numeric(10,2) CONSTRAINT bakiye_eksiye_dusemez CHECK (bakiye >= 0)
);
INSERT INTO hesap2 VALUES ('Arda', 40);

-- @example isimli-kisit-hata error
UPDATE hesap2 SET bakiye = -60 WHERE sahibi = 'Arda';

-- @example check-null
INSERT INTO hesap VALUES ('Selin', NULL);
SELECT sahibi, bakiye, bakiye >= 0 AS kontrol_sonucu FROM hesap WHERE sahibi = 'Selin';

-- @example limit-kurulum
CREATE TABLE kart (
    sahibi        text,
    gunluk_limit  numeric(10,2) CHECK (gunluk_limit > 0),
    tek_islem     numeric(10,2) CHECK (tek_islem > 0),
    CONSTRAINT tek_islem_limiti_asamaz CHECK (tek_islem <= gunluk_limit)
);
INSERT INTO kart VALUES ('Deniz', 5000, 2000);
SELECT * FROM kart;

-- @example limit-hata error
INSERT INTO kart VALUES ('Arda', 1000, 1500);

-- @example kisit-listesi
SELECT conname AS kisit,
       pg_get_constraintdef(oid) AS tanim
FROM pg_constraint
WHERE conrelid = 'kart'::regclass
ORDER BY conname;

-- @example varsayilan-ihlal error
CREATE TABLE kampanya (
    ad      text,
    indirim integer DEFAULT 0 CHECK (indirim > 0)
);
INSERT INTO kampanya (ad) VALUES ('Yaz');

-- @example baska-satir-hata error
CREATE TABLE hareket (
    tutar numeric CHECK (tutar <= (SELECT sum(bakiye) FROM hesap))
);

-- @example fonksiyon-degisti
CREATE FUNCTION gecerli_para(p text) RETURNS boolean
LANGUAGE sql IMMUTABLE
RETURN p IN ('TRY', 'EUR');
CREATE TABLE odeme (
    tutar numeric,
    para  text CHECK (gecerli_para(para))
);
INSERT INTO odeme VALUES (100, 'TRY'), (50, 'EUR');
CREATE OR REPLACE FUNCTION gecerli_para(p text) RETURNS boolean
LANGUAGE sql IMMUTABLE
RETURN p = 'TRY';
SELECT tutar, para, gecerli_para(para) AS kurala_uyuyor_mu FROM odeme ORDER BY tutar;

-- @example yeniden-dogrula error
ALTER TABLE odeme DROP CONSTRAINT odeme_para_check;
ALTER TABLE odeme ADD CONSTRAINT odeme_para_check CHECK (gecerli_para(para));

-- ===== 5.5.2 Not-null: Patili veterinary clinic =====

-- @example sahip-notnull
CREATE TABLE sahip (
    sahip_id  integer,
    ad        text NOT NULL,
    telefon   text NOT NULL
);
INSERT INTO sahip VALUES (1, 'Elif', '0532 111 22 33');
SELECT * FROM sahip;

-- @example notnull-hata error
INSERT INTO sahip (sahip_id, ad) VALUES (2, 'Kerem');

-- @example notnull-katalog
SELECT conname AS kisit, contype AS tur, pg_get_constraintdef(oid) AS tanim
FROM pg_constraint
WHERE conrelid = 'sahip'::regclass
ORDER BY conname;

-- @example notnull-check-farki
CREATE TABLE a_notnull (x integer NOT NULL);
CREATE TABLE a_check   (x integer CHECK (x IS NOT NULL));
SELECT c.relname AS tablo, a.attnotnull AS kolon_notnull_isaretli
FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid
WHERE c.relname IN ('a_notnull', 'a_check') AND a.attname = 'x'
ORDER BY tablo;

-- ===== 5.5.3 Unique =====

-- @example cip-kurulum
CREATE TABLE hayvan (
    ad      text NOT NULL,
    tur     text NOT NULL,
    cip_no  text UNIQUE
);
INSERT INTO hayvan VALUES ('Pamuk', 'kedi', '900-111'), ('Karabaş', 'köpek', '900-222');
SELECT * FROM hayvan ORDER BY ad;

-- @example cip-tekrar error
INSERT INTO hayvan VALUES ('Boncuk', 'kedi', '900-111');

-- @example cip-null
INSERT INTO hayvan VALUES ('Zeytin', 'kuş', NULL), ('Fıstık', 'hamster', NULL);
SELECT ad, tur, cip_no FROM hayvan WHERE cip_no IS NULL ORDER BY ad;

-- @example nulls-not-distinct error
CREATE TABLE masa (
    oda_adi  text UNIQUE NULLS NOT DISTINCT
);
INSERT INTO masa VALUES (NULL);
INSERT INTO masa VALUES (NULL);

-- @example coklu-unique
CREATE TABLE asi (
    hayvan_adi  text,
    asi_turu    text,
    yil         integer,
    UNIQUE (hayvan_adi, asi_turu, yil)
);
INSERT INTO asi VALUES
    ('Pamuk', 'kuduz', 2025),
    ('Pamuk', 'kuduz', 2026),
    ('Pamuk', 'karma', 2026);
SELECT * FROM asi ORDER BY asi_turu, yil;

-- @example coklu-unique-hata error
INSERT INTO asi VALUES ('Pamuk', 'kuduz', 2026);

-- @example unique-indeks
SELECT indexname, indexdef FROM pg_indexes WHERE tablename = 'hayvan';

-- @example kismi-unique
CREATE TABLE randevu_kuyrugu (
    hayvan_adi text,
    durum      text
);
CREATE UNIQUE INDEX tek_acik_randevu ON randevu_kuyrugu (hayvan_adi) WHERE durum = 'açık';
INSERT INTO randevu_kuyrugu VALUES
    ('Pamuk', 'kapandı'), ('Pamuk', 'kapandı'), ('Pamuk', 'açık');
SELECT * FROM randevu_kuyrugu ORDER BY durum;

-- @example kismi-unique-hata error
INSERT INTO randevu_kuyrugu VALUES ('Pamuk', 'açık');

-- ===== 5.5.4 Primary key =====

-- @example pk-kurulum
CREATE TABLE veteriner (
    vet_id  integer PRIMARY KEY,
    ad      text NOT NULL
);
INSERT INTO veteriner VALUES (1, 'Dr. Aylin'), (2, 'Dr. Murat');
SELECT * FROM veteriner ORDER BY vet_id;

-- @example pk-null error
INSERT INTO veteriner VALUES (NULL, 'Dr. Can');

-- @example pk-tekrar error
INSERT INTO veteriner VALUES (1, 'Dr. Can');

-- @example pk-ikinci error
CREATE TABLE iki_anahtar (
    a integer PRIMARY KEY,
    b integer PRIMARY KEY
);

-- @example pk-esdeger
CREATE TABLE u_nn (no integer UNIQUE NOT NULL);
CREATE TABLE u_pk (no integer PRIMARY KEY);
SELECT c.relname AS tablo, con.contype AS kisit_turu, a.attnotnull AS not_null,
       i.indisunique AS benzersiz_indeks, i.indisprimary AS birincil
FROM pg_class c
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attname = 'no'
JOIN pg_constraint con ON con.conrelid = c.oid AND con.contype IN ('u', 'p')
JOIN pg_index i ON i.indexrelid = con.conindid
WHERE c.relname IN ('u_nn', 'u_pk')
ORDER BY tablo;

-- ===== 5.5.5 Foreign keys =====

-- @example fk-kurulum
CREATE TABLE musteri (
    musteri_id  integer PRIMARY KEY,
    ad          text NOT NULL
);
CREATE TABLE evcil (
    evcil_id    integer PRIMARY KEY,
    ad          text NOT NULL,
    musteri_id  integer NOT NULL REFERENCES musteri ON DELETE RESTRICT
);
CREATE TABLE muayene (
    muayene_id  integer PRIMARY KEY,
    evcil_id    integer NOT NULL REFERENCES evcil ON DELETE CASCADE,
    vet_id      integer REFERENCES veteriner ON DELETE SET NULL,
    tarih       date NOT NULL
);
INSERT INTO musteri VALUES (1, 'Elif'), (2, 'Kerem');
INSERT INTO evcil VALUES (10, 'Pamuk', 1), (11, 'Karabaş', 1), (12, 'Zeytin', 2);
INSERT INTO muayene VALUES
    (100, 10, 1, '2026-11-02'),
    (101, 10, 2, '2026-11-20'),
    (102, 11, 1, '2026-11-21'),
    (103, 12, 2, '2026-11-25');
SELECT m.muayene_id, e.ad AS evcil, mu.ad AS sahibi, v.ad AS veteriner, m.tarih
FROM muayene m
JOIN evcil e ON e.evcil_id = m.evcil_id
JOIN musteri mu ON mu.musteri_id = e.musteri_id
LEFT JOIN veteriner v ON v.vet_id = m.vet_id
ORDER BY m.muayene_id;

-- @example fk-olmayan error
INSERT INTO evcil VALUES (13, 'Boncuk', 99);

-- @example fk-restrict error
DELETE FROM musteri WHERE musteri_id = 2;

-- @example fk-cascade
DELETE FROM evcil WHERE evcil_id = 10;
SELECT muayene_id, evcil_id, vet_id FROM muayene ORDER BY muayene_id;

-- @example fk-set-null
DELETE FROM veteriner WHERE vet_id = 2;
SELECT muayene_id, evcil_id, vet_id FROM muayene ORDER BY muayene_id;

-- @example fk-no-action error
CREATE TABLE fatura (
    fatura_no   integer PRIMARY KEY,
    muayene_id  integer REFERENCES muayene
);
INSERT INTO fatura VALUES (500, 103);
DELETE FROM muayene WHERE muayene_id = 103;

-- @example fk-null-gecer
INSERT INTO muayene VALUES (104, 11, NULL, '2026-12-01');
SELECT muayene_id, evcil_id, vet_id FROM muayene WHERE muayene_id = 104;

-- @example fk-indeks-yok
SELECT tablename, indexname FROM pg_indexes
WHERE tablename IN ('evcil', 'muayene')
ORDER BY tablename, indexname;

-- @example fk-katalog
SELECT conname AS kisit,
       conrelid::regclass AS tablo,
       confrelid::regclass AS bagli_tablo,
       CASE confdeltype WHEN 'a' THEN 'NO ACTION' WHEN 'r' THEN 'RESTRICT'
            WHEN 'c' THEN 'CASCADE' WHEN 'n' THEN 'SET NULL' WHEN 'd' THEN 'SET DEFAULT' END AS on_delete
FROM pg_constraint
WHERE contype = 'f'
ORDER BY conname;

-- @example oz-referans
CREATE TABLE sube (
    sube_id   integer PRIMARY KEY,
    ad        text NOT NULL,
    bagli_oldugu integer REFERENCES sube
);
INSERT INTO sube VALUES (1, 'Merkez', NULL), (2, 'Kadıköy', 1), (3, 'Moda', 2);
SELECT s.ad, ust.ad AS bagli_oldugu FROM sube s LEFT JOIN sube ust ON ust.sube_id = s.bagli_oldugu ORDER BY s.sube_id;

-- @example match-simple
CREATE TABLE kafes (
    blok  text,
    no    integer,
    PRIMARY KEY (blok, no)
);
INSERT INTO kafes VALUES ('A', 1), ('A', 2);
CREATE TABLE yatis (
    hayvan  text,
    blok    text,
    no      integer,
    FOREIGN KEY (blok, no) REFERENCES kafes
);
INSERT INTO yatis VALUES ('Pamuk', 'Z', NULL);
SELECT * FROM yatis;

-- @example match-full error
CREATE TABLE yatis_full (
    hayvan  text,
    blok    text,
    no      integer,
    FOREIGN KEY (blok, no) REFERENCES kafes MATCH FULL
);
INSERT INTO yatis_full VALUES ('Pamuk', 'Z', NULL);

-- @example set-null-kolon
CREATE TABLE klinik (klinik_id integer PRIMARY KEY);
CREATE TABLE hekim (
    klinik_id  integer REFERENCES klinik ON DELETE CASCADE,
    hekim_id   integer NOT NULL,
    PRIMARY KEY (klinik_id, hekim_id)
);
CREATE TABLE not_kaydi (
    klinik_id  integer REFERENCES klinik ON DELETE CASCADE,
    not_id     integer NOT NULL,
    yazan      integer,
    PRIMARY KEY (klinik_id, not_id),
    FOREIGN KEY (klinik_id, yazan) REFERENCES hekim ON DELETE SET NULL (yazan)
);
INSERT INTO klinik VALUES (1);
INSERT INTO hekim VALUES (1, 7), (1, 8);
INSERT INTO not_kaydi VALUES (1, 1, 7), (1, 2, 8);
DELETE FROM hekim WHERE hekim_id = 7;
SELECT * FROM not_kaydi ORDER BY not_id;

-- @example set-null-tum-kolon error
CREATE TABLE not_kaydi2 (
    klinik_id  integer REFERENCES klinik ON DELETE CASCADE,
    not_id     integer NOT NULL,
    yazan      integer,
    PRIMARY KEY (klinik_id, not_id),
    FOREIGN KEY (klinik_id, yazan) REFERENCES hekim ON DELETE SET NULL
);
INSERT INTO not_kaydi2 VALUES (1, 1, 8);
DELETE FROM hekim WHERE hekim_id = 8;

-- ===== 5.5.6 Exclusion: Martı Otel =====

-- @example otel-kurulum
CREATE EXTENSION btree_gist;
CREATE TABLE rezervasyon (
    oda     integer,
    misafir text,
    kalis   daterange,
    EXCLUDE USING gist (oda WITH =, kalis WITH &&)
);
INSERT INTO rezervasyon VALUES
    (101, 'Yılmaz ailesi', '[2026-07-01,2026-07-05)'),
    (101, 'Ece Kaya',      '[2026-07-05,2026-07-08)'),
    (102, 'Can Demir',     '[2026-07-03,2026-07-06)');
SELECT * FROM rezervasyon ORDER BY oda, kalis;

-- @example otel-cakisma error
INSERT INTO rezervasyon VALUES (101, 'Mert Ak', '[2026-07-04,2026-07-06)');

-- @example otel-unique-yetmez
CREATE TABLE rezervasyon_u (
    oda     integer,
    kalis   daterange,
    UNIQUE (oda, kalis)
);
INSERT INTO rezervasyon_u VALUES
    (101, '[2026-07-01,2026-07-05)'),
    (101, '[2026-07-04,2026-07-06)');
SELECT oda, kalis FROM rezervasyon_u ORDER BY kalis;

-- @example otel-indeks
SELECT indexname, indexdef FROM pg_indexes WHERE tablename = 'rezervasyon';

-- @example circles
CREATE TABLE circles (
    c circle,
    EXCLUDE USING gist (c WITH &&)
);
INSERT INTO circles VALUES ('<(0,0),1>'), ('<(5,0),1>');
SELECT * FROM circles;

-- @example circles-hata error
INSERT INTO circles VALUES ('<(1,0),1>');

-- @example without-overlaps error
CREATE TABLE oda_fiyati (
    oda    integer,
    donem  daterange,
    fiyat  numeric NOT NULL,
    PRIMARY KEY (oda, donem WITHOUT OVERLAPS)
);
INSERT INTO oda_fiyati VALUES (101, '[2026-06-01,2026-09-01)', 4200);
INSERT INTO oda_fiyati VALUES (101, '[2026-08-15,2026-10-01)', 3500);
