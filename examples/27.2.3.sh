# 27.2.3 pg_stat_activity: backend types, three client sessions (idle in
# transaction, waiting on a lock, running pg_sleep) with application_name,
# state, wait_event_type/wait_event, the blocking pid, transaction age and
# backend_xmin, query_id with compute_query_id, and
# idle_in_transaction_session_timeout ending a forgotten transaction.

# @example kur
initdb -D /srv/kargo/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kargo/veri/postgresql.conf
echo "compute_query_id = on" >> /srv/kargo/veri/postgresql.conf
pg_ctl -D /srv/kargo/veri -l /srv/kargo/veri.log start > /dev/null
psql -q -c "CREATE DATABASE kargo"
psql -d kargo -q -c "CREATE TABLE gonderiler (id int PRIMARY KEY, durum text)" -c "INSERT INTO gonderiler VALUES (1, 'yolda')"
psql -c "SELECT backend_type, count(*) FROM pg_stat_activity GROUP BY 1 ORDER BY 1"

# @example oturumlar
(echo "BEGIN; UPDATE gonderiler SET durum = 'dağıtımda' WHERE id = 1;"; sleep 5; echo "COMMIT;") | PGAPPNAME=sube psql -d kargo > /dev/null 2>&1 &
sleep 1
PGAPPNAME=kurye psql -d kargo -c "UPDATE gonderiler SET durum = 'teslim' WHERE id = 1" > /dev/null 2>&1 &
PGAPPNAME=rapor psql -d kargo -c "SELECT pg_sleep(4)" > /dev/null 2>&1 &
sleep 1
psql -d kargo -c "SELECT application_name, state, wait_event_type, wait_event, query FROM pg_stat_activity WHERE datname = 'kargo' AND pid <> pg_backend_pid() ORDER BY application_name"
psql -d kargo -c "SELECT a.application_name AS bekleyen, b.application_name AS engelleyen FROM pg_stat_activity a JOIN pg_stat_activity b ON b.pid = ANY (pg_blocking_pids(a.pid)) WHERE a.datname = 'kargo'"
psql -d kargo -c "SELECT application_name, xact_start IS NOT NULL AS islem_acik, backend_xid IS NOT NULL AS xid_var, backend_xmin IS NOT NULL AS xmin_var, query_id IS NOT NULL AS query_id_var FROM pg_stat_activity WHERE datname = 'kargo' AND pid <> pg_backend_pid() ORDER BY application_name"
wait

# @example zaman-asimi error
(echo "SET idle_in_transaction_session_timeout = '2s';"; echo "BEGIN;"; echo "SELECT durum FROM gonderiler WHERE id = 1;"; sleep 4; echo "SELECT 'hâlâ burada';") | psql -d kargo 2>&1
