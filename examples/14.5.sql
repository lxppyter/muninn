-- 14.5 Non-Durable Settings
-- Martı Otel: every night 200,000 price rows from the channel manager are
-- loaded into a staging table, checked and copied into the real table. The
-- staging data can always be downloaded again, so it does not need to survive a crash.

-- @example kurulum
CREATE TEMP TABLE olcum (ad text PRIMARY KEY, lsn pg_lsn);
SELECT current_setting('synchronous_commit') AS synchronous_commit,
       current_setting('fsync') AS fsync,
       current_setting('wal_level') AS wal_level;

-- @example logged
CREATE TABLE fiyat_ara (oda int, gun date, fiyat numeric(8,2));
INSERT INTO olcum VALUES ('logged', pg_current_wal_insert_lsn());
INSERT INTO fiyat_ara
SELECT 100 + g % 200, date '2026-06-01' + g / 200, 3000 + g % 2000
FROM generate_series(1, 200000) AS g;
SELECT pg_size_pretty(pg_current_wal_insert_lsn() - lsn) AS uretilen_wal FROM olcum WHERE ad = 'logged';

-- @example unlogged
CREATE UNLOGGED TABLE fiyat_ara_u (oda int, gun date, fiyat numeric(8,2));
INSERT INTO olcum VALUES ('unlogged', pg_current_wal_insert_lsn());
INSERT INTO fiyat_ara_u
SELECT 100 + g % 200, date '2026-06-01' + g / 200, 3000 + g % 2000
FROM generate_series(1, 200000) AS g;
SELECT pg_size_pretty(pg_current_wal_insert_lsn() - lsn) AS uretilen_wal FROM olcum WHERE ad = 'unlogged';

-- @example kalicilik
SELECT relname AS tablo,
       CASE relpersistence WHEN 'p' THEN 'kalıcı (logged)' WHEN 'u' THEN 'unlogged' WHEN 't' THEN 'geçici' END AS tur
FROM pg_class WHERE relname IN ('fiyat_ara', 'fiyat_ara_u', 'olcum') ORDER BY relname;

-- @example set-logged
INSERT INTO olcum VALUES ('set-logged', pg_current_wal_insert_lsn());
ALTER TABLE fiyat_ara_u SET LOGGED;
SELECT pg_size_pretty(pg_current_wal_insert_lsn() - lsn) AS uretilen_wal FROM olcum WHERE ad = 'set-logged';

-- @example sync-commit
SET synchronous_commit = off;
SHOW synchronous_commit;
RESET synchronous_commit;
