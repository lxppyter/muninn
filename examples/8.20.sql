-- 8.20 pg_lsn Type
-- Martı Otel: the DBA measures how much WAL a bulk load writes and how far
-- a replica is behind. Both are differences between two WAL positions.

-- @example hesap
SELECT '16/B374D848'::pg_lsn > '16/B374D000'::pg_lsn AS ileride_mi,
       '16/B374D848'::pg_lsn - '16/B374D000'::pg_lsn AS bayt_farki;

-- @example kurulum
CREATE TABLE lsn_olcum (an text PRIMARY KEY, lsn pg_lsn NOT NULL);
CREATE TABLE konaklama (konaklama_no integer, not_metni text);
INSERT INTO lsn_olcum VALUES ('once', pg_current_wal_insert_lsn());

-- @example toplu-yukleme
INSERT INTO konaklama
SELECT n, 'misafir notu ' || n FROM generate_series(1, 10000) AS n;
INSERT INTO lsn_olcum VALUES ('sonra', pg_current_wal_insert_lsn());
SELECT pg_typeof(s.lsn - o.lsn) AS fark_tipi,
       s.lsn - o.lsn > 0 AS wal_yazildi,
       pg_size_pretty(s.lsn - o.lsn) AS yazilan_wal
FROM lsn_olcum o, lsn_olcum s
WHERE o.an = 'once' AND s.an = 'sonra';

-- @example replika
SELECT application_name,
       pg_size_pretty(pg_current_wal_lsn() - replay_lsn) AS gecikme
FROM pg_stat_replication;

-- @example metin-karsilastirma
SELECT '9/A0000000' > '16/B374D848'               AS metin_olarak,
       '9/A0000000'::pg_lsn > '16/B374D848'::pg_lsn AS pg_lsn_olarak;
