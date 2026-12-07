-- 19.11 Client Connection Defaults
-- Sayfa kitapçısı: statement_timeout, a read-only report role, search_path
-- and time zone.

-- @setup
DROP ROLE IF EXISTS rapor;

-- @example ayarlar
SELECT name, setting, unit
FROM pg_settings
WHERE name IN ('statement_timeout', 'lock_timeout', 'idle_in_transaction_session_timeout',
               'idle_session_timeout', 'transaction_timeout', 'search_path',
               'default_transaction_isolation', 'default_transaction_read_only', 'TimeZone')
ORDER BY name;

-- @example kurulum
CREATE TABLE kitaplar (id int PRIMARY KEY, baslik text NOT NULL, stok int NOT NULL);
INSERT INTO kitaplar VALUES (1, 'Kuyucaklı Yusuf', 12), (2, 'Tutunamayanlar', 4);
CREATE ROLE rapor LOGIN;
GRANT SELECT, INSERT ON kitaplar TO rapor;
ALTER ROLE rapor SET statement_timeout = '2s';
ALTER ROLE rapor SET default_transaction_read_only = on;
CREATE EXTENSION dblink;

-- @example statement-timeout error
SET LOCAL statement_timeout = '200ms';
SELECT pg_sleep(1);

-- @example rapor-ayarlar
SELECT * FROM dblink(format('dbname=%s user=rapor', current_database()),
  $$SELECT name, setting, source FROM pg_settings
    WHERE name IN ('statement_timeout', 'default_transaction_read_only') ORDER BY name$$)
  AS t(name text, setting text, source text);

-- @example rapor-yazamaz error
SELECT dblink_exec(format('dbname=%s user=rapor', current_database()),
  $$INSERT INTO kitaplar VALUES (3, 'Saatleri Ayarlama Enstitüsü', 7)$$);

-- @example rapor-kapatir
SELECT dblink_connect('rapor', format('dbname=%s user=rapor', current_database()));
SELECT dblink_exec('rapor', 'SET default_transaction_read_only = off');
SELECT dblink_exec('rapor', $$INSERT INTO kitaplar VALUES (3, 'Saatleri Ayarlama Enstitüsü', 7)$$);
SELECT dblink_disconnect('rapor');
SELECT id, baslik FROM kitaplar ORDER BY id;

-- @example search-path
CREATE SCHEMA magaza;
CREATE TABLE magaza.kitaplar (id int PRIMARY KEY, baslik text NOT NULL);
INSERT INTO magaza.kitaplar VALUES (1, 'Mağaza kopyası');
SET LOCAL search_path = magaza, public;
SELECT current_schemas(false), baslik FROM kitaplar WHERE id = 1;

-- @example saat-dilimi
SET LOCAL TimeZone = 'Europe/Istanbul';
SELECT timestamptz '2026-12-07 09:00:00+00' AS istanbul;
SET LOCAL TimeZone = 'UTC';
SELECT timestamptz '2026-12-07 09:00:00+00' AS utc;

-- @example temizle
DROP TABLE kitaplar;
DROP ROLE rapor;
