# 18.9 Secure TCP/IP Connections with SSL: a self-signed certificate, a server
# that refuses unencrypted connections, and what each sslmode checks.

# @example kur
#? /srv/vet/data dizininde yeni bir veritabanı kümesi oluşturur; çıktısını gizler.
initdb -D /srv/vet/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/vet/data/postgresql.conf
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo ok

# @example sertifika
#? Kabuğun çalışma dizinini veri dizini yapar; sertifika dosyaları buraya yazılır.
cd /srv/vet/data
#? 365 gün geçerli, kendinden imzalı bir sertifika (server.crt) ve özel anahtar (server.key) üretir; sertifikadaki ad CN=db.patili.test. -nodes anahtarı parolasız bırakır.
openssl req -new -x509 -days 365 -nodes -subj "/CN=db.patili.test" \
  -keyout server.key -out server.crt 2> /dev/null
#? Özel anahtar dosyasını yalnızca sahibinin okuyup yazabileceği hâle getirir; sunucu başkalarının erişebildiği bir anahtar dosyasını kabul etmez.
chmod 600 server.key
#? Sertifikanın kime (subject) ve kim tarafından (issuer) verildiğini gösterir; kendinden imzalı olduğu için ikisi aynıdır.
openssl x509 -in server.crt -noout -subject -issuer

# @example ayar
#? SSL'i açar ve sertifika ile anahtar dosyalarının adlarını postgresql.conf'a ekler.
cat >> /srv/vet/data/postgresql.conf <<'AYAR'
ssl = on
ssl_cert_file = 'server.crt'
ssl_key_file = 'server.key'
AYAR
#? pg_hba.conf'u baştan yazar: yerel bağlantılar peer, 127.0.0.1'den gelen SSL'li TCP bağlantıları trust, SSL'siz olanlar reject.
cat > /srv/vet/data/pg_hba.conf <<'HBA'
local      all  all                peer
hostssl    all  all  127.0.0.1/32  trust
hostnossl  all  all  127.0.0.1/32  reject
HBA
#? Sunucuyu başlatır; log çıktısı sunucu.log dosyasına yazılır.
pg_ctl -D /srv/vet/data -l /srv/vet/sunucu.log start

# @example baglan
#? 127.0.0.1'e TCP ile bağlanır ve pg_stat_ssl'den kendi oturumunun SSL kullanıp kullanmadığını, protokol sürümünü ve şifreleme yöntemini okur.
psql "host=127.0.0.1 dbname=postgres" -c "SELECT ssl, version, cipher FROM pg_stat_ssl WHERE pid = pg_backend_pid()"

# @example sifresiz error
#? sslmode=disable ile SSL'siz bağlanmayı dener; pg_hba.conf'taki hostnossl reject kuralına takılır.
psql "host=127.0.0.1 dbname=postgres sslmode=disable" -c "SELECT 1"

# @example kok-yok error
#? sslmode=verify-full sunucu sertifikasını doğrulamak ister, ama istemcide doğrulama için kök sertifika yok.
psql "host=127.0.0.1 dbname=postgres sslmode=verify-full" -c "SELECT 1"

# @example ad-uyusmuyor error
#? Kök sertifika verildiği için sertifika doğrulanabilir, ama bağlanılan ad (127.0.0.1) sertifikadaki ad (db.patili.test) ile uyuşmaz.
psql "host=127.0.0.1 dbname=postgres sslmode=verify-full sslrootcert=/srv/vet/data/server.crt" -c "SELECT 1"

# @example dogrulandi
#? host sertifikadaki adı, hostaddr gerçek adresi verir. verify-full hem imzayı hem adı doğrular ve bağlantı kurulur.
psql "host=db.patili.test hostaddr=127.0.0.1 dbname=postgres sslmode=verify-full sslrootcert=/srv/vet/data/server.crt" \
  -c "SELECT ssl, version FROM pg_stat_ssl WHERE pid = pg_backend_pid()"

# @example kimler
#? application_name=uygulama ile 3 saniye süren bir oturumu arka planda açar.
psql "host=127.0.0.1 dbname=postgres application_name=uygulama" -c "SELECT pg_sleep(3)" > /dev/null &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? pg_stat_activity ile pg_stat_ssl'i birleştirerek istemci oturumlarının adını, adresini ve SSL kullanıp kullanmadığını listeler.
psql -c "SELECT a.application_name, a.client_addr, s.ssl, s.version
FROM pg_stat_activity a JOIN pg_stat_ssl s USING (pid)
WHERE a.backend_type = 'client backend' ORDER BY a.application_name"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
