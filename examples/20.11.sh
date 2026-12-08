# 20.11 Certificate Authentication: a small certificate authority, client
# certificates whose CN is the role name, and what the server checks.

# @example kur
#? Sertifika otoritesi ve istemci dosyaları için iki dizin oluşturur.
mkdir -p /srv/sayfa/ca /srv/sayfa/istemci
#? Kabuğun çalışma dizinini sertifika otoritesinin dizini yapar.
cd /srv/sayfa/ca
# The bookshop's own certificate authority.
#? Kitapçının kendi sertifika otoritesini (CA) oluşturur: 365 gün geçerli, kendinden imzalı bir kök sertifika (ca.crt) ve anahtarı (ca.key).
openssl req -new -x509 -days 365 -nodes -subj "/CN=Sayfa Kok CA" \
  -keyout ca.key -out ca.crt 2> /dev/null
# The server certificate, signed by that authority.
#? db.sayfa.test adına bir özel anahtar ve imzalanmak üzere bir sertifika isteği (.csr) üretir.
openssl req -new -nodes -subj "/CN=db.sayfa.test" \
  -keyout server.key -out server.csr 2> /dev/null
#? Sertifika isteğini kendi sertifika otoritemizin (ca.crt, ca.key) anahtarıyla imzalar ve 365 gün geçerli bir sertifika üretir.
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -days 365 -out server.crt 2> /dev/null
#? Yeni bir veritabanı kümesi oluşturur. Çıktısı ve hataları gizlenir.
initdb -D /srv/sayfa/data > /dev/null 2>&1
#? Sunucu sertifikasını, anahtarını ve CA sertifikasını veri dizinine kopyalar.
cp server.crt server.key ca.crt /srv/sayfa/data/
#? Sunucu anahtarını yalnızca sahibinin okuyup yazabileceği hâle getirir; sunucu başkalarının erişebildiği bir anahtar dosyasını kabul etmez.
chmod 600 /srv/sayfa/data/server.key
#? AYAR satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır, SSL'i açar ve sunucu sertifikasını, anahtarını ve istemci sertifikalarını doğrulamakta kullanılacak CA sertifikasını verir.
cat >> /srv/sayfa/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
ssl = on
ssl_cert_file = 'server.crt'
ssl_key_file = 'server.key'
ssl_ca_file = 'ca.crt'
AYAR
#? pg_hba.conf'u baştan yazar: yerel bağlantılar peer ile, 127.0.0.1'den gelen SSL'li bağlantılar cert ile, yani istemci sertifikasıyla doğrulanır. Satırlar yukarıdan aşağı okunur; bağlantıya uyan ilk satır kullanılır.
cat > /srv/sayfa/data/pg_hba.conf <<'HBA'
# TYPE   DATABASE  USER  ADDRESS       METHOD
local    all       all                 peer
hostssl  all       all   127.0.0.1/32  cert
HBA
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log start > /dev/null
#? depo ve rapor rollerini oluşturur.
psql -q -c "CREATE ROLE depo LOGIN" -c "CREATE ROLE rapor LOGIN"
#? pg_hba_file_rules, pg_hba.conf'taki kuralları sunucunun okuduğu hâliyle, satır numaralarıyla gösterir.
psql -c "SELECT line_number AS satir, type, auth_method FROM pg_hba_file_rules"

# @example istemci
#? Kabuğun çalışma dizinini sertifika otoritesinin dizini yapar.
cd /srv/sayfa/ca
#? depo (CN=depo) adına bir özel anahtar ve imzalanmak üzere bir sertifika isteği (.csr) üretir.
openssl req -new -nodes -subj "/CN=depo" \
  -keyout /srv/sayfa/istemci/depo.key -out depo.csr 2> /dev/null
#? Sertifika isteğini kendi sertifika otoritemizin (ca.crt, ca.key) anahtarıyla imzalar ve 365 gün geçerli bir sertifika üretir.
openssl x509 -req -in depo.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -days 365 -out /srv/sayfa/istemci/depo.crt 2> /dev/null
#? Özel anahtar dosyasını yalnızca sahibinin okuyup yazabileceği hâle getirir.
chmod 600 /srv/sayfa/istemci/depo.key
#? İstemci sertifikasının kime (subject) ve kim tarafından (issuer) verildiğini gösterir.
openssl x509 -in /srv/sayfa/istemci/depo.crt -noout -subject -issuer

# @example baglan
#? depo rolüyle, depo sertifikasıyla SSL ile bağlanır. verify-full sunucunun sertifikasını ve adını ca.crt ile doğrular; sslcert ve sslkey istemcinin sertifikasını ve anahtarını verir. cert yönteminde sertifikadaki CN rol adıyla aynı olmalıdır.
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=/srv/sayfa/istemci/depo.crt sslkey=/srv/sayfa/istemci/depo.key" \
  -c "SELECT current_user, system_user, s.client_dn
      FROM pg_stat_ssl s WHERE s.pid = pg_backend_pid()"

