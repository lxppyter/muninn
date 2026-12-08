# 27.4 Progress Reporting: the pg_stat_progress_* views caught while each
# command is running. CREATE INDEX CONCURRENTLY waits behind an open
# transaction, a VACUUM is slowed down with cost-based delay, a COPY FROM
# STDIN pauses half way, a REPACK is reported as VACUUM FULL in the old
# pg_stat_progress_cluster view, and pg_basebackup is throttled with -r.
# Each example waits in an until loop for the row it wants to show, and
# prints comparisons instead of counters that differ between runs.

# @example kur
initdb -D /srv/asm/veri > /dev/null 2>&1
pg_ctl -D /srv/asm/veri -l /srv/asm/veri.log start > /dev/null
psql -q -c "CREATE DATABASE asm"
psql -d asm -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta_id int, notlar text)" -c "INSERT INTO randevular SELECT g, g % 1000, repeat('x', 50) FROM generate_series(1, 1000000) g" -c "VACUUM ANALYZE randevular"
psql -c "SELECT viewname FROM pg_views WHERE viewname LIKE 'pg_stat_progress%' ORDER BY 1"

# @example indeks
(echo "BEGIN; UPDATE randevular SET notlar = 'iptal' WHERE id = 1;"; sleep 3; echo "COMMIT;") | PGAPPNAME=kayit psql -d asm -q > /dev/null 2>&1 &
sleep 0.5
psql -d asm -c "CREATE INDEX CONCURRENTLY randevular_hasta_idx ON randevular (hasta_id)" > /dev/null &
until psql -d asm -Atc "SELECT 1 FROM pg_stat_progress_create_index WHERE phase LIKE 'waiting%'" | grep -q 1; do sleep 0.1; done
psql -d asm -c "SELECT command, phase, lockers_total, lockers_done, current_locker_pid = (SELECT pid FROM pg_stat_activity WHERE application_name = 'kayit') AS bekledigi_kayit FROM pg_stat_progress_create_index"
wait
psql -d asm -c "\di randevular_hasta_idx" | sed -n '4p' | cut -d'|' -f2,4

# @example vakum
psql -d asm -q -c "DELETE FROM randevular WHERE id % 2 = 0"
PGOPTIONS="-c vacuum_cost_delay=100 -c vacuum_cost_limit=1" psql -d asm -c "VACUUM randevular" > /dev/null 2>&1 &
until psql -d asm -Atc "SELECT 1 FROM pg_stat_progress_vacuum WHERE heap_blks_scanned > 0" | grep -q 1; do sleep 0.1; done
psql -d asm -c "SELECT relid::regclass AS tablo, phase, heap_blks_total = (SELECT relpages FROM pg_class WHERE relname = 'randevular') AS tum_tablo, heap_blks_scanned < heap_blks_total AS suruyor, started_by, mode FROM pg_stat_progress_vacuum"
psql -d asm -Atc "SELECT pg_cancel_backend(pid) FROM pg_stat_progress_vacuum" > /dev/null
wait

# @example copy
(echo "COPY randevular FROM STDIN;"; seq 2000001 2005000 | awk '{print $1 "\t7\tyeni"}'; sleep 3; echo '\.') | psql -d asm -q &
until psql -d asm -Atc "SELECT 1 FROM pg_stat_progress_copy WHERE tuples_processed > 0" | grep -q 1; do sleep 0.1; done
psql -d asm -c "SELECT relid::regclass AS tablo, command, type, tuples_processed > 0 AS satir_var, bytes_total FROM pg_stat_progress_copy"
wait
psql -d asm -Atc "SELECT count(*) FROM randevular WHERE id > 2000000"

# @example repack
psql -d asm -c "REPACK randevular" > /dev/null &
until psql -d asm -Atc "SELECT 1 FROM pg_stat_progress_repack" | grep -q 1; do sleep 0.05; done
psql -d asm -c "SELECT relid::regclass AS tablo, command FROM pg_stat_progress_repack" -c "SELECT relid::regclass AS tablo, command FROM pg_stat_progress_cluster"
wait

# @example yedek
pg_basebackup -D /srv/asm/yedek -X stream -r 32k &
until psql -Atc "SELECT 1 FROM pg_stat_progress_basebackup WHERE phase = 'streaming database files'" | grep -q 1; do sleep 0.1; done
psql -c "SELECT phase, backup_total > 0 AS tahmin_var, backup_streamed < backup_total AS suruyor, tablespaces_total, backup_type FROM pg_stat_progress_basebackup"
kill %1
wait
