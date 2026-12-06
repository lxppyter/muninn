-- 5.7 Temporal Tables
-- Martı Otel: room prices change by season, rooms close for renovation,
-- and bookings may only use a room while it is in service.

-- ===== The docs' example =====

-- @example dok-products
CREATE EXTENSION btree_gist;
CREATE TABLE products (
    product_no integer,
    price      numeric,
    valid_at   daterange,
    PRIMARY KEY (product_no, valid_at WITHOUT OVERLAPS)
);
INSERT INTO products VALUES
    (5, 5.00, '[2020-01-01,2022-01-01)'),
    (5, 8.00, '[2022-01-01,)'),
    (6, 9.00, '[2021-01-01,2024-01-01)');
SELECT * FROM products ORDER BY product_no, valid_at;

-- ===== Application time: room prices =====

-- @example fiyat-kurulum
CREATE TABLE oda_fiyati (
    oda    integer,
    fiyat  numeric NOT NULL,
    donem  daterange,
    PRIMARY KEY (oda, donem WITHOUT OVERLAPS)
);
INSERT INTO oda_fiyati VALUES
    (101, 2400, '[2026-01-01,2026-06-01)'),
    (101, 4200, '[2026-06-01,2026-09-01)'),
    (101, 2600, '[2026-09-01,)'),
    (102, 3100, '[2026-01-01,)');
SELECT * FROM oda_fiyati ORDER BY oda, donem;

-- @example fiyat-o-gun
SELECT oda, fiyat
FROM oda_fiyati
WHERE donem @> date '2026-07-15'
ORDER BY oda;

-- @example fiyat-her-gun
SELECT g::date AS gece, f.fiyat
FROM generate_series(date '2026-05-30', date '2026-06-02', interval '1 day') AS g
JOIN oda_fiyati f ON f.oda = 101 AND f.donem @> g::date
ORDER BY gece;

-- @example fiyat-cakisma error
INSERT INTO oda_fiyati VALUES (101, 5000, '[2026-08-15,2026-09-15)');

-- @example fiyat-bitisik
INSERT INTO oda_fiyati VALUES (103, 2000, '[2026-01-01,2026-04-01)'),
                              (103, 2200, '[2026-04-01,2026-07-01)');
SELECT * FROM oda_fiyati WHERE oda = 103 ORDER BY donem;

-- @example fiyat-bos error
INSERT INTO oda_fiyati VALUES (104, 1800, 'empty');

-- @example fiyat-null error
INSERT INTO oda_fiyati VALUES (104, 1800, NULL);

-- @example unique-null
CREATE TABLE kampanya (
    kod    text,
    donem  daterange,
    UNIQUE (kod, donem WITHOUT OVERLAPS)
);
INSERT INTO kampanya VALUES ('ERKEN', NULL), ('ERKEN', NULL);
SELECT * FROM kampanya;

-- @example unique-bos error
INSERT INTO kampanya VALUES ('YAZ', 'empty');

-- @example arka-plan
SELECT conname AS kisit,
       contype AS tur,
       pg_get_constraintdef(oid) AS tanim
FROM pg_constraint
WHERE conrelid = 'oda_fiyati'::regclass AND contype = 'p';

-- @example arka-plan-indeks
SELECT indexname, indexdef FROM pg_indexes WHERE tablename = 'oda_fiyati';

-- @example btree-gist-yok error
DROP EXTENSION btree_gist CASCADE;
CREATE TABLE deneme (
    oda    integer,
    donem  daterange,
    PRIMARY KEY (oda, donem WITHOUT OVERLAPS)
);

-- ===== Changing part of a period =====

-- @example portion-yok error
UPDATE oda_fiyati FOR PORTION OF donem FROM '2026-07-10' TO '2026-07-20'
SET fiyat = 5000
WHERE oda = 101;

-- @example elle-bol
-- A festival week: 101 costs 5000 between 10 and 20 July.
DELETE FROM oda_fiyati WHERE oda = 101 AND donem = '[2026-06-01,2026-09-01)';
INSERT INTO oda_fiyati VALUES
    (101, 4200, '[2026-06-01,2026-07-10)'),
    (101, 5000, '[2026-07-10,2026-07-20)'),
    (101, 4200, '[2026-07-20,2026-09-01)');
SELECT * FROM oda_fiyati WHERE oda = 101 ORDER BY donem;

-- @example elle-bol-yanlis error
-- New Year prices, added before the open-ended period is shortened.
INSERT INTO oda_fiyati VALUES (101, 6000, '[2026-12-30,2027-01-02)');

