# F.3 auto_explain: the plan of a slow query, written to the server log.
# Fotoğrafçı: a photo studio's booking report is sometimes slow, but never when the DBA runs it by hand.

# @example kur
#? Sunucu log'u bir dosyaya yazılıyor; satır başında önek yok.
initdb -D /srv/foto > /dev/null 2>&1
cat >> /srv/foto/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
CONF
pg_ctl -D /srv/foto -l /srv/foto.log -w start > /dev/null
psql -qc "CREATE TABLE cekim (id int PRIMARY KEY, musteri int, tarih date, ucret numeric)" -c "INSERT INTO cekim SELECT g, g % 5000, date '2026-01-01' + g % 365, 500 + g % 700 FROM generate_series(1, 300000) g" -c "ANALYZE cekim"

# @example oturum
#? Tek bir oturumda: LOAD (süper kullanıcı gerekir), sonra eşik. Plan istemciye değil log'a gider.
psql -q <<'SQL'
LOAD 'auto_explain';
SET auto_explain.log_min_duration = '10ms';
SELECT count(*) FROM cekim WHERE id = 42;
SELECT musteri, sum(ucret) FROM cekim GROUP BY musteri ORDER BY 2 DESC, 1 LIMIT 3;
SQL
#? Log'da yalnızca eşiği aşan sorgunun planı var; süreler maskeli.
sed -n '/plan:/,/^[A-Z]/p' /srv/foto.log | grep -v '^[A-Z]*:  \(statement\|checkpoint\)' | sed -E 's/[0-9]+\.[0-9]+ ms/N ms/; s/\(cost=[^)]*\)/(cost=…)/'

# @example analyze
#? log_analyze: tahminin yanında gerçek satır sayıları. log_timing kapalı: düğüm başına süre yok. Paralel plan kapalı, çıktı sabit kalsın diye.
: > /srv/foto.log
psql -q <<'SQL'
LOAD 'auto_explain';
SET auto_explain.log_min_duration = 0;
SET auto_explain.log_analyze = on;
SET auto_explain.log_timing = off;
SET auto_explain.log_buffers = on;
SET max_parallel_workers_per_gather = 0;
SELECT count(*) FROM cekim WHERE tarih = '2026-03-01' AND ucret > 1000;
SQL
sed -n '/plan:/,$p' /srv/foto.log | sed -E 's/[0-9]+\.[0-9]+ ms/N ms/; s/\(cost=[^)]*\)/(cost=…)/'

# @example ic-ice
#? Fonksiyonun içindeki sorgu varsayılan olarak loglanmaz; log_nested_statements açılınca loglanır.
psql -qc "CREATE FUNCTION musteri_cekim(m int) RETURNS bigint LANGUAGE plpgsql AS \$\$ BEGIN RETURN (SELECT count(*) FROM cekim WHERE musteri = m); END \$\$"
for ic in off on; do
  : > /srv/foto.log
  psql -q -c "LOAD 'auto_explain'" -c "SET auto_explain.log_min_duration = 0" -c "SET auto_explain.log_nested_statements = $ic" -c "SELECT musteri_cekim(7)" > /dev/null
  echo "log_nested_statements = $ic: $(grep -c 'plan:' /srv/foto.log) plan"
  grep -A1 'plan:' /srv/foto.log | grep 'Query Text' | sed 's/^[[:space:]]*/  /'
done
