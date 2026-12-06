-- 6.1 Inserting Data
-- Martı Otel: reservations arrive from the front desk, the phone and a
-- waiting list. Every one of them is an INSERT.

-- @example kurulum
CREATE TABLE rezervasyon (
    rez_no   integer,
    misafir  text NOT NULL,
    oda      integer,
    gece     integer DEFAULT 1,
    durum    text DEFAULT 'beklemede'
);

-- @example sirali
INSERT INTO rezervasyon VALUES (1, 'Ayla Demir', 101, 3, 'onaylı');
SELECT * FROM rezervasyon;

-- @example adli
INSERT INTO rezervasyon (durum, misafir, rez_no, oda, gece)
VALUES ('onaylı', 'Bora Şen', 2, 102, 2);
SELECT * FROM rezervasyon WHERE rez_no = 2;

-- @example sira-hata error
INSERT INTO rezervasyon VALUES ('Cem Ak', 3, 103);

-- @example sessiz-karisma
INSERT INTO rezervasyon VALUES (4, 'Deniz Er', 2, 104);
SELECT * FROM rezervasyon WHERE rez_no = 4;

-- @example eksik
INSERT INTO rezervasyon (rez_no, misafir, oda) VALUES (5, 'Ece Tan', 105);
SELECT * FROM rezervasyon WHERE rez_no = 5;

-- @example soldan
INSERT INTO rezervasyon VALUES (6, 'Fırat Yıldız');
SELECT * FROM rezervasyon WHERE rez_no = 6;

-- @example eksik-hata error
INSERT INTO rezervasyon (rez_no, oda) VALUES (7, 107);

-- @example default-kelime
INSERT INTO rezervasyon (rez_no, misafir, oda, gece, durum)
VALUES (8, 'Gül Ay', 108, DEFAULT, 'onaylı');
SELECT * FROM rezervasyon WHERE rez_no = 8;

-- @example default-values
CREATE TABLE kapi_sayaci (kapi text DEFAULT 'ana giriş', adet integer DEFAULT 1);
INSERT INTO kapi_sayaci DEFAULT VALUES;
INSERT INTO kapi_sayaci DEFAULT VALUES;
SELECT * FROM kapi_sayaci;

-- @example default-values-hata error
INSERT INTO rezervasyon DEFAULT VALUES;

-- @example coklu
INSERT INTO rezervasyon (rez_no, misafir, oda, gece) VALUES
    (9, 'Hakan Öz', 201, 2),
    (10, 'Irmak Su', 202, 5),
    (11, 'Jale Kar', 203, 1);
SELECT rez_no, misafir, oda, gece FROM rezervasyon WHERE rez_no >= 9 ORDER BY rez_no;

-- @example coklu-hata error
INSERT INTO rezervasyon (rez_no, misafir, oda) VALUES
    (12, 'Kaan Uz', 204),
    (13, NULL, 205);

-- @example coklu-hata-sonra
SELECT count(*) AS rez_12_13 FROM rezervasyon WHERE rez_no IN (12, 13);

-- @example sorgudan
CREATE TABLE bekleme_listesi (misafir text, oda integer, istek_tarihi date);
INSERT INTO bekleme_listesi VALUES
    ('Leyla Ok', 301, '2026-12-06'), ('Murat Han', 302, '2026-12-06'), ('Nil Ece', 303, '2026-12-05');
INSERT INTO rezervasyon (rez_no, misafir, oda)
SELECT 100 + row_number() OVER (ORDER BY misafir), misafir, oda
FROM bekleme_listesi WHERE istek_tarihi = '2026-12-06';
SELECT * FROM rezervasyon WHERE rez_no > 100 ORDER BY rez_no;

-- @example sorgudan-bos
INSERT INTO rezervasyon (rez_no, misafir, oda)
SELECT 200, misafir, oda FROM bekleme_listesi WHERE istek_tarihi = '2027-01-01';
