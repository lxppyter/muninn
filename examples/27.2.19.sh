# 27.2.19 pg_stat_database: one row per database plus shared objects;
# commits and rollbacks, the buffer cache hit ratio, temporary files from a
# sort larger than work_mem, a deadlock, and how sessions ended (killed,
# fatal). Counters are reset with pg_stat_reset() before each part; PIDs in
# the deadlock message are masked.

# @example kur
initdb -D /srv/defter/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/defter/veri/postgresql.conf
echo "autovacuum = off" >> /srv/defter/veri/postgresql.conf
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
psql -q -c "CREATE DATABASE defter"
psql -d defter -q -c "CREATE TABLE hesaplar (id int PRIMARY KEY, bakiye numeric)" -c "INSERT INTO hesaplar SELECT g, 1000 FROM generate_series(1, 100000) g"
psql -c "SELECT datid, datname, numbackends FROM pg_stat_database ORDER BY datid"

# @example islemler
psql -d defter -q -c "SELECT pg_stat_reset()" > /dev/null
for i in 1 2 3 4 5; do psql -d defter -q -c "UPDATE hesaplar SET bakiye = bakiye + 1 WHERE id = $i"; done
psql -d defter -c "BEGIN" -c "UPDATE hesaplar SET bakiye = 0" -c "ROLLBACK" > /dev/null
psql -d defter -c "SELECT 1 / 0" 2>&1
psql -d defter -c "SELECT xact_commit >= 5 AS bes_commit_var, xact_rollback, tup_updated FROM pg_stat_database WHERE datname = 'defter'"

# @example isabet
pg_ctl -D /srv/defter/veri restart -m fast -l /srv/defter/veri.log > /dev/null
psql -d defter -c "SELECT count(*) FROM hesaplar" -c "SELECT count(*) FROM hesaplar" > /dev/null
psql -d defter -c "SELECT blks_read > 0 AS diskten, blks_hit > blks_read AS bellekten_fazla, round(100.0 * blks_hit / (blks_hit + blks_read)) > 90 AS oran_90_ustu FROM pg_stat_database WHERE datname = 'defter'"

# @example gecici
psql -d defter -q -c "SELECT pg_stat_reset()" > /dev/null
psql -d defter -c "SET work_mem = '64kB'" -c "SELECT id FROM hesaplar ORDER BY bakiye DESC, id OFFSET 99999"
psql -d defter -c "SELECT temp_files, temp_bytes > 0 AS diske_yazdi FROM pg_stat_database WHERE datname = 'defter'"

# @example kilitlenme error
psql -d defter -q -c "SELECT pg_stat_reset()" > /dev/null
(echo "SET deadlock_timeout = '10s';"; echo "BEGIN;"; echo "UPDATE hesaplar SET bakiye = bakiye - 100 WHERE id = 1;"; sleep 2; echo "UPDATE hesaplar SET bakiye = bakiye + 100 WHERE id = 2;"; echo "COMMIT;") | psql -d defter -q > /dev/null 2>&1 &
sleep 1
psql -d defter -c "BEGIN" -c "UPDATE hesaplar SET bakiye = bakiye - 50 WHERE id = 2" -c "SELECT pg_sleep(2)" -c "UPDATE hesaplar SET bakiye = bakiye + 50 WHERE id = 1" -c "COMMIT" 2>&1 | grep -E '^(ERROR|DETAIL|HINT)' | sed -E 's/[Pp]rocess [0-9]+/process …/g; s/transaction [0-9]+/transaction …/g; s/relation [0-9]+/relation …/g; s/database [0-9]+/database …/g'
wait
psql -d defter -c "SELECT deadlocks FROM pg_stat_database WHERE datname = 'defter'"
exit 1

# @example oturumlar
psql -d defter -q -c "SELECT pg_stat_reset()" > /dev/null
PGAPPNAME=unutulan psql -d defter -c "SELECT pg_sleep(30)" > /dev/null 2>&1 &
until [ "$(psql -Atc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'unutulan'")" = 1 ]; do sleep 0.2; done
psql -Atc "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE application_name = 'unutulan'"
wait
(echo "SET idle_session_timeout = '1s';"; sleep 2; echo "SELECT 1;") | psql -d defter -q > /dev/null 2>&1
psql -d defter -c "SELECT sessions_killed, sessions_fatal, sessions_abandoned FROM pg_stat_database WHERE datname = 'defter'"
