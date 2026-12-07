# 26.4 Hot Standby: what a standby can and cannot run, a long query cancelled
# because VACUUM on the primary removed rows its snapshot needed, a lock
# conflict from DROP TABLE on the primary, pg_stat_database_conflicts, and
# hot_standby_feedback keeping the rows (and the bloat) on the primary.

# @example kur
initdb -D /srv/okul/birincil > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/okul/birincil/postgresql.conf
echo "autovacuum = off" >> /srv/okul/birincil/postgresql.conf
pg_ctl -D /srv/okul/birincil -l /srv/okul/birincil.log start > /dev/null
psql -q -c "CREATE DATABASE okul"
psql -d okul -q -c "CREATE TABLE notlar (id int PRIMARY KEY, ogrenci text, ders text, puan int)" -c "INSERT INTO notlar SELECT g, 'öğrenci ' || g, 'Matematik', 50 + g % 50 FROM generate_series(1, 10000) g" -c "CREATE TABLE duyurular (id int, metin text)" -c "INSERT INTO duyurular VALUES (1, 'Veli toplantısı cuma')"
pg_basebackup -D /srv/okul/replika -R -c fast
echo "max_standby_streaming_delay = '3s'" >> /srv/okul/replika/postgresql.conf
pg_ctl -D /srv/okul/replika -o "-p 5433" -l /srv/okul/replika.log start -w > /dev/null
until [ "$(psql -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
psql -p 5433 -d okul -c "SELECT count(*), round(avg(puan), 1) AS ortalama FROM notlar"
psql -p 5433 -c "SHOW hot_standby" -c "SHOW max_standby_streaming_delay"

# @example yasak error
psql -p 5433 -d okul -c "CREATE TEMP TABLE rapor AS SELECT * FROM notlar"
psql -p 5433 -d okul -c "SELECT * FROM notlar WHERE id = 1 FOR UPDATE"
exit 1

# @example snapshot error
cat > /srv/okul/rapor.sql <<'SQL'
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT count(*) AS once FROM notlar;
SELECT pg_sleep(15);
SELECT count(*) AS sonra FROM notlar;
COMMIT;
SQL
psql -p 5433 -d okul -f /srv/okul/rapor.sql > /srv/okul/rapor1.txt 2>&1 &
sleep 1
psql -d okul -c "DELETE FROM notlar WHERE id > 5000" -c "VACUUM notlar"
wait
cat /srv/okul/rapor1.txt
exit 1

# @example kilit error
cat > /srv/okul/duyuru.sql <<'SQL'
\set ON_ERROR_STOP on
BEGIN;
SELECT metin FROM duyurular;
SELECT pg_sleep(15);
COMMIT;
SQL
psql -p 5433 -d okul -f /srv/okul/duyuru.sql > /srv/okul/duyuru.txt 2>&1 &
sleep 1
psql -d okul -c "DROP TABLE duyurular"
wait
cat /srv/okul/duyuru.txt
exit 1

# @example sayac
psql -p 5433 -c "SELECT pg_stat_force_next_flush()" > /dev/null
psql -p 5433 -c "SELECT datname, confl_snapshot, confl_lock FROM pg_stat_database_conflicts WHERE datname = 'okul'"

# @example feedback
psql -p 5433 -q -c "ALTER SYSTEM SET hot_standby_feedback = on" -c "SELECT pg_reload_conf()" > /dev/null
psql -p 5433 -d okul -f /srv/okul/rapor.sql > /srv/okul/rapor2.txt 2>&1 &
until [ -n "$(psql -Atc "SELECT backend_xmin FROM pg_stat_replication")" ]; do sleep 0.2; done
psql -Atc "SELECT 'backend_xmin dolu: ' || (backend_xmin IS NOT NULL) FROM pg_stat_replication"
psql -d okul -c "DELETE FROM notlar WHERE id > 2500"
psql -d okul -c "VACUUM (VERBOSE) notlar" 2>&1 | grep -m 1 -o "tuples: .*"
wait
cat /srv/okul/rapor2.txt
