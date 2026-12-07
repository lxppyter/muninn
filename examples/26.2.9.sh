# 26.2.9 Read-Your-Writes Consistency: a standby that replays 5 seconds late
# (recovery_min_apply_delay) so the lag is repeatable, a write on the primary
# that the standby does not show yet, WAIT FOR LSN (new in PostgreSQL 19)
# waiting for the commit's LSN, TIMEOUT and NO_THROW, and the rules about
# snapshots and locks held before the wait.

# @example kur
initdb -D /srv/otel/birincil > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/otel/birincil/postgresql.conf
pg_ctl -D /srv/otel/birincil -l /srv/otel/birincil.log start > /dev/null
psql -q -c "CREATE DATABASE otel"
psql -d otel -q -c "CREATE TABLE rezervasyonlar (id int PRIMARY KEY, misafir text, oda int)"
pg_basebackup -D /srv/otel/replika -R -c fast
echo "recovery_min_apply_delay = '5s'" >> /srv/otel/replika/postgresql.conf
pg_ctl -D /srv/otel/replika -o "-p 5433" -l /srv/otel/replika.log start -w > /dev/null
until [ "$(psql -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
psql -p 5433 -c "SHOW recovery_min_apply_delay"

# @example gormuyor
psql -d otel -c "INSERT INTO rezervasyonlar VALUES (1, 'Elif Kaya', 204)"
psql -p 5433 -d otel -c "SELECT * FROM rezervasyonlar"

# @example bekle
LSN=$(psql -d otel -Atq <<'SQL'
INSERT INTO rezervasyonlar VALUES (2, 'Can Demir', 310);
SELECT pg_current_wal_insert_lsn();
SQL
)
echo "uygulama LSN'i sakladı"
psql -p 5433 -d otel <<SQL
WAIT FOR LSN '$LSN';
SELECT * FROM rezervasyonlar ORDER BY id;
SQL

# @example zaman-asimi error
LSN=$(psql -d otel -Atq <<'SQL'
INSERT INTO rezervasyonlar VALUES (3, 'Deniz Ak', 112);
SELECT pg_current_wal_insert_lsn();
SQL
)
psql -p 5433 -d otel -c "WAIT FOR LSN '$LSN' WITH (TIMEOUT '1s')" 2>&1 | sed -E 's|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g'
exit 1

# @example no-throw
LSN=$(psql -d otel -Atq <<'SQL'
INSERT INTO rezervasyonlar VALUES (4, 'Ozan Er', 115);
SELECT pg_current_wal_insert_lsn();
SQL
)
psql -p 5433 -d otel -c "WAIT FOR LSN '$LSN' WITH (TIMEOUT '1s', NO_THROW)"
psql -p 5433 -d otel -c "WAIT FOR LSN '$LSN' WITH (TIMEOUT '10s', NO_THROW)"
psql -d otel -c "WAIT FOR LSN '$LSN' WITH (NO_THROW)"

# @example kilit error
LSN=$(psql -d otel -Atq <<'SQL'
INSERT INTO rezervasyonlar VALUES (5, 'Selin Uz', 401);
SELECT pg_current_wal_insert_lsn();
SQL
)
psql -p 5433 -d otel <<SQL
\set ON_ERROR_STOP on
BEGIN;
SELECT count(*) FROM rezervasyonlar;
WAIT FOR LSN '$LSN';
SQL
