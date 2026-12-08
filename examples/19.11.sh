# 19.11 Client Connection Defaults: session timeouts that end the session.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için trust, yani parolasız giriş; TCP/IP bağlantıları için scram-sha-256. Çıktısı ve hataları gizlenir.
initdb -D /srv/sayfa/data --auth-local=trust --auth-host=scram-sha-256 > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/sayfa/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log start > /dev/null
#? kitaplar tablosunu oluşturur ve bir satır ekler.
psql -q -c "CREATE TABLE kitaplar (id int PRIMARY KEY, stok int NOT NULL)" -c "INSERT INTO kitaplar VALUES (1, 12)"
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo ok

# @example bosta-islem error
#? Oturumda idle_in_transaction_session_timeout'u 1 saniye yapar, bir işlem açıp satırı günceller. Ardından \! ile kabukta 2 saniye bekler; işlem içinde boşta kalan oturum sonlandırılır.
psql -q <<'SQL'
SET idle_in_transaction_session_timeout = '1s';
BEGIN;
UPDATE kitaplar SET stok = stok - 1 WHERE id = 1;
\! sleep 2
SELECT stok FROM kitaplar WHERE id = 1;
SQL

# @example sonuc
#? Satırın değerini okur; sonlandırılan işlemin güncellemesi geri alındığı için stok değişmemiştir.
psql -Atc "SELECT stok FROM kitaplar WHERE id = 1"
#? Sunucu logundaki FATAL satırını gösterir.
grep -oE "FATAL:.*" /srv/sayfa/sunucu.log

# @example islem-suresi error
#? Oturumda transaction_timeout'u 1 saniye yapar ve bir işlem açar. İki 0,6 saniyelik sorgu toplamda 1 saniyeyi aştığı için oturum sonlandırılır.
psql -q <<'SQL'
SET transaction_timeout = '1s';
BEGIN;
SELECT pg_sleep(0.6);
SELECT pg_sleep(0.6);
SQL
