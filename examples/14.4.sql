-- 14.4 Populating a Database
-- Cüzdan: every night 200,000 bank transactions arrive as a CSV file and
-- are loaded into an empty table. We compare loading with indexes in place
-- and building them afterwards, then look at the planner before ANALYZE.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
SET default_statistics_target = 1000;   -- ANALYZE reads every row: stable estimates
CREATE TABLE kaynak AS
SELECT g AS id,
       date '2026-03-01' + (g % 30) AS tarih,
       (ARRAY['market','fatura','ulaşım','yemek','eğlence'])[1 + (g % 10) / 4 + (g % 10) / 9] AS kategori,
       round(((g::bigint * 7919) % 500000) / 100.0, 2) AS tutar
FROM generate_series(1, 200000) AS g;
COPY kaynak TO '/tmp/ekstre.csv' WITH (FORMAT csv);
DROP TABLE kaynak;
CREATE TEMP TABLE olcum (ad text PRIMARY KEY, lsn pg_lsn);
SELECT pg_size_pretty((pg_stat_file('/tmp/ekstre.csv')).size) AS dosya;

-- @example indeksli
CREATE TABLE hareketler1 (
  id int PRIMARY KEY, tarih date NOT NULL, kategori text NOT NULL, tutar numeric(10,2) NOT NULL
) WITH (autovacuum_enabled = false);
CREATE INDEX h1_tutar ON hareketler1 (tutar);
CREATE INDEX h1_kategori ON hareketler1 (kategori);
INSERT INTO olcum VALUES ('indeksli', pg_current_wal_insert_lsn());
COPY hareketler1 FROM '/tmp/ekstre.csv' WITH (FORMAT csv);
SELECT pg_size_pretty(pg_current_wal_insert_lsn() - lsn) AS uretilen_wal
FROM olcum WHERE ad = 'indeksli';

-- @example indekssiz
CREATE TABLE hareketler2 (
  id int NOT NULL, tarih date NOT NULL, kategori text NOT NULL, tutar numeric(10,2) NOT NULL
) WITH (autovacuum_enabled = false);
INSERT INTO olcum VALUES ('indekssiz', pg_current_wal_insert_lsn());
COPY hareketler2 FROM '/tmp/ekstre.csv' WITH (FORMAT csv);
ALTER TABLE hareketler2 ADD PRIMARY KEY (id);
CREATE INDEX h2_tutar ON hareketler2 (tutar);
CREATE INDEX h2_kategori ON hareketler2 (kategori);
SELECT pg_size_pretty(pg_current_wal_insert_lsn() - lsn) AS uretilen_wal
FROM olcum WHERE ad = 'indekssiz';

-- @example boyutlar
SELECT c.relname AS indeks, pg_size_pretty(pg_relation_size(c.oid)) AS boyut
FROM pg_class c
WHERE c.relname IN ('h1_tutar', 'h2_tutar', 'hareketler1_pkey', 'hareketler2_pkey')
ORDER BY c.relname;

-- @example analyzesiz
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, tutar FROM hareketler2 WHERE kategori = 'market';

-- @example analyze
ANALYZE hareketler2;
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, tutar FROM hareketler2 WHERE kategori = 'market';
