-- 19.5 Write Ahead Log
-- Martı Otel: WAL settings, and why a checkpoint makes the next writes
-- produce much more WAL (full page writes).

-- @example ayarlar
SELECT name, setting, unit, context
FROM pg_settings
WHERE name IN ('wal_level', 'synchronous_commit', 'full_page_writes', 'wal_compression',
               'checkpoint_timeout', 'max_wal_size', 'min_wal_size',
               'checkpoint_completion_target', 'checkpoint_warning', 'log_checkpoints')
ORDER BY name;

-- @example kurulum
CREATE TABLE fiyatlar (oda int PRIMARY KEY, gece date NOT NULL, fiyat numeric(8,2) NOT NULL)
  WITH (fillfactor = 90);
INSERT INTO fiyatlar SELECT g, date '2027-01-01', 2000 FROM generate_series(1, 100000) AS g;
CREATE TEMP TABLE olcum (basla pg_lsn);
SELECT pg_size_pretty(pg_table_size('fiyatlar')) AS boyut,
       pg_relation_size('fiyatlar') / 8192 AS sayfa;

-- @example checkpoint-sonra
CHECKPOINT;
INSERT INTO olcum VALUES (pg_current_wal_insert_lsn());
UPDATE fiyatlar SET fiyat = fiyat + 10 WHERE oda % 50 = 0;
SELECT pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_insert_lsn(), basla)) AS wal FROM olcum;

-- @example checkpointsiz
TRUNCATE olcum;
INSERT INTO olcum VALUES (pg_current_wal_insert_lsn());
UPDATE fiyatlar SET fiyat = fiyat + 10 WHERE oda % 50 = 0;
SELECT pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_insert_lsn(), basla)) AS wal FROM olcum;
