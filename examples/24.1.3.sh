# 24.1.3 Updating Planner Statistics: a bulk load after ANALYZE leaves the
# planner with stale column statistics (n_mod_since_analyze, bad estimate),
# ANALYZE fixes the estimate, per-column statistics target changes the size of
# pg_stats, and autovacuum analyzes partitions but never the partitioned parent.

# @example kur
initdb -D /srv/market/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/market/veri/postgresql.conf
echo "autovacuum = off" >> /srv/market/veri/postgresql.conf
pg_ctl -D /srv/market/veri -l /srv/market/veri.log start > /dev/null
psql -q -c "CREATE DATABASE market"
psql -d market -q -c "CREATE TABLE satislar (id int PRIMARY KEY, kategori text, urun_kodu int, tutar numeric)" -c "INSERT INTO satislar SELECT g, 'sebze', g, 25 FROM generate_series(1, 10000) g"
psql -d market -c "ANALYZE satislar" -c "SELECT n_live_tup, n_mod_since_analyze, last_analyze IS NOT NULL AS analiz_var FROM pg_stat_user_tables WHERE relname = 'satislar'"

# @example bayat
psql -d market -c "INSERT INTO satislar SELECT g, 'meyve', g, 40 FROM generate_series(10001, 30000) g"
psql -d market -c "SELECT n_live_tup, n_mod_since_analyze FROM pg_stat_user_tables WHERE relname = 'satislar'"
psql -d market -c "EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT * FROM satislar WHERE kategori = 'meyve'"

# @example analyze
psql -d market -c "ANALYZE satislar"
psql -d market -c "EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT * FROM satislar WHERE kategori = 'meyve'"
psql -d market -c "SELECT n_mod_since_analyze, analyze_count FROM pg_stat_user_tables WHERE relname = 'satislar'"

# @example hedef
psql -d market -c "SHOW default_statistics_target"
psql -d market -c "SELECT attname, array_length(histogram_bounds, 1) AS sinir FROM pg_stats WHERE tablename = 'satislar' AND attname = 'urun_kodu'"
psql -d market -c "ALTER TABLE satislar ALTER COLUMN urun_kodu SET STATISTICS 500" -c "ANALYZE satislar (urun_kodu)"
psql -d market -c "SELECT attname, array_length(histogram_bounds, 1) AS sinir FROM pg_stats WHERE tablename = 'satislar' AND attname = 'urun_kodu'"

# @example bolumlu
psql -d market -q -c "CREATE TABLE siparisler (id int, sube text, tutar numeric) PARTITION BY LIST (sube)" -c "CREATE TABLE siparisler_izmir PARTITION OF siparisler FOR VALUES IN ('İzmir')" -c "CREATE TABLE siparisler_bursa PARTITION OF siparisler FOR VALUES IN ('Bursa')"
psql -d market -c "INSERT INTO siparisler SELECT g, CASE WHEN g % 2 = 0 THEN 'İzmir' ELSE 'Bursa' END, 10 FROM generate_series(1, 20000) g"
psql -q -c "ALTER SYSTEM SET autovacuum = on" -c "ALTER SYSTEM SET autovacuum_naptime = '1s'" -c "SELECT pg_reload_conf()" > /dev/null
until [ "$(psql -d market -Atc "SELECT count(*) FROM pg_stat_user_tables WHERE relname LIKE 'siparisler_%' AND last_autoanalyze IS NOT NULL")" = 2 ]; do sleep 1; done
psql -d market -c "SELECT c.relname, c.relkind, s.last_autoanalyze IS NOT NULL AS otomatik_analiz FROM pg_class c LEFT JOIN pg_stat_all_tables s ON s.relid = c.oid WHERE c.relname LIKE 'siparisler%' ORDER BY 1"
psql -d market -c "SELECT count(*) AS ust_tablo_istatistigi FROM pg_stats WHERE tablename = 'siparisler'"

# @example elle
psql -d market -c "ANALYZE siparisler"
psql -d market -c "SELECT count(*) AS ust_tablo_istatistigi FROM pg_stats WHERE tablename = 'siparisler'"
psql -d market -c "SELECT reltuples FROM pg_class WHERE relname = 'siparisler'"
