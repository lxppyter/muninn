# 22.5 Destroying a Database: open sessions block DROP DATABASE, the current
# database cannot be dropped, WITH (FORCE), IF EXISTS, dropdb, and closing the
# door with ALLOW_CONNECTIONS false first.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/pastane/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/pastane/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/pastane/data -l /srv/pastane/sunucu.log start > /dev/null
#? Üç veritabanı oluşturur.
psql -q -c "CREATE DATABASE yilbasi_2025" -c "CREATE DATABASE bayram_2025" -c "CREATE DATABASE siparisler"
#? Şablon olmayan veritabanlarını tek satırda listeler.
psql -Atc "SELECT string_agg(datname, ', ' ORDER BY datname) FROM pg_database WHERE NOT datistemplate"

# @example bagli error
#? yilbasi_2025'e bağlanıp 9 saniye bekleyen bir oturumu arka planda açar.
psql -d yilbasi_2025 -c "SELECT pg_sleep(9)" > /dev/null &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? yilbasi_2025'i silmeyi dener; ona bağlı bir oturum var.
psql -c "DROP DATABASE yilbasi_2025"
#? Bir önceki psql'in çıkış kodunu status değişkenine saklar.
status=$?
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Kutuyu saklanan çıkış koduyla bitirir; böylece kutunun sonucu asıl denenen komutun sonucudur.
exit $status

# @example kendisi error
#? yilbasi_2025'e bağlıyken onu silmeyi dener; bağlı olunan veritabanı silinemez.
psql -d yilbasi_2025 -c "DROP DATABASE yilbasi_2025"

# @example force
#? yilbasi_2025'e bağlanıp 30 saniye bekleyen bir oturumu arka planda açar; hata mesajı oturum.err dosyasına yazılır.
psql -d yilbasi_2025 -c "SELECT pg_sleep(30)" > /dev/null 2> /srv/pastane/oturum.err &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? WITH (FORCE) ile veritabanını siler: önce ona bağlı oturumları sonlandırır.
psql -c "DROP DATABASE yilbasi_2025 WITH (FORCE)"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Sonlandırılan oturumun aldığı mesajı gösterir.
cat /srv/pastane/oturum.err

# @example if-exists
#? Artık olmayan veritabanını silmeyi dener; hata verir.
psql -c "DROP DATABASE yilbasi_2025"
#? IF EXISTS ile aynı komut hata vermez, yalnızca bir NOTICE yazar.
psql -c "DROP DATABASE IF EXISTS yilbasi_2025"

# @example dropdb
#? dropdb kabuk programıyla bayram_2025'i siler; --echo, sunucuya gönderdiği SQL komutunu da yazar.
dropdb --echo bayram_2025

# @example kapi
# Silmeden önce kapıyı kapat: yeni bağlantı gelmesin.
#? siparisler'e yeni bağlantıları kapatır.
psql -c "ALTER DATABASE siparisler ALLOW_CONNECTIONS false"
#? siparisler'e bağlanmayı dener; bağlantılar kapalı.
psql -d siparisler -c "SELECT 1"
#? Kalan oturumları sonlandırıp veritabanını siler.
psql -c "DROP DATABASE siparisler WITH (FORCE)"
#? Şablon olmayan veritabanlarını tek satırda listeler.
psql -Atc "SELECT string_agg(datname, ', ' ORDER BY datname) FROM pg_database WHERE NOT datistemplate"
