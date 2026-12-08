# 20.15 Authentication Problems: the common connection errors, what the client
# sees, and what the server log says. Passwords here are throwaway test values.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur. Çıktısı ve hataları gizlenir.
initdb -D /srv/cuzdan/data > /dev/null 2>&1
#? AYAR satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır ve log_connections ile kimlik doğrulama ve yetkilendirme adımlarını loga yazdırır.
cat >> /srv/cuzdan/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
log_connections = 'authentication,authorization'
AYAR
#? pg_hba.conf'u baştan yazar: postgres yerel soketten peer ile girer; 127.0.0.1'den gelen her bağlantı scram-sha-256 ile parola sorar. Satırlar yukarıdan aşağı okunur; bağlantıya uyan ilk satır kullanılır.
cat > /srv/cuzdan/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER      ADDRESS       METHOD
local   all       postgres                peer
host    all       all       127.0.0.1/32  scram-sha-256
HBA
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start > /dev/null
#? cuzdan ve muhasebe veritabanlarını oluşturur, muhasebe'ye bağlanma hakkını herkesten (PUBLIC) alır ve üç rol oluşturur: odeme, giriş yapamayan (NOLOGIN) arsiv ve en fazla 1 bağlantı açabilen kasa.
psql -q <<'SQL'
CREATE DATABASE cuzdan;
CREATE DATABASE muhasebe;
REVOKE CONNECT ON DATABASE muhasebe FROM PUBLIC;
CREATE ROLE odeme LOGIN PASSWORD 'deneme-odeme';
CREATE ROLE arsiv NOLOGIN PASSWORD 'deneme-arsiv';
CREATE ROLE kasa LOGIN PASSWORD 'deneme-kasa' CONNECTION LIMIT 1;
SQL
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo hazır

# @example basarili
#? odeme ile doğru parolayla cuzdan veritabanına bağlanır.
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 dbname=cuzdan user=odeme" -Atc "SELECT current_user || ' @ ' || current_database()"
#? Sunucu logunda odeme'nin kimliğinin doğrulandığı ve yetkilendirildiği satırları bulur.
grep -oE "LOG:  connection (authenticated|authorized).*odeme.*" /srv/cuzdan/sunucu.log

# @example baglanamiyor error
#? 5433 portuna bağlanmayı dener; o portta dinleyen sunucu yok.
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 port=5433 dbname=cuzdan user=odeme" -c "SELECT 1"

# @example kayit-yok error
#? IPv6 yerel adresinden (::1) bağlanmayı dener; pg_hba.conf'ta bu adresi kapsayan bir satır yok.
PGPASSWORD=deneme-odeme psql "host=::1 dbname=cuzdan user=odeme" -c "SELECT 1"

# @example rol-yok error
#? Yanlış yazılmış bir rol adıyla (odemee) bağlanmayı dener.
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 dbname=cuzdan user=odemee" -c "SELECT 1"

# @example db-yok error
#? Yanlış yazılmış bir veritabanı adıyla (cuzdn) bağlanmayı dener.
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 dbname=cuzdn user=odeme" -c "SELECT 1"

# @example nologin error
#? Giriş yapamayan (NOLOGIN) arsiv rolüyle, doğru parolayla bağlanmayı dener.
PGPASSWORD=deneme-arsiv psql "host=127.0.0.1 dbname=cuzdan user=arsiv" -c "SELECT 1"

# @example connect error
#? odeme ile CONNECT hakkı olmayan muhasebe veritabanına bağlanmayı dener.
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 dbname=muhasebe user=odeme" -c "SELECT 1"

# @example limit error
#? kasa ile 3 saniye süren bir oturumu arka planda açar; kasa'nın tek bağlantı hakkını kullanır.
PGPASSWORD=deneme-kasa psql "host=127.0.0.1 dbname=cuzdan user=kasa" -c "SELECT pg_sleep(3)" > /dev/null &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? kasa ile ikinci bir bağlantı açmayı dener; bağlantı sınırı (CONNECTION LIMIT 1) dolu.
PGPASSWORD=deneme-kasa psql "host=127.0.0.1 dbname=cuzdan user=kasa" -c "SELECT 1"
#? Bir önceki psql'in çıkış kodunu status değişkenine saklar.
status=$?
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Kutuyu saklanan çıkış koduyla bitirir; böylece kutunun sonucu ikinci bağlantının sonucudur.
exit $status

# @example log
#? Sunucu logundaki FATAL ve DETAIL satırlarını gösterir; her hatanın sunucu tarafındaki açıklaması buradadır.
grep -oE "(FATAL|DETAIL):.*" /srv/cuzdan/sunucu.log | grep -vE "database system"