-- @example elle-bol-dogru
UPDATE oda_fiyati SET donem = '[2026-09-01,2026-12-30)'
WHERE oda = 101 AND donem = '[2026-09-01,)';
INSERT INTO oda_fiyati VALUES
    (101, 6000, '[2026-12-30,2027-01-02)'),
    (101, 2600, '[2027-01-02,)');
SELECT * FROM oda_fiyati WHERE oda = 101 AND donem && '[2026-09-01,)' ORDER BY donem;

-- ===== Temporal foreign keys =====

-- @example oda-kurulum
CREATE TABLE oda (
    oda_no    integer,
    tip       text NOT NULL,
    hizmette  daterange,
    PRIMARY KEY (oda_no, hizmette WITHOUT OVERLAPS)
);
INSERT INTO oda VALUES
    (101, 'standart',        '[2025-01-01,2026-07-03)'),
    (101, 'deniz manzaralı', '[2026-07-03,)'),
    (102, 'standart',        '[2025-01-01,2026-07-15)'),
    (102, 'standart',        '[2026-08-01,)');
SELECT * FROM oda ORDER BY oda_no, hizmette;

-- @example rez-kurulum
CREATE TABLE rezervasyon (
    rez_no   integer,
    oda_no   integer,
    misafir  text,
    kalis    daterange,
    PRIMARY KEY (rez_no, kalis WITHOUT OVERLAPS),
    FOREIGN KEY (oda_no, PERIOD kalis) REFERENCES oda (oda_no, PERIOD hizmette)
);
INSERT INTO rezervasyon VALUES
    (1, 101, 'Yılmaz ailesi', '[2026-07-01,2026-07-05)'),
    (2, 102, 'Can Demir',     '[2026-07-10,2026-07-14)');
SELECT * FROM rezervasyon ORDER BY rez_no;

-- @example rez-tadilat error
INSERT INTO rezervasyon VALUES (3, 102, 'Ece Kaya', '[2026-07-12,2026-07-18)');

-- @example rez-tadilat-sonrasi
INSERT INTO rezervasyon VALUES (3, 102, 'Ece Kaya', '[2026-08-01,2026-08-04)');
SELECT * FROM rezervasyon WHERE rez_no = 3;

-- @example rez-once error
INSERT INTO rezervasyon VALUES (4, 101, 'Mert Ak', '[2024-12-30,2025-01-02)');

-- @example rez-oda-yok error
INSERT INTO rezervasyon VALUES (5, 109, 'Selin', '[2026-07-01,2026-07-03)');

-- @example oda-sil error
DELETE FROM oda WHERE oda_no = 102 AND hizmette = '[2025-01-01,2026-07-15)';

-- @example oda-kisalt error
UPDATE oda SET hizmette = '[2025-01-01,2026-07-11)'
WHERE oda_no = 102 AND hizmette = '[2025-01-01,2026-07-15)';

-- @example oda-kisalt-tamam
UPDATE oda SET hizmette = '[2025-01-01,2026-07-14)'
WHERE oda_no = 102 AND hizmette = '[2025-01-01,2026-07-15)';
SELECT * FROM oda WHERE oda_no = 102 ORDER BY hizmette;

-- @example fk-cascade-yok error
CREATE TABLE temizlik (
    oda_no   integer,
    gun      daterange,
    FOREIGN KEY (oda_no, PERIOD gun) REFERENCES oda (oda_no, PERIOD hizmette) ON DELETE CASCADE
);

-- @example fk-period-tek-taraf error
CREATE TABLE temizlik (
    oda_no   integer,
    gun      daterange,
    FOREIGN KEY (oda_no, gun) REFERENCES oda (oda_no, PERIOD hizmette)
);

-- @example fk-katalog
SELECT conname AS kisit, pg_get_constraintdef(oid) AS tanim
FROM pg_constraint
WHERE conrelid = 'rezervasyon'::regclass AND contype = 'f';

-- ===== Multiranges =====

-- @example multirange
CREATE TABLE personel_vardiya (
    personel  text,
    gunler    datemultirange,
    PRIMARY KEY (personel, gunler WITHOUT OVERLAPS)
);
INSERT INTO personel_vardiya VALUES
    ('Aylin', '{[2026-07-01,2026-07-04),[2026-07-08,2026-07-11)}'),
    ('Aylin', '{[2026-07-04,2026-07-08)}');
SELECT * FROM personel_vardiya ORDER BY personel, gunler;

-- @example multirange-hata error
INSERT INTO personel_vardiya VALUES ('Aylin', '{[2026-07-10,2026-07-12)}');