# @example sertifikasiz error
#? depo rolüyle istemci sertifikası vermeden bağlanmayı dener; cert yöntemi sertifika ister.
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt" -c "SELECT 1"

# @example rapor error
#? rapor rolüyle, depo sertifikasıyla SSL ile bağlanır. verify-full sunucunun sertifikasını ve adını ca.crt ile doğrular; sslcert ve sslkey istemcinin sertifikasını ve anahtarını verir. Sertifikadaki CN (depo) rol adıyla (rapor) uyuşmaz.
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=rapor
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=/srv/sayfa/istemci/depo.crt sslkey=/srv/sayfa/istemci/depo.key" -c "SELECT 1"

# @example log
#? Sunucu logundaki FATAL, DETAIL ve LOG satırlarını alır, açılış mesajlarını dışarıda bırakır ve son satırları gösterir; reddin gerçek sebebi DETAIL satırındadır.
grep -oE "(FATAL|DETAIL|LOG):.*" /srv/sayfa/sunucu.log | grep -vE "database system|listening|starting|ready" | tail -n 5

# @example yabanci error
#? Kabuğun çalışma dizinini istemci dizini yapar.
cd /srv/sayfa/istemci
# A certificate with the right name, signed by nobody the server trusts.
#? CN=depo olan ama sunucunun güvendiği CA tarafından imzalanmamış, kendinden imzalı bir sertifika üretir.
openssl req -new -x509 -days 365 -nodes -subj "/CN=depo" \
  -keyout sahte.key -out sahte.crt 2> /dev/null
#? Özel anahtar dosyasını yalnızca sahibinin okuyup yazabileceği hâle getirir.
chmod 600 sahte.key
#? depo rolüyle, sahte sertifikayla SSL ile bağlanır. verify-full sunucunun sertifikasını ve adını ca.crt ile doğrular; sslcert ve sslkey istemcinin sertifikasını ve anahtarını verir. Sertifikayı imzalayan CA sunucuya tanıtılmadığı için doğrulanamaz.
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=sahte.crt sslkey=sahte.key" -c "SELECT 1"

# @example yabanci-log
#? Sunucu logundaki son SSL veya sertifika satırını gösterir.
grep -oE "(FATAL|LOG):.*" /srv/sayfa/sunucu.log | grep -iE "ssl|certificate" | tail -n 1

# @example harita
#? Kabuğun çalışma dizinini sertifika otoritesinin dizini yapar.
cd /srv/sayfa/ca
#? depo-02 (CN=depo-02) adına bir özel anahtar ve imzalanmak üzere bir sertifika isteği (.csr) üretir.
openssl req -new -nodes -subj "/CN=depo-02" \
  -keyout /srv/sayfa/istemci/depo-02.key -out depo-02.csr 2> /dev/null
#? Sertifika isteğini kendi sertifika otoritemizin (ca.crt, ca.key) anahtarıyla imzalar ve 365 gün geçerli bir sertifika üretir.
openssl x509 -req -in depo-02.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -days 365 -out /srv/sayfa/istemci/depo-02.crt 2> /dev/null
#? Özel anahtar dosyasını yalnızca sahibinin okuyup yazabileceği hâle getirir.
chmod 600 /srv/sayfa/istemci/depo-02.key
#? pg_ident.conf'a sayfa eşlemesini ekler: CN'nin sonundaki -numara kısmı atılır, kalan ad rol adı olur (depo-02 → depo).
echo 'sayfa  /^(.*)-[0-9]+$  \1' >> /srv/sayfa/data/pg_ident.conf
#? sed ile pg_hba.conf'taki cert satırına map=sayfa ekler.
sed -i 's|127.0.0.1/32  cert$|127.0.0.1/32  cert map=sayfa|' /srv/sayfa/data/pg_hba.conf
#? pg_reload_conf() sunucuya ayar dosyalarını (pg_hba.conf ve pg_ident.conf dahil) yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? depo rolüyle, depo-02 sertifikasıyla SSL ile bağlanır. verify-full sunucunun sertifikasını ve adını ca.crt ile doğrular; sslcert ve sslkey istemcinin sertifikasını ve anahtarını verir. sayfa eşlemesi depo-02'yi depo rolüne eşler.
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=/srv/sayfa/istemci/depo-02.crt sslkey=/srv/sayfa/istemci/depo-02.key" \
  -Atc "SELECT current_user || ' <- ' || system_user"

# @example anahtar error
#? depo'nun özel anahtar dosyasını herkesin okuyabileceği hâle getirir.
chmod 644 /srv/sayfa/istemci/depo.key
#? depo rolüyle, depo sertifikasıyla SSL ile bağlanır. verify-full sunucunun sertifikasını ve adını ca.crt ile doğrular; sslcert ve sslkey istemcinin sertifikasını ve anahtarını verir. libpq, başkalarının erişebildiği bir anahtar dosyasını kullanmaz.
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=/srv/sayfa/istemci/depo.crt sslkey=/srv/sayfa/istemci/depo.key" -c "SELECT 1"
