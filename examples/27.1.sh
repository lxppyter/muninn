# 27.1 Standard Unix Tools: ps shows every PostgreSQL process with a title
# (cluster_name prefix, auxiliary processes, client backends with user,
# database, host and state), an idle-in-transaction session, a running
# statement, and a backend waiting on a lock ("waiting").

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/sayfa/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/sayfa/veri/postgresql.conf
#? postgresql.conf'un sonuna cluster_name = 'kitapci' ekler; bu ad sunucu süreçlerinin adlarında görünür.
echo "cluster_name = 'kitapci'" >> /srv/sayfa/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/sayfa/veri -l /srv/sayfa/veri.log start > /dev/null
#? sayfa veritabanını oluşturur.
psql -q -c "CREATE DATABASE sayfa"
#? stok tablosunu oluşturur ve bir satır ekler.
psql -d sayfa -q -c "CREATE TABLE stok (isbn text PRIMARY KEY, adet int)" -c "INSERT INTO stok VALUES ('978-975-0', 3)"
#? İşletim sisteminin ps komutuyla postmaster'ın çocuk süreçlerini listeler; postmaster'ın PID'i postmaster.pid dosyasının ilk satırındadır.
ps -o args= --ppid "$(head -1 /srv/sayfa/veri/postmaster.pid)" | sort
#? postmaster sürecinin kendisini gösterir.
ps -o args= -p "$(head -1 /srv/sayfa/veri/postmaster.pid)"

# @example oturumlar
#? Bir oturumu arka planda açar: bir işlem içinde stok satırını günceller ve birkaç saniye sonra COMMIT gönderir. Parantez içindeki komutların çıktısı sırayla psql'e girdi olur, sleep işlemi açık tutar.
(echo "BEGIN; UPDATE stok SET adet = adet - 1;"; sleep 4; echo "COMMIT;") | psql -d sayfa > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? Aynı satırı güncelleyen ikinci bir oturumu arka planda açar; ilk işlemin kilidini bekler.
psql -d sayfa -c "UPDATE stok SET adet = 10" > /dev/null 2>&1 &
#? 3 saniye uyuyan üçüncü bir oturumu arka planda açar.
psql -d sayfa -c "SELECT pg_sleep(3)" > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? Postmaster'ın sayfa veritabanına yerel soketten bağlı çocuk süreçlerini listeler; süreç adı oturumun ne yaptığını gösterir.
ps -o args= --ppid "$(head -1 /srv/sayfa/veri/postmaster.pid)" | grep 'sayfa \[local\]' | sort
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
