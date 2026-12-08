# 27.2.2 Viewing Statistics: the track_* settings, counters of the current
# transaction in pg_stat_xact_* before they reach pg_stat_*, the
# stats_fetch_consistency cache inside a transaction and
# pg_stat_clear_snapshot(), resetting counters, and statistics surviving a
# clean restart but not a crash (immediate shutdown).

# @example kur
initdb -D /srv/cuzdan/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/cuzdan/veri/postgresql.conf
echo "autovacuum = off" >> /srv/cuzdan/veri/postgresql.conf
pg_ctl -D /srv/cuzdan/veri -l /srv/cuzdan/veri.log start > /dev/null
psql -q -c "CREATE DATABASE cuzdan"
psql -d cuzdan -q -c "CREATE TABLE odemeler (id serial PRIMARY KEY, tutar numeric)"
psql -c "SELECT name, setting FROM pg_settings WHERE name LIKE 'track%' OR name = 'stats_fetch_consistency' ORDER BY name"

# @example islem
psql -d cuzdan -c "BEGIN" -c "INSERT INTO odemeler (tutar) SELECT 10 FROM generate_series(1, 100)" -c "SELECT n_tup_ins AS islemde FROM pg_stat_xact_user_tables WHERE relname = 'odemeler'" -c "SELECT n_tup_ins AS genel FROM pg_stat_user_tables WHERE relname = 'odemeler'" -c "COMMIT"
psql -d cuzdan -c "SELECT n_tup_ins AS genel FROM pg_stat_user_tables WHERE relname = 'odemeler'"

# @example onbellek
(echo "BEGIN;"; echo "SELECT n_tup_ins AS ilk FROM pg_stat_user_tables WHERE relname = 'odemeler';"; sleep 2; echo "SELECT n_tup_ins AS ikinci FROM pg_stat_user_tables WHERE relname = 'odemeler';"; echo "SELECT pg_stat_clear_snapshot();"; echo "SELECT n_tup_ins AS temizledikten_sonra FROM pg_stat_user_tables WHERE relname = 'odemeler';"; echo "COMMIT;") | psql -d cuzdan > /srv/cuzdan/okuma.txt 2>&1 &
sleep 1
psql -d cuzdan -c "INSERT INTO odemeler (tutar) SELECT 20 FROM generate_series(1, 50)"
wait
cat /srv/cuzdan/okuma.txt

# @example sifirla
psql -d cuzdan -c "SELECT pg_stat_reset_single_table_counters('odemeler'::regclass)"
psql -d cuzdan -c "SELECT n_tup_ins, stats_reset IS NOT NULL AS sifirlandi FROM pg_stat_user_tables WHERE relname = 'odemeler'"

# @example yeniden
psql -d cuzdan -q -c "INSERT INTO odemeler (tutar) SELECT 30 FROM generate_series(1, 70)"
pg_ctl -D /srv/cuzdan/veri restart -m fast -l /srv/cuzdan/veri.log > /dev/null
psql -d cuzdan -c "SELECT n_tup_ins AS temiz_yeniden_baslatma FROM pg_stat_user_tables WHERE relname = 'odemeler'"
pg_ctl -D /srv/cuzdan/veri stop -m immediate > /dev/null
pg_ctl -D /srv/cuzdan/veri start -l /srv/cuzdan/veri.log > /dev/null
psql -d cuzdan -c "SELECT n_tup_ins AS cokmeden_sonra FROM pg_stat_user_tables WHERE relname = 'odemeler'"
psql -d cuzdan -c "SELECT count(*) AS satirlar FROM odemeler"
