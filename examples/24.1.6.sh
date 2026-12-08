# 24.1.6 The Autovacuum Daemon: the vacuum threshold (50 + 0.2 * reltuples)
# seen through PostgreSQL 19's pg_stat_autovacuum_scores (do_vacuum flips when
# dead tuples pass it), a per-table scale factor, autovacuum turned on and
# vacuuming/analyzing the tables by itself (log_autovacuum_min_duration = 0),
# and a slow autovacuum worker in pg_stat_activity and pg_stat_progress_vacuum
# being canceled.

# @example kur
initdb -D /srv/marti/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/marti/veri/postgresql.conf
echo "autovacuum = off" >> /srv/marti/veri/postgresql.conf
pg_ctl -D /srv/marti/veri -l /srv/marti/veri.log start > /dev/null
psql -q -c "CREATE DATABASE marti"
psql -d marti -q -c "CREATE TABLE rezervasyonlar (id int PRIMARY KEY, oda int, durum text)" -c "INSERT INTO rezervasyonlar SELECT g, g % 120, 'onaylı' FROM generate_series(1, 10000) g" -c "VACUUM ANALYZE rezervasyonlar"
psql -c "SELECT name, setting FROM pg_settings WHERE name IN ('autovacuum_naptime', 'autovacuum_max_workers', 'autovacuum_vacuum_threshold', 'autovacuum_vacuum_scale_factor', 'autovacuum_analyze_threshold', 'autovacuum_analyze_scale_factor', 'autovacuum_vacuum_insert_threshold', 'autovacuum_vacuum_cost_delay') ORDER BY name"

# @example esik-alti
psql -d marti -c "UPDATE rezervasyonlar SET durum = 'iptal' WHERE id <= 1000"
psql -d marti -c "SELECT n_dead_tup FROM pg_stat_user_tables WHERE relname = 'rezervasyonlar'"
psql -d marti -c "SELECT relname, round(vacuum_score::numeric, 2) AS vacuum_score FROM pg_stat_autovacuum_scores WHERE relname = 'rezervasyonlar'"

# @example esik-ustu
psql -d marti -c "UPDATE rezervasyonlar SET durum = 'iptal' WHERE id BETWEEN 1001 AND 2500"
psql -d marti -c "SELECT n_dead_tup FROM pg_stat_user_tables WHERE relname = 'rezervasyonlar'"
psql -d marti -c "SELECT relname, round(vacuum_score::numeric, 2) AS vacuum_score FROM pg_stat_autovacuum_scores WHERE relname = 'rezervasyonlar'"

# @example tablo
psql -d marti -q -c "CREATE TABLE misafirler (id int PRIMARY KEY, ad text, puan int)" -c "INSERT INTO misafirler SELECT g, 'Misafir ' || g, 0 FROM generate_series(1, 10000) g" -c "VACUUM ANALYZE misafirler"
psql -d marti -c "UPDATE misafirler SET puan = 5 WHERE id <= 300"
psql -d marti -c "SELECT relname, round(vacuum_score::numeric, 2) AS vacuum_score FROM pg_stat_autovacuum_scores WHERE relname = 'misafirler'"
psql -d marti -c "ALTER TABLE misafirler SET (autovacuum_vacuum_scale_factor = 0.01)"
psql -d marti -c "SELECT relname, round(vacuum_score::numeric, 2) AS vacuum_score FROM pg_stat_autovacuum_scores WHERE relname = 'misafirler'"

# @example calisir
psql -q -c "ALTER SYSTEM SET autovacuum = on" -c "ALTER SYSTEM SET autovacuum_naptime = '1s'" -c "ALTER SYSTEM SET log_autovacuum_min_duration = 0" -c "SELECT pg_reload_conf()" > /dev/null
until [ "$(psql -d marti -Atc "SELECT count(*) FROM pg_stat_user_tables WHERE last_autovacuum IS NOT NULL AND last_autoanalyze IS NOT NULL")" = 2 ]; do sleep 1; done
psql -d marti -c "SELECT relname, n_dead_tup, autovacuum_count, autoanalyze_count FROM pg_stat_user_tables ORDER BY relname"
grep -m 1 -o 'automatic vacuum of table "marti.public.rezervasyonlar".*' /srv/marti/veri.log

# @example izleme
psql -d marti -q -c "CREATE TABLE konaklamalar (id int PRIMARY KEY, gece int) WITH (autovacuum_vacuum_cost_delay = 100, autovacuum_vacuum_cost_limit = 10)" -c "INSERT INTO konaklamalar SELECT g, 1 FROM generate_series(1, 100000) g"
until [ "$(psql -d marti -Atc "SELECT count(*) FROM pg_stat_activity WHERE backend_type = 'autovacuum worker' AND query LIKE '%konaklamalar%'")" = 1 ]; do sleep 1; done
psql -d marti -c "SELECT backend_type, query FROM pg_stat_activity WHERE backend_type = 'autovacuum worker'"
psql -d marti -c "SELECT relid::regclass AS tablo, heap_blks_total FROM pg_stat_progress_vacuum"
psql -d marti -c "SELECT pg_cancel_backend(pid) FROM pg_stat_activity WHERE backend_type = 'autovacuum worker'"
until grep -q 'canceling autovacuum task' /srv/marti/veri.log; do sleep 1; done
grep -m 1 -A 1 "canceling autovacuum task" /srv/marti/veri.log | sed -E "s/block [0-9]+/block …/"
