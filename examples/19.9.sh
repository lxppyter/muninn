# 19.9 Run-time Statistics: what the cumulative statistics system collects.
# Sinema: a cinema chain's DBA decides which statistics to turn on.

# @example kur
initdb -D /srv/sinema > /dev/null 2>&1
cat >> /srv/sinema/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
track_activity_query_size = 100
CONF
pg_ctl -D /srv/sinema -l /srv/sinema.log -w start > /dev/null
psql -qc "CREATE TABLE bilet (id int PRIMARY KEY, seans int, koltuk text, fiyat numeric)" -c "INSERT INTO bilet SELECT g, g % 300, 'K' || g % 120, 150 + g % 50 FROM generate_series(1, 200000) g"
psql -Atc "SELECT name || ' = ' || setting FROM pg_settings WHERE name IN ('track_activities', 'track_counts', 'track_io_timing', 'track_wal_io_timing', 'track_functions', 'track_cost_delay_timing', 'stats_fetch_consistency', 'compute_query_id') ORDER BY name"

# @example sorgu-boyu
#? track_activity_query_size = 100: pg_stat_activity'deki sorgu metni 100 bayttan sonra kesilir.
psql -Atc "SELECT pg_sleep(2) /* $(printf 'uzun bir yorum %.0s' $(seq 1 20)) */" > /dev/null &
sleep 1
psql -Atc "SELECT 'görünen uzunluk: ' || length(query) || ' bayt' FROM pg_stat_activity WHERE query LIKE 'SELECT pg_sleep(2)%'"
wait

# @example io-timing
#? track_io_timing açıkken EXPLAIN (ANALYZE, BUFFERS) okuma süresini de gösterir. Önbelleği boşaltmak için sunucuyu yeniden başlatıyoruz.
pg_ctl -D /srv/sinema -l /srv/sinema.log -w restart > /dev/null
psql -At <<'SQL' | grep -E "Buffers|I/O Timings" | sed -E 's/read=[0-9]+\.[0-9]+/read=N/; s/write=[0-9]+\.[0-9]+/write=N/; s/=[0-9]+/=N/g' | head -2
SET track_io_timing = on;
SET max_parallel_workers_per_gather = 0;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT sum(fiyat) FROM bilet;
SQL

# @example fonksiyon
#? track_functions = none: fonksiyon istatistiği yok. pl: PL/pgSQL fonksiyonları sayılır.
psql -qc "CREATE FUNCTION seans_doluluk(s int) RETURNS bigint LANGUAGE plpgsql AS \$\$ BEGIN RETURN (SELECT count(*) FROM bilet WHERE seans = s); END \$\$"
psql -qc "SELECT seans_doluluk(1)" > /dev/null
psql -Atc "SELECT 'none ile satır: ' || count(*) FROM pg_stat_user_functions"
psql -q -c "SET track_functions = pl" -c "SELECT seans_doluluk(g) FROM generate_series(1, 5) g" > /dev/null
sleep 1
psql -Atc "SELECT 'pl ile: ' || funcname || ', çağrı: ' || calls FROM pg_stat_user_functions"

# @example tutarlilik
#? stats_fetch_consistency = cache (varsayılan): bir işlem içinde aynı sayaç ikinci kez okunduğunda önbellekteki değer gelir.
psql -qc "INSERT INTO bilet VALUES (200001, 1, 'A1', 200)"
psql -Atq <<'SQL'
BEGIN;
SELECT 'ilk okuma: ' || n_tup_ins FROM pg_stat_user_tables WHERE relname = 'bilet';
\! psql -qc "INSERT INTO bilet VALUES (200002, 1, 'A2', 200)"; sleep 1
SELECT 'cache, ikinci okuma: ' || n_tup_ins FROM pg_stat_user_tables WHERE relname = 'bilet';
SET stats_fetch_consistency = none;
SELECT 'none, üçüncü okuma: ' || n_tup_ins FROM pg_stat_user_tables WHERE relname = 'bilet';
COMMIT;
SQL

# @example query-id
#? compute_query_id auto: bir modül istemedikçe kapalı. on yapınca EXPLAIN VERBOSE sorgu kimliğini gösterir.
for v in on auto; do
  n=$(psql -At -c "SET compute_query_id = $v" -c "EXPLAIN (VERBOSE, COSTS OFF) SELECT * FROM bilet WHERE id = 5" | grep -c "Query Identifier")
  echo "compute_query_id = $v: Query Identifier satırı $n"
done
