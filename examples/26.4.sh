# 26.4 Hot Standby: what a standby can and cannot run, a long query cancelled
# because VACUUM on the primary removed rows its snapshot needed, a lock
# conflict from DROP TABLE on the primary, pg_stat_database_conflicts, and
# hot_standby_feedback keeping the rows (and the bloat) on the primary.

# @example kur
#? Birincil sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/okul/birincil > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/okul/birincil/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz.
echo "autovacuum = off" >> /srv/okul/birincil/postgresql.conf
#? Birincil sunucuyu başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/okul/birincil -l /srv/okul/birincil.log start > /dev/null
#? okul veritabanını oluşturur.
psql -q -c "CREATE DATABASE okul"
#? notlar tablosunu oluşturup 10.000 satır ekler; duyurular tablosunu oluşturup bir satır ekler.
psql -d okul -q -c "CREATE TABLE notlar (id int PRIMARY KEY, ogrenci text, ders text, puan int)" -c "INSERT INTO notlar SELECT g, 'öğrenci ' || g, 'Matematik', 50 + g % 50 FROM generate_series(1, 10000) g" -c "CREATE TABLE duyurular (id int, metin text)" -c "INSERT INTO duyurular VALUES (1, 'Veli toplantısı cuma')"
#? Birincilin fiziksel yedeğini alarak replikayı oluşturur. -R, replikanın birincile bağlanması için standby.signal dosyasını ve primary_conninfo ayarını yazar; -c fast hemen bir checkpoint ister.
pg_basebackup -D /srv/okul/replika -R -c fast
#? Replikanın postgresql.conf'una max_standby_streaming_delay = '3s' ekler: çakışan bir sorgu WAL uygulamasını en fazla 3 saniye bekletebilir, sonra iptal edilir.
echo "max_standby_streaming_delay = '3s'" >> /srv/okul/replika/postgresql.conf
#? Replikayı 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/okul/replika -o "-p 5433" -l /srv/okul/replika.log start -w > /dev/null
#? Replika WAL akışına (streaming) başlayana kadar bekler.
until [ "$(psql -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
#? Replikada not sayısını ve ortalamayı gösterir; replikada okuma sorguları çalışır.
psql -p 5433 -d okul -c "SELECT count(*), round(avg(puan), 1) AS ortalama FROM notlar"
#? hot_standby ve max_standby_streaming_delay'in değerlerini gösterir.
psql -p 5433 -c "SHOW hot_standby" -c "SHOW max_standby_streaming_delay"

# @example yasak error
#? Replikada CREATE TABLE AS dener; replikada yazma yapılamaz.
psql -p 5433 -d okul -c "CREATE TEMP TABLE rapor AS SELECT * FROM notlar"
#? Replikada SELECT ... FOR UPDATE dener; satır kilitlemek de yazma sayılır.
psql -p 5433 -d okul -c "SELECT * FROM notlar WHERE id = 1 FOR UPDATE"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example snapshot error
#? Replikada çalışacak bir rapor betiği yazar: REPEATABLE READ bir işlemde notları sayar, 15 saniye bekler ve yeniden sayar.
cat > /srv/okul/rapor.sql <<'SQL'
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT count(*) AS once FROM notlar;
SELECT pg_sleep(15);
SELECT count(*) AS sonra FROM notlar;
COMMIT;
SQL
#? Rapor betiğini replikada arka planda çalıştırır; çıktısı rapor1.txt'ye yazılır.
psql -p 5433 -d okul -f /srv/okul/rapor.sql > /srv/okul/rapor1.txt 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? Birincilde notların yarısını siler ve VACUUM çalıştırır; VACUUM, replikadaki raporun hâlâ görebileceği satırları temizler.
psql -d okul -c "DELETE FROM notlar WHERE id > 5000" -c "VACUUM notlar"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Raporun çıktısını gösterir; WAL uygulaması 3 saniyeden fazla bekleyemediği için rapor iptal edilir.
cat /srv/okul/rapor1.txt
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example kilit error
#? Replikada çalışacak bir betik yazar: bir işlemde duyuruları okur ve 15 saniye bekler; okuma, tablo üzerinde bir kilit tutar.
cat > /srv/okul/duyuru.sql <<'SQL'
\set ON_ERROR_STOP on
BEGIN;
SELECT metin FROM duyurular;
SELECT pg_sleep(15);
COMMIT;
SQL
#? Betiği replikada arka planda çalıştırır.
psql -p 5433 -d okul -f /srv/okul/duyuru.sql > /srv/okul/duyuru.txt 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? Birincilde duyurular tablosunu siler; replikada bunu uygulamak için okuma işleminin kilidiyle çakışır.
psql -d okul -c "DROP TABLE duyurular"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Betiğin çıktısını gösterir; kilidi tutan sorgu iptal edilir.
cat /srv/okul/duyuru.txt
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example sayac
#? Replikanın istatistiklerini hemen yazdırır.
psql -p 5433 -c "SELECT pg_stat_force_next_flush()" > /dev/null
#? pg_stat_database_conflicts'ten okul veritabanında snapshot ve kilit çakışması yüzünden kaç sorgunun iptal edildiğini gösterir.
psql -p 5433 -c "SELECT datname, confl_snapshot, confl_lock FROM pg_stat_database_conflicts WHERE datname = 'okul'"

# @example feedback
#? Replikada hot_standby_feedback'i açar: replika, sorgularının hâlâ görebileceği en eski satırı birincile bildirir ve ayarları yeniden yükletir.
psql -p 5433 -q -c "ALTER SYSTEM SET hot_standby_feedback = on" -c "SELECT pg_reload_conf()" > /dev/null
#? Rapor betiğini replikada arka planda yeniden çalıştırır.
psql -p 5433 -d okul -f /srv/okul/rapor.sql > /srv/okul/rapor2.txt 2>&1 &
#? Birincilde replikanın bildirdiği backend_xmin görünene kadar bekler.
until [ -n "$(psql -Atc "SELECT backend_xmin FROM pg_stat_replication")" ]; do sleep 0.2; done
#? backend_xmin'in dolu olduğunu gösterir.
psql -Atc "SELECT 'backend_xmin dolu: ' || (backend_xmin IS NOT NULL) FROM pg_stat_replication"
#? Birincilde notların bir kısmını siler.
psql -d okul -c "DELETE FROM notlar WHERE id > 2500"
#? VACUUM (VERBOSE) çalıştırır ve raporundan satırlarla ilgili satırı gösterir; replikanın raporu bu satırları hâlâ görebildiği için silinmezler.
psql -d okul -c "VACUUM (VERBOSE) notlar" 2>&1 | grep -m 1 -o "tuples: .*"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Raporun çıktısını gösterir; rapor bu kez iptal edilmeden biter.
cat /srv/okul/rapor2.txt
