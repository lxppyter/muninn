# 18.6 Upgrading a PostgreSQL Cluster: a real PostgreSQL 18 cluster upgraded
# to 19 with pg_upgrade, in the shell container (it has both versions).

# @example kur18
#? PostgreSQL 18'in initdb'siyle, 18 sürümünde bir küme oluşturur: yerel bağlantılar peer, TCP/IP bağlantıları scram-sha-256.
/usr/lib/postgresql/18/bin/initdb -D /srv/otel/18 --auth-local=peer --auth-host=scram-sha-256 > /dev/null
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/otel/18/postgresql.conf
#? 18 kümesini PostgreSQL 18'in pg_ctl'iyle başlatır.
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/otel/18 -l /srv/otel/18.log start > /dev/null
#? 18 sunucusunda tabloyu oluşturur, 100.000 satır ekler, genişletilmiş bir istatistik (dependencies) tanımlar ve ANALYZE ile istatistikleri toplar.
psql -q <<'SQL'
CREATE TABLE rezervasyonlar (id int PRIMARY KEY, oda_no int, sehir text);
INSERT INTO rezervasyonlar SELECT g, 100 + g % 400, (ARRAY['İzmir','Antalya','Bodrum'])[1 + g % 400 % 3] FROM generate_series(1, 100000) AS g;
CREATE STATISTICS rez_oda_sehir (dependencies) ON oda_no, sehir FROM rezervasyonlar;
ANALYZE rezervasyonlar;
SQL

# @example surum18
#? Bağlanılan sunucunun sürüm metnini yazar.
psql -Atc "SELECT version()"
#? Sunucu sürümünü tamsayı olarak yazar; karşılaştırması kolaydır.
psql -Atc "SHOW server_version_num"
#? rezervasyonlar tablosunun genişletilmiş istatistiğinin dolu olup olmadığını gösterir.
psql -c "SELECT statistics_name, dependencies IS NOT NULL AS dolu FROM pg_stats_ext WHERE tablename = 'rezervasyonlar'"

# @example kur19-checksumsuz
#? 18 sunucusunu durdurur; pg_upgrade çalışırken iki sunucu da kapalı olmalıdır.
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/otel/18 stop > /dev/null
#? 19 kümesini checksum'lar kapalı olarak oluşturur. Eski 18 kümesinde checksum'lar açık olduğu için bu küme onunla uyumsuzdur.
initdb -D /srv/otel/19 --no-data-checksums --auth-local=peer --auth-host=scram-sha-256 > /dev/null
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo ok

# @example check-hata error
#? Kabuğun çalışma dizinini /srv/otel yapar; sonraki pg_upgrade bu dizinde çalışır.
cd /srv/otel
#? -b ve -B eski ve yeni sürümün program dizinleri, -d ve -D eski ve yeni veri dizinleridir. --check yalnızca uyumluluğu kontrol eder, hiçbir şeyi değiştirmez.
pg_upgrade -b /usr/lib/postgresql/18/bin -B /usr/lib/postgresql/19/bin \
  -d /srv/otel/18 -D /srv/otel/19 --check

# @example kur19
#? Checksum'sız kurulan boş 19 kümesini siler.
rm -rf /srv/otel/19
#? 19 kümesini varsayılanlarla, yani checksum'lar açık olarak yeniden oluşturur.
initdb -D /srv/otel/19 --auth-local=peer --auth-host=scram-sha-256 > /dev/null
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo ok

# @example check
#? Kabuğun çalışma dizinini /srv/otel yapar.
cd /srv/otel
#? Aynı uyumluluk kontrolünü yeni kümeyle tekrarlar; hiçbir şeyi değiştirmez.
pg_upgrade -b /usr/lib/postgresql/18/bin -B /usr/lib/postgresql/19/bin \
  -d /srv/otel/18 -D /srv/otel/19 --check

# @example upgrade
#? Kabuğun çalışma dizinini /srv/otel yapar.
cd /srv/otel
#? Yükseltmeyi yapar: 18 kümesinin verisini 19 kümesine aktarır. Mod verilmediği için varsayılan copy modu dosyaları kopyalar; eski küme olduğu gibi kalır.
pg_upgrade -b /usr/lib/postgresql/18/bin -B /usr/lib/postgresql/19/bin \
  -d /srv/otel/18 -D /srv/otel/19

# @example sonra
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/otel/19/postgresql.conf
#? Yükseltilmiş 19 kümesini başlatır.
pg_ctl -D /srv/otel/19 -l /srv/otel/19.log start > /dev/null
#? Bağlanılan sunucunun sürüm metnini yazar; artık 19.
psql -Atc "SELECT version()"
#? Tablonun satır sayısını yazar; verinin yükseltmeden sonra yerinde olduğunu gösterir.
psql -Atc "SELECT count(*) FROM rezervasyonlar"

# @example istatistik
#? Kolon istatistiklerini (pg_stats) okur; yükseltmeden sonra yeni kümede olup olmadıklarını gösterir.
psql -c "SELECT attname, n_distinct FROM pg_stats WHERE tablename = 'rezervasyonlar' ORDER BY attname"
#? Genişletilmiş istatistiğin (pg_stats_ext) yeni kümede dolu olup olmadığını gösterir.
psql -c "SELECT statistics_name, dependencies IS NOT NULL AS dolu FROM pg_stats_ext WHERE tablename = 'rezervasyonlar'"

# @example eksik-istatistik
#? Tüm veritabanlarında yalnızca istatistiği eksik olan tablolar için ANALYZE çalıştırır; --analyze-in-stages, kullanılabilir istatistikleri daha çabuk üretmek için ANALYZE'ı farklı ayarlarla üç aşamada çalıştırır.
vacuumdb --all --analyze-in-stages --missing-stats-only
