# 20.5 Password Authentication: SCRAM and MD5 secrets, the same client error
# for different causes, expired passwords and the password file.
# The passwords here are throwaway test values.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; yerel (Unix soketi) bağlantılar için peer yöntemini kullanır. Çıktısı ve hataları gizlenir.
initdb -D /srv/cuzdan/data --auth-local=peer > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/cuzdan/data/postgresql.conf
#? pg_hba.conf'u baştan yazar: postgres yerel soketten peer ile girer; 127.0.0.1'den gelen her bağlantı scram-sha-256 ile parola sorar. Satırlar yukarıdan aşağı okunur; bağlantıya uyan ilk satır kullanılır.
cat > /srv/cuzdan/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER      ADDRESS        METHOD
local   all       postgres                 peer
host    all       all       127.0.0.1/32   scram-sha-256
HBA
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start > /dev/null
#? odeme rolünü parolasıyla oluşturur. Parola, password_encryption'ın varsayılanı olan scram-sha-256 ile saklanır.
psql -q -c "CREATE ROLE odeme LOGIN PASSWORD 'deneme-odeme'"
#? pg_authid'den saklanan parolanın ilk 19 karakterini gösterir; başı hangi yöntemle saklandığını söyler.
psql -c "SELECT rolname, left(rolpassword, 19) AS saklanan FROM pg_authid WHERE rolname = 'odeme'"

# @example dogru
#? PGPASSWORD ortam değişkeniyle parolayı verir ve doğru parolayla bağlanır.
PGPASSWORD=deneme-odeme psql -h 127.0.0.1 -U odeme -d postgres -Atc "SELECT 'odeme bağlandı'"

# @example yanlis error
#? Yanlış parolayla bağlanmayı dener.
PGPASSWORD=yanlis-sifre psql -h 127.0.0.1 -U odeme -d postgres -c "SELECT 1"

# @example sifresiz error
#? -w ile psql parola sormaz; parola verilmediği için bağlantı kurulamaz.
psql -w -h 127.0.0.1 -U odeme -d postgres -c "SELECT 1"

# @example md5
#? Bu oturumda password_encryption'ı md5 yapar ve kasa rolünü oluşturur; parolası MD5 ile saklanır.
psql -q -c "SET password_encryption = 'md5'" -c "CREATE ROLE kasa LOGIN PASSWORD 'deneme-kasa'"
#? Parolası olan rollerin saklanan parolalarının başını gösterir; biri SCRAM, biri MD5.
psql -c "SELECT rolname, left(rolpassword, 19) AS saklanan FROM pg_authid WHERE rolpassword IS NOT NULL ORDER BY rolname"

# @example md5-baglan error
#? kasa ile doğru parolayla bağlanmayı dener; pg_hba.conf scram-sha-256 istediği ve parola MD5 ile saklandığı için doğrulama başarısız olur.
PGPASSWORD=deneme-kasa psql -h 127.0.0.1 -U kasa -d postgres -c "SELECT 1"

# @example md5-duzelt
#? Parolası hâlâ MD5 ile saklanan rolleri bulur.
psql -c "SELECT rolname FROM pg_authid WHERE rolpassword LIKE 'md5%'"
#? kasa'nın parolasını yeniden verir; bu kez varsayılan scram-sha-256 ile saklanır.
psql -q -c "ALTER ROLE kasa PASSWORD 'deneme-kasa'"
#? kasa ile yeniden bağlanır; artık bağlanabilir.
PGPASSWORD=deneme-kasa psql -h 127.0.0.1 -U kasa -d postgres -Atc "SELECT 'kasa bağlandı'"

# @example suresi-dolmus error
#? kasa'nın parolasının geçerlilik tarihini geçmiş bir tarihe çeker.
psql -q -c "ALTER ROLE kasa VALID UNTIL '2026-01-01'"
#? kasa ile doğru parolayla bağlanmayı dener; parolanın süresi dolduğu için reddedilir.
PGPASSWORD=deneme-kasa psql -h 127.0.0.1 -U kasa -d postgres -c "SELECT 1"

# @example log
#? Sunucu logunda her parola hatasının DETAIL satırını gösterir; istemcinin göremediği gerçek sebep buradadır.
grep -A1 "FATAL:  password authentication failed" /srv/cuzdan/sunucu.log | grep -oE "DETAIL:.*"

# @example pgpass
#? Bir parola dosyası yazar: biçimi adres:port:veritabanı:kullanıcı:parola.
echo "127.0.0.1:5432:postgres:odeme:deneme-odeme" > /srv/cuzdan/pgpass
#? Dosyayı herkesin okuyabileceği hâle getirir.
chmod 644 /srv/cuzdan/pgpass
#? PGPASSFILE ile bu dosyayı verir ve -w ile parola sormadan bağlanmayı dener; libpq herkesin okuyabildiği dosyayı kullanmaz.
PGPASSFILE=/srv/cuzdan/pgpass psql -w -h 127.0.0.1 -U odeme -d postgres -Atc "SELECT 'bağlandı'"
#? Dosyayı yalnızca sahibinin okuyup yazabileceği hâle getirir.
chmod 600 /srv/cuzdan/pgpass
#? Aynı bağlantıyı tekrarlar; parola artık dosyadan okunur.
PGPASSFILE=/srv/cuzdan/pgpass psql -w -h 127.0.0.1 -U odeme -d postgres -Atc "SELECT 'bağlandı'"
