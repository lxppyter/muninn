# 27.3 Viewing Locks: pg_locks for one session, a lock queue where an
# ALTER TABLE waits behind an open transaction and a plain SELECT waits
# behind the ALTER TABLE, the blocking tree with pg_blocking_pids, the
# log_lock_waits message, and PostgreSQL 19's pg_stat_lock counting waits
# longer than deadlock_timeout. PIDs in log lines are masked.

# @example kur
initdb -D /srv/otel/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/otel/veri/postgresql.conf
pg_ctl -D /srv/otel/veri -l /srv/otel/veri.log start > /dev/null
psql -q -c "CREATE DATABASE otel"
psql -d otel -q -c "CREATE TABLE odalar (no int PRIMARY KEY, durum text)" -c "INSERT INTO odalar SELECT g, 'boş' FROM generate_series(101, 120) g"
psql -c "SHOW deadlock_timeout" -c "SHOW log_lock_waits"
psql -d otel -c "BEGIN" -c "SELECT * FROM odalar WHERE no = 101" -c "SELECT locktype, relation::regclass AS nesne, mode, granted FROM pg_locks WHERE pid = pg_backend_pid() ORDER BY 1, 2" -c "COMMIT"

# @example kuyruk
psql -q -c "SELECT pg_stat_reset_shared('lock')" > /dev/null
(echo "BEGIN; UPDATE odalar SET durum = 'dolu' WHERE no = 101;"; sleep 5; echo "COMMIT;") | PGAPPNAME=resepsiyon psql -d otel -q > /dev/null 2>&1 &
sleep 1
PGAPPNAME=temizlik psql -d otel -c "UPDATE odalar SET durum = 'temizleniyor' WHERE no = 101" > /dev/null 2>&1 &
sleep 0.5
PGAPPNAME=gelistirici psql -d otel -c "ALTER TABLE odalar ADD COLUMN notlar text" > /dev/null 2>&1 &
sleep 0.5
PGAPPNAME=rapor psql -d otel -c "SELECT count(*) FROM odalar" > /dev/null 2>&1 &
sleep 1
psql -d otel -c "SELECT a.application_name, l.locktype, l.mode, l.granted FROM pg_locks l JOIN pg_stat_activity a USING (pid) WHERE NOT l.granted ORDER BY a.application_name"
psql -d otel -c "SELECT a.application_name AS bekleyen, string_agg(b.application_name, ', ' ORDER BY b.application_name) AS engelleyenler FROM pg_stat_activity a JOIN pg_stat_activity b ON b.pid = ANY (pg_blocking_pids(a.pid)) WHERE a.datname = 'otel' GROUP BY 1 ORDER BY 1"
wait

# @example log
grep -m 3 'still waiting for' /srv/otel/veri.log | sed -E 's/process [0-9]+/process …/; s/transaction [0-9]+/transaction …/; s/relation [0-9]+ of database [0-9]+/relation … of database …/; s/ after [0-9.]+ ms/ after … ms/'

# @example pg-stat-lock
psql -c "SELECT locktype, waits, wait_time > 1000 AS bir_saniyeden_uzun FROM pg_stat_lock WHERE waits > 0 ORDER BY locktype"
