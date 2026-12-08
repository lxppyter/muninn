# 24.2 Routine Reindexing: a B-tree index keeps its size after most rows are
# deleted (VACUUM cannot free pages that still hold a few entries), pgstattuple
# shows the low leaf density, REINDEX rebuilds it compactly, REINDEX
# CONCURRENTLY does the same without blocking writes, and a canceled
# REINDEX CONCURRENTLY leaves an invalid _ccnew index behind.

# @example kur
initdb -D /srv/patili/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/patili/veri/postgresql.conf
echo "autovacuum = off" >> /srv/patili/veri/postgresql.conf
pg_ctl -D /srv/patili/veri -l /srv/patili/veri.log start > /dev/null
psql -q -c "CREATE DATABASE patili"
psql -d patili -q -c "CREATE EXTENSION pgstattuple" -c "CREATE TABLE muayeneler (id int PRIMARY KEY, hayvan_id int, notlar text)" -c "INSERT INTO muayeneler SELECT g, g % 5000, 'kontrol' FROM generate_series(1, 200000) g" -c "CREATE INDEX muayeneler_hayvan_idx ON muayeneler (hayvan_id)"
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_pkey')) AS boyut, round(avg_leaf_density) AS doluluk FROM pgstatindex('muayeneler_pkey')"

# @example sisme
psql -d patili -c "DELETE FROM muayeneler WHERE id % 10 <> 0" -c "VACUUM muayeneler"
psql -d patili -c "SELECT count(*) FROM muayeneler"
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_pkey')) AS boyut, round(avg_leaf_density) AS doluluk FROM pgstatindex('muayeneler_pkey')"

# @example reindex
psql -d patili -c "REINDEX INDEX muayeneler_pkey"
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_pkey')) AS boyut, round(avg_leaf_density) AS doluluk FROM pgstatindex('muayeneler_pkey')"

# @example kilit error
psql -d patili -c "BEGIN" -c "REINDEX INDEX muayeneler_hayvan_idx" -c "SELECT pg_sleep(4)" -c "ROLLBACK" > /srv/patili/reindex.txt 2>&1 &
sleep 1
psql -d patili -c "SET lock_timeout = '1s'" -c "SELECT count(*) FROM muayeneler WHERE id = 10"
wait
exit 1

# @example concurrently
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_hayvan_idx')) AS once"
psql -d patili -c "REINDEX INDEX CONCURRENTLY muayeneler_hayvan_idx"
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_hayvan_idx')) AS sonra"

# @example yarim error
psql -d patili -c "BEGIN" -c "SELECT count(*) FROM muayeneler" -c "SELECT pg_sleep(4)" -c "COMMIT" > /srv/patili/uzun.txt 2>&1 &
sleep 1
psql -d patili -c "SET statement_timeout = '2s'" -c "REINDEX INDEX CONCURRENTLY muayeneler_hayvan_idx" 2>&1 | sed -E "s#transaction [0-9]+/[0-9]+#transaction …#"
wait
psql -d patili -c "SELECT c.relname, i.indisvalid FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid WHERE i.indrelid = 'muayeneler'::regclass ORDER BY 1"
exit 1

# @example temizle
psql -d patili -c "DROP INDEX CONCURRENTLY muayeneler_hayvan_idx_ccnew"
psql -d patili -c "SELECT c.relname, i.indisvalid FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid WHERE i.indrelid = 'muayeneler'::regclass ORDER BY 1"
