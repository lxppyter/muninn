# 30.2 When to JIT: the default cost thresholds, four queries of growing
# estimated cost compared with them, lowered thresholds so the same
# queries get no JIT, JIT, JIT with inlining and JIT with inlining and
# optimization, a prepared statement whose cached generic plan keeps the
# JIT decision made at planning time, and jit = off at execution time.
# VACUUM ANALYZE makes reltuples exact, so the costs are stable.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/defter/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna max_parallel_workers_per_gather = 0 ekler; paralel sorgu kapanır, planlar sade kalır.
echo "max_parallel_workers_per_gather = 0" >> /srv/defter/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
#? defter veritabanını oluşturur.
psql -q -c "CREATE DATABASE defter"
#? 1 milyon satırlık kayitlar tablosunu oluşturur ve VACUUM ANALYZE çalıştırır.
psql -d defter -q -c "CREATE TABLE kayitlar (id int PRIMARY KEY, hesap int, tutar numeric)" -c "INSERT INTO kayitlar SELECT g, g % 200, (g % 10000) / 100.0 FROM generate_series(1, 1000000) g" -c "VACUUM ANALYZE kayitlar"
#? jit'in ve üç maliyet eşiğinin varsayılan değerlerini gösterir.
psql -d defter -c "SELECT name, setting FROM pg_settings WHERE name IN ('jit', 'jit_above_cost', 'jit_inline_above_cost', 'jit_optimize_above_cost') ORDER BY 1"

# @example varsayilan
#? Maliyetleri farklı dört sorguyu sorgular.sql dosyasına, her satıra bir sorgu olacak şekilde yazar.
cat > /srv/defter/sorgular.sql <<'SQL'
SELECT * FROM kayitlar WHERE id = 42
SELECT sum(tutar) FROM kayitlar
SELECT hesap, sum(tutar * 1.18), avg(tutar) FROM kayitlar GROUP BY hesap
SELECT count(*) FROM kayitlar a JOIN kayitlar b ON a.id = b.id + 1 WHERE a.tutar > b.tutar
SQL
#? sorgular.sql'deki her sorgu için döngü: jit açıkken sorgunun planını alır, en üstteki toplam maliyeti ve planda JIT bölümü olup olmadığını yazar. Varsayılan eşiklerle hiçbiri JIT'e girmez.
while read -r q; do
  plan=$(psql -d defter -Atc "SET jit = on" -c "EXPLAIN $q")
  maliyet=$(echo "$plan" | grep -m1 'cost=' | sed 's/.*cost=[0-9.]*\.\.\([0-9.]*\).*/\1/')
  jit=$(echo "$plan" | grep -c 'JIT:')
  echo "maliyet $maliyet, JIT bölümü: $jit"
done < /srv/defter/sorgular.sql

# @example esikler
#? sorgular.sql'deki her sorgu için döngü: üç eşiği 10.000, 20.000 ve 50.000'e indirir ve her sorgunun maliyetini ve JIT seçeneklerini (Options) yazar; maliyet arttıkça daha çok JIT işi açılır.
while read -r q; do
  plan=$(psql -d defter -Atc "SET jit = on" -c "SET jit_above_cost = 10000" -c "SET jit_inline_above_cost = 20000" -c "SET jit_optimize_above_cost = 50000" -c "EXPLAIN $q")
  maliyet=$(echo "$plan" | grep -m1 'cost=' | sed 's/.*cost=[0-9.]*\.\.\([0-9.]*\).*/\1/')
  secenek=$(echo "$plan" | grep 'Options:' | sed 's/ *Options: //')
  echo "maliyet $maliyet: ${secenek:-JIT yok}"
done < /srv/defter/sorgular.sql

# @example hazir
# JIT kararı plan oluşturulurken verilir; hazır (prepared) sorgunun genel planı bu kararı saklar.
#? Genel planı zorlayıp jit_above_cost 10.000 iken bir sorgu hazırlar ve çalıştırır. Sonra eşiği yükseltip, en son jit'i kapatıp aynı hazır sorgunun planını gösterir.
psql -d defter -c "SET jit = on" -c "SET plan_cache_mode = force_generic_plan" -c "SET jit_above_cost = 10000" -c "PREPARE rapor AS SELECT sum(tutar) FROM kayitlar" -c "EXECUTE rapor" -c "SET jit_above_cost = 1000000" -c "EXPLAIN EXECUTE rapor" -c "SET jit = off" -c "EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF) EXECUTE rapor"
