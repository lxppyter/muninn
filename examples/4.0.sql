-- 4.0 Reading the SQL examples
-- Sayfa kitapçısı: what a box shows, and the same statements run two ways:
-- all at once as one message (one implicit transaction) and one by one.

-- @setup
DROP DATABASE IF EXISTS arsiv;

-- @example kurulum
CREATE TABLE kitaplar (
    id     integer PRIMARY KEY,
    baslik text NOT NULL,
    stok   integer
);
INSERT INTO kitaplar VALUES
    (1, 'Kuyucaklı Yusuf', 12),
    (2, 'Tutunamayanlar', 4),
    (3, 'Saatleri Ayarlama Enstitüsü', NULL);
SELECT * FROM kitaplar ORDER BY id;

-- @example iki-sorgu
SELECT count(*) AS kitap_sayisi FROM kitaplar;
SELECT baslik FROM kitaplar WHERE stok < 10;

-- @example birlikte error
INSERT INTO kitaplar VALUES (4, 'İnce Memed', 7);
INSERT INTO kitaplar VALUES (1, 'Çift kayıt', 1);
INSERT INTO kitaplar VALUES (5, 'Kürk Mantolu Madonna', 3);

-- @example birlikte-sonra
SELECT id, baslik FROM kitaplar ORDER BY id;

-- @example tek-tek tek-tek error
INSERT INTO kitaplar VALUES (4, 'İnce Memed', 7);
INSERT INTO kitaplar VALUES (1, 'Çift kayıt', 1);
INSERT INTO kitaplar VALUES (5, 'Kürk Mantolu Madonna', 3);

-- @example tek-tek-sonra
SELECT id, baslik FROM kitaplar ORDER BY id;

-- @example create-db error
CREATE DATABASE arsiv;
CREATE TABLE eski_siparisler (id integer, tarih date);

-- @example create-db-tek tek-tek
CREATE DATABASE arsiv;
CREATE TABLE eski_siparisler (id integer, tarih date);
SELECT current_database();

-- @example enum-tip
CREATE TYPE durum AS ENUM ('hazirlaniyor', 'kargoda');

-- @example enum error
ALTER TYPE durum ADD VALUE 'teslim';
SELECT 'teslim'::durum;

-- @example enum-tek tek-tek
ALTER TYPE durum ADD VALUE 'teslim';
SELECT 'teslim'::durum;

-- @example aborted tek-tek error
BEGIN;
INSERT INTO kitaplar VALUES (1, 'Çift kayıt', 1);
SELECT count(*) FROM kitaplar;
ROLLBACK;
SELECT count(*) FROM kitaplar;
