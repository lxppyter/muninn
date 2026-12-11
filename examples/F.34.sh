# F.34 pg_stat_statements: which queries cost the most, in total.
# Kafe: a coffee chain's order app is slow and nobody knows which query is to blame.

# @example kur
#? Modül paylaşılan belleğe ihtiyaç duyar: shared_preload_libraries ve yeniden başlatma.
initdb -D /srv/kafe > /dev/null 2>&1
cat >> /srv/kafe/postgresql.conf <<'CONF'
shared_preload_libraries = 'pg_stat_statements'
autovacuum = off
CONF
pg_ctl -D /srv/kafe -l /srv/kafe.log -w start > /dev/null
#? Görünüm her veritabanında ayrıca CREATE EXTENSION ile açılır.
psql -qc "CREATE EXTENSION pg_stat_statements"
psql -qc "CREATE TABLE siparis (id int PRIMARY KEY, sube int, urun text, tutar numeric)" -c "INSERT INTO siparis SELECT g, g % 40, 'latte', 60 + g % 30 FROM generate_series(1, 200000) g"
psql -Atc "SHOW compute_query_id"

# @example yuk
#? Uygulamanın yaptığı: farklı sabitlerle aynı sorgular.
psql -qc "SELECT pg_stat_statements_reset()" > /dev/null
for i in $(seq 1 300); do echo "SELECT * FROM siparis WHERE id = $i;"; done | psql -q > /dev/null
for i in 1 2 3 4 5; do echo "SELECT sum(tutar) FROM siparis WHERE sube = $i;"; done | psql -q > /dev/null
psql -qc "SELECT * FROM siparis WHERE id IN (1, 2, 3)" -c "SELECT * FROM siparis WHERE id IN (7, 8, 9, 10, 11)" > /dev/null
#? Sabitler $1, $2 olarak normalleştirilir; aynı yapıdaki sorgular tek satırda toplanır.
psql -c "SELECT calls, rows, query FROM pg_stat_statements WHERE query ~* 'siparis' AND query !~* 'CREATE|INSERT' ORDER BY calls DESC"

# @example pahali
#? Hangi sorgu toplamda en çok zaman harcıyor? Süreler değişken: sıra önemli.
psql -c "SELECT calls, shared_blks_hit + shared_blks_read AS blok, left(query, 45) AS sorgu FROM pg_stat_statements WHERE query ~* 'siparis' AND query !~* 'CREATE|INSERT' ORDER BY total_exec_time DESC LIMIT 2"
psql -Atc "SELECT 'sum sorgusu çağrı başına blok: ' || (shared_blks_hit + shared_blks_read) / calls FROM pg_stat_statements WHERE query LIKE 'SELECT sum%'"

# @example dolu
#? max'tan fazla farklı sorgu görülürse en az çalıştırılanlar atılır.
pg_ctl -D /srv/kafe -w stop > /dev/null
echo "pg_stat_statements.max = 100" >> /srv/kafe/postgresql.conf
pg_ctl -D /srv/kafe -l /srv/kafe.log -w start > /dev/null
psql -qc "SELECT pg_stat_statements_reset()" > /dev/null
#? 300 farklı yapıda sorgu: her birinin sütun sayısı farklı.
for i in $(seq 1 300); do echo "SELECT $(seq -s, 1 $i);"; done | psql -q > /dev/null
psql -Atc "SELECT 'satır sayısı 100 veya altında: ' || (count(*) <= 100) FROM pg_stat_statements" -c "SELECT 'atma sayısı sıfırdan büyük: ' || (dealloc > 0) FROM pg_stat_statements_info"
