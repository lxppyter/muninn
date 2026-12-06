-- 6.3 Deleting Data
-- Hızlı Kargo: cancelled and old shipments are cleaned up. Every cleanup
-- is a DELETE, and the WHERE decides what goes.

-- @example kurulum
CREATE TABLE gonderi (
    takip_no       text PRIMARY KEY,
    alici          text NOT NULL,
    durum          text NOT NULL,
    teslim_tarihi  date
);
CREATE TABLE fatura (
    fatura_no  integer PRIMARY KEY,
    takip_no   text REFERENCES gonderi,
    tutar      numeric(8,2)
);
INSERT INTO gonderi VALUES
    ('HK-101', 'Ali', 'teslim', '2026-11-20'),
    ('HK-102', 'Berk', 'iptal', NULL),
    ('HK-103', 'Cansu', 'teslim', '2026-11-28'),
    ('HK-104', 'Dila', 'yolda', NULL),
    ('HK-105', 'Emre', 'iptal', NULL),
    ('HK-106', 'Feyza', 'teslim', '2026-12-04');
INSERT INTO fatura VALUES (1, 'HK-101', 85.00), (2, 'HK-103', 140.00);
SELECT * FROM gonderi ORDER BY takip_no;

-- @example kosul
DELETE FROM gonderi WHERE durum = 'iptal';
SELECT takip_no, durum FROM gonderi ORDER BY takip_no;

-- @example sifir
DELETE FROM gonderi WHERE takip_no = 'HK-999';

-- @example tarih-null
CREATE TABLE gonderi_kopya AS SELECT * FROM gonderi;
-- Intent: keep only what was delivered in December, delete everything else.
DELETE FROM gonderi_kopya WHERE NOT (teslim_tarihi >= '2026-12-01');
SELECT takip_no, durum, teslim_tarihi FROM gonderi_kopya ORDER BY takip_no;

-- @example fk-hata error
DELETE FROM gonderi WHERE takip_no = 'HK-101';

-- @example fk-sira
DELETE FROM fatura WHERE takip_no = 'HK-101';
DELETE FROM gonderi WHERE takip_no = 'HK-101';
SELECT takip_no FROM gonderi ORDER BY takip_no;

-- @example hepsi
CREATE TABLE gonderi_deneme AS SELECT * FROM gonderi;
DELETE FROM gonderi_deneme;
SELECT count(*) AS kalan FROM gonderi_deneme;

-- @example hepsi-tablo
SELECT count(*) AS kolon_sayisi FROM information_schema.columns
WHERE table_name = 'gonderi_deneme';
