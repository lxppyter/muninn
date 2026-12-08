# 24.1.2 Recovering Disk Space: an UPDATE of every row doubles the table
# (dead tuples in pg_stat_user_tables), VACUUM makes the space reusable but
# does not shrink the file, the next UPDATE reuses it, VACUUM truncating empty
# pages at the end, VACUUM FULL shrinking the file under an ACCESS EXCLUSIVE
# lock, and an open transaction keeping dead rows (dead but not yet removable).

# @example kur
initdb -D /srv/kargo/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kargo/veri/postgresql.conf
echo "autovacuum = off" >> /srv/kargo/veri/postgresql.conf
pg_ctl -D /srv/kargo/veri -l /srv/kargo/veri.log start > /dev/null
psql -q -c "CREATE DATABASE kargo"
psql -d kargo -q -c "CREATE TABLE gonderiler (id int PRIMARY KEY, il text, durum text, agirlik numeric)" -c "INSERT INTO gonderiler SELECT g, 'İzmir', 'yolda', 2.5 FROM generate_series(1, 100000) g"
psql -d kargo -c "VACUUM gonderiler" -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo"

# @example olu
psql -d kargo -c "UPDATE gonderiler SET durum = 'dağıtımda'"
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo" -c "SELECT n_live_tup, n_dead_tup FROM pg_stat_user_tables WHERE relname = 'gonderiler'"

# @example vacuum
psql -d kargo -c "VACUUM (VERBOSE) gonderiler" 2>&1 | grep -m 1 -o 'tuples: .*'
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo" -c "SELECT n_live_tup, n_dead_tup FROM pg_stat_user_tables WHERE relname = 'gonderiler'"

# @example yeniden
psql -d kargo -c "UPDATE gonderiler SET durum = 'teslim'"
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo"

# @example kesme
psql -d kargo -c "VACUUM gonderiler" -c "DELETE FROM gonderiler WHERE id > 50000" -c "VACUUM (VERBOSE) gonderiler" 2>&1 | grep -E 'DELETE|truncated'
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo"

# @example kilit error
psql -d kargo -c "BEGIN" -c "SELECT count(*) FROM gonderiler" -c "SELECT pg_sleep(4)" -c "COMMIT" > /srv/kargo/rapor.txt 2>&1 &
sleep 1
psql -d kargo -c "SET lock_timeout = '1s'" -c "VACUUM FULL gonderiler"
wait
exit 1

# @example full
psql -d kargo -c "UPDATE gonderiler SET durum = 'arşiv' WHERE id <= 25000" -c "VACUUM gonderiler" > /dev/null
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS once"
psql -d kargo -c "VACUUM FULL gonderiler"
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS sonra"

# @example engel
psql -d kargo -c "BEGIN ISOLATION LEVEL REPEATABLE READ" -c "SELECT count(*) FROM gonderiler" -c "SELECT pg_sleep(6)" -c "COMMIT" > /srv/kargo/uzun.txt 2>&1 &
sleep 1
psql -d kargo -c "UPDATE gonderiler SET agirlik = 3"
psql -d kargo -c "VACUUM (VERBOSE) gonderiler" 2>&1 | grep -m 1 -o 'tuples: .*'
psql -Atc "SELECT 'en eski snapshot: ' || state || ', ' || (backend_xmin IS NOT NULL) FROM pg_stat_activity WHERE query LIKE '%pg_sleep(6)%' AND pid <> pg_backend_pid()"
wait
psql -d kargo -c "VACUUM (VERBOSE) gonderiler" 2>&1 | grep -m 1 -o 'tuples: .*'
