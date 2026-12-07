# 19.12 Lock Management: a daily-partitioned shipments table that outgrows
# a small shared lock table.

# @example kur
initdb -D /srv/kargo/data --auth-local=trust --auth-host=scram-sha-256 > /dev/null 2>&1
cat >> /srv/kargo/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
max_connections = 5
max_locks_per_transaction = 10
max_parallel_workers_per_gather = 0
AYAR
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start > /dev/null
psql -q <<'SQL'
CREATE TABLE gonderiler (gun date NOT NULL, id bigint NOT NULL, sube int NOT NULL) PARTITION BY RANGE (gun);
SELECT format('CREATE TABLE gonderiler_%s PARTITION OF gonderiler FOR VALUES FROM (%L) TO (%L)',
              to_char(d, 'YYYYMMDD'), d::date, d::date + 1)
FROM generate_series(date '2026-01-01', date '2026-04-10', '1 day') AS d
\gexec
SQL
psql -Atc "SELECT count(*) || ' bölüm' FROM pg_inherits WHERE inhparent = 'gonderiler'::regclass"

# @example kilitler
psql -q <<'SQL'
BEGIN;
SELECT count(*) AS gonderi FROM gonderiler;
SELECT fastpath AS hizli_yol, count(*) AS kilit FROM pg_locks WHERE pid = pg_backend_pid() GROUP BY 1 ORDER BY 1;
COMMIT;
SQL

# @example buyut
psql -q <<'SQL'
SELECT format('CREATE TABLE gonderiler_%s PARTITION OF gonderiler FOR VALUES FROM (%L) TO (%L)',
              to_char(d, 'YYYYMMDD'), d::date, d::date + 1)
FROM generate_series(date '2026-04-11', date '2027-12-31', '1 day') AS d
\gexec
SQL
psql -Atc "SELECT count(*) || ' bölüm' FROM pg_inherits WHERE inhparent = 'gonderiler'::regclass"

# @example hata error
psql -c "SELECT count(*) FROM gonderiler"

# @example budama
psql -c "SELECT count(*) FROM gonderiler WHERE gun = '2027-12-07'"

# @example duzelt
psql -q -c "ALTER SYSTEM SET max_locks_per_transaction = 128"
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log restart > /dev/null
psql -c "SELECT count(*) FROM gonderiler"
