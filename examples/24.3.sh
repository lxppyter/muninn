# 24.3 Log File Maintenance: logging_collector writing into log/ with a
# strftime file name, pg_current_logfile() and pg_ls_logdir(), rotating with
# pg_rotate_logfile() and pg_ctl logrotate, size-based rotation, and jsonlog
# read back with pg_read_file. Times in file names are masked in SQL.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur. Çıktısı ve hataları gizlenir.
initdb -D /srv/kuyum/veri > /dev/null 2>&1
#? AYAR satırına kadar olan ayarları postgresql.conf'un sonuna ekler: logging_collector logları veri dizinindeki log klasörüne toplar; log_filename dosya adını saat, dakika ve saniyeyle verir.
cat >> /srv/kuyum/veri/postgresql.conf <<'AYAR'
logging_collector = on
log_directory = 'log'
log_filename = 'kuyum-%H%M%S.log'
AYAR
#? Sunucuyu başlatır; logging_collector başlayana kadarki mesajlar baslangic.log dosyasına yazılır.
pg_ctl -D /srv/kuyum/veri -l /srv/kuyum/baslangic.log start > /dev/null
#? log_destination ve log_line_prefix'in varsayılan değerlerini gösterir.
psql -c "SHOW log_destination" -c "SHOW log_line_prefix"
#? pg_current_logfile() ile sunucunun şu an yazdığı log dosyasını gösterir; dosya adındaki saat HHMMSS ile değiştirilir.
psql -c "SELECT regexp_replace(pg_current_logfile(), '[0-9]{6}', 'HHMMSS') AS dosya"
#? baslangic.log dosyasını gösterir; sed satır başındaki öneki atar.
sed -E 's/^[^]]*] //' /srv/kuyum/baslangic.log

# @example dondur
#? Kabuğu 1 saniye bekletir; log dosyasının adı saniyeyi içerdiği için yeni dosya farklı bir ad alır.
sleep 1
#? pg_rotate_logfile() ile sunucuya yeni bir log dosyasına geçmesini söyler.
psql -c "SELECT pg_rotate_logfile()"
#? Kabuğu 1 saniye bekletir; log dosyasının adı saniyeyi içerdiği için yeni dosya farklı bir ad alır.
sleep 1
#? pg_ctl logrotate ile aynı şeyi kabuktan yapar.
pg_ctl -D /srv/kuyum/veri logrotate
#? Kabuğu 1 saniye bekletir; log dosyasının adı saniyeyi içerdiği için yeni dosya farklı bir ad alır.
sleep 1
#? pg_ls_logdir() ile log klasöründeki dosyaları sayar.
psql -c "SELECT count(*) AS dosya_sayisi FROM pg_ls_logdir()"

# @example boyut
#? log_rotation_size'ı 100kB yapar, tüm komutları loglatır ve ayarları yeniden yükletir.
psql -q -c "ALTER SYSTEM SET log_rotation_size = '100kB'" -c "ALTER SYSTEM SET log_statement = 'all'" -c "SELECT pg_reload_conf()" > /dev/null
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? 1.500 SELECT komutunu psql'e gönderir; her biri loga yazılır.
for i in $(seq 1 1500); do echo "SELECT 'Altın Kuyumculuk satış raporu $i';"; done | psql -q > /dev/null
#? Log klasöründe 3'ten fazla dosya olana kadar saniyede bir kontrol ederek bekler.
until [ "$(psql -Atc "SELECT count(*) > 3 FROM pg_ls_logdir()")" = t ]; do sleep 1; done
#? Yeni dosyalar oluştuğunu ve hiçbir dosyanın 200 kB'yi geçmediğini gösterir.
psql -c "SELECT count(*) > 3 AS yeni_dosya, max(size) < 200 * 1024 AS hepsi_kucuk FROM pg_ls_logdir()"

# @example json
#? Logları düz metnin yanında JSON olarak da yazdırır, log_statement'ı varsayılanına döndürür ve ayarları yeniden yükletir.
psql -q -c "ALTER SYSTEM SET log_destination = 'stderr,jsonlog'" -c "ALTER SYSTEM RESET log_statement" -c "SELECT pg_reload_conf()" > /dev/null
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? Şu an yazılan JSON log dosyasını gösterir.
psql -c "SELECT regexp_replace(pg_current_logfile('jsonlog'), '[0-9]{6}', 'HHMMSS') AS dosya"
#? Sıfıra bölme hatası veren bir sorgu çalıştırır.
psql -c "SELECT 1 / 0"
#? Kabuğu 1 saniye bekletir; hatanın log dosyasına yazılmasına zaman tanır.
sleep 1
#? JSON log dosyasını pg_read_file ile okur, satır satır JSON'a çevirir ve ERROR satırlarının seviyesini, hata kodunu, mesajını ve komutunu gösterir.
psql -c "SELECT j->>'error_severity' AS seviye, j->>'state_code' AS kod, j->>'message' AS mesaj, j->>'statement' AS komut FROM regexp_split_to_table(pg_read_file(pg_current_logfile('jsonlog')), E'\n') AS satir, LATERAL (SELECT satir::json) AS t(j) WHERE satir <> '' AND j->>'error_severity' = 'ERROR'"
