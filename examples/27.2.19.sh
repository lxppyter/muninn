# 27.2.19 pg_stat_database: one row per database plus shared objects;
# commits and rollbacks, the buffer cache hit ratio, temporary files from a
# sort larger than work_mem, a deadlock, and how sessions ended (killed,
# fatal). Counters are reset with pg_stat_reset() before each part; PIDs in
# the deadlock message are masked.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/defter/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/defter/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz ve sayaçları bozmaz.
echo "autovacuum = off" >> /srv/defter/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
#? defter veritabanını oluşturur.
psql -q -c "CREATE DATABASE defter"
#? hesaplar tablosunu oluşturur ve 100.000 satır ekler.
psql -d defter -q -c "CREATE TABLE hesaplar (id int PRIMARY KEY, bakiye numeric)" -c "INSERT INTO hesaplar SELECT g, 1000 FROM generate_series(1, 100000) g"
#? pg_stat_database'ten veritabanlarını ve her birine bağlı oturum sayısını gösterir; datid 0 olan satır paylaşılan nesnelerindir.
psql -c "SELECT datid, datname, numbackends FROM pg_stat_database ORDER BY datid"

# @example islemler
#? pg_stat_reset() ile bu veritabanının istatistik sayaçlarını sıfırlar.
psql -d defter -q -c "SELECT pg_stat_reset()" > /dev/null
#? Beş ayrı psql ile beş UPDATE çalıştırır; her biri bir commit'tir.
for i in 1 2 3 4 5; do psql -d defter -q -c "UPDATE hesaplar SET bakiye = bakiye + 1 WHERE id = $i"; done
#? Bir işlem içinde tüm satırları günceller ve ROLLBACK ile geri alır.
psql -d defter -c "BEGIN" -c "UPDATE hesaplar SET bakiye = 0" -c "ROLLBACK" > /dev/null
#? Sıfıra bölme hatası veren bir sorgu çalıştırır; hatalı işlem de geri alınmış sayılır.
psql -d defter -c "SELECT 1 / 0" 2>&1
#? Commit ve rollback sayılarını ve güncellenen satır sayısını gösterir.
psql -d defter -c "SELECT xact_commit >= 5 AS bes_commit_var, xact_rollback, tup_updated FROM pg_stat_database WHERE datname = 'defter'"

# @example isabet
#? Sunucuyu fast modda durdurup yeniden başlatır; paylaşılan bellek (shared_buffers) boşalır.
pg_ctl -D /srv/defter/veri restart -m fast -l /srv/defter/veri.log > /dev/null
#? Tabloyu iki kez sayar; ilk okuma diskten, ikincisi bellekten olur.
psql -d defter -c "SELECT count(*) FROM hesaplar" -c "SELECT count(*) FROM hesaplar" > /dev/null
#? Diskten okunan (blks_read) ve bellekte bulunan (blks_hit) blokları karşılaştırır ve isabet oranının %90'ı geçip geçmediğini gösterir.
psql -d defter -c "SELECT blks_read > 0 AS diskten, blks_hit > blks_read AS bellekten_fazla, round(100.0 * blks_hit / (blks_hit + blks_read)) > 90 AS oran_90_ustu FROM pg_stat_database WHERE datname = 'defter'"

# @example gecici
#? pg_stat_reset() ile bu veritabanının istatistik sayaçlarını sıfırlar.
psql -d defter -q -c "SELECT pg_stat_reset()" > /dev/null
#? work_mem'i 64kB'ye indirip büyük bir sıralama yapar; sıralama belleğe sığmadığı için geçici dosya kullanılır.
psql -d defter -c "SET work_mem = '64kB'" -c "SELECT id FROM hesaplar ORDER BY bakiye DESC, id OFFSET 99999"
#? Geçici dosya sayısını ve diske yazılıp yazılmadığını gösterir.
psql -d defter -c "SELECT temp_files, temp_bytes > 0 AS diske_yazdi FROM pg_stat_database WHERE datname = 'defter'"

# @example kilitlenme error
#? pg_stat_reset() ile bu veritabanının istatistik sayaçlarını sıfırlar.
psql -d defter -q -c "SELECT pg_stat_reset()" > /dev/null
# İki oturum aynı iki hesabı ters sırayla günceller: kilitlenme (deadlock).
#? Birinci oturum: önce 1. hesabı, 2 saniye sonra 2. hesabı günceller. deadlock_timeout'u 10 saniye yapar, böylece kilitlenmeyi diğer oturum tespit eder.
(echo "SET deadlock_timeout = '10s';"; echo "BEGIN;"; echo "UPDATE hesaplar SET bakiye = bakiye - 100 WHERE id = 1;"; sleep 2; echo "UPDATE hesaplar SET bakiye = bakiye + 100 WHERE id = 2;"; echo "COMMIT;") | psql -d defter -q > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? İkinci oturum: önce 2. hesabı, sonra 1. hesabı günceller; kilitlenme tespit edilir ve bu oturum hata alır. grep ve sed hata satırlarını sadeleştirir.
psql -d defter -c "BEGIN" -c "UPDATE hesaplar SET bakiye = bakiye - 50 WHERE id = 2" -c "SELECT pg_sleep(2)" -c "UPDATE hesaplar SET bakiye = bakiye + 50 WHERE id = 1" -c "COMMIT" 2>&1 | grep -E '^(ERROR|DETAIL|HINT)' | sed -E 's/[Pp]rocess [0-9]+/process …/g; s/transaction [0-9]+/transaction …/g; s/relation [0-9]+/relation …/g; s/database [0-9]+/database …/g'
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Veritabanındaki kilitlenme sayısını gösterir.
psql -d defter -c "SELECT deadlocks FROM pg_stat_database WHERE datname = 'defter'"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example oturumlar
#? pg_stat_reset() ile bu veritabanının istatistik sayaçlarını sıfırlar.
psql -d defter -q -c "SELECT pg_stat_reset()" > /dev/null
#? unutulan adlı, 30 saniye uyuyan bir oturumu arka planda açar.
PGAPPNAME=unutulan psql -d defter -c "SELECT pg_sleep(30)" > /dev/null 2>&1 &
#? Bu oturum pg_stat_activity'de görünene kadar bekler.
until [ "$(psql -Atc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'unutulan'")" = 1 ]; do sleep 0.2; done
#? Oturumu pg_terminate_backend ile sonlandırır.
psql -Atc "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE application_name = 'unutulan'"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? idle_session_timeout'u 1 saniye yapan bir oturum açar ve 2 saniye boşta bekler; oturum zaman aşımıyla sonlandırılır.
(echo "SET idle_session_timeout = '1s';"; sleep 2; echo "SELECT 1;") | psql -d defter -q > /dev/null 2>&1
#? Sonlandırılan (killed), ölümcül hatayla biten (fatal) ve bağlantısı kopan (abandoned) oturum sayılarını gösterir.
psql -d defter -c "SELECT sessions_killed, sessions_fatal, sessions_abandoned FROM pg_stat_database WHERE datname = 'defter'"
