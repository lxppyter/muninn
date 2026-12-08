# 19.3 Connections and Authentication: a server with 6 connection slots,
# filled up by an application until only the reserved slots are left.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için trust, yani parolasız giriş; TCP/IP bağlantıları için scram-sha-256. Çıktısı ve hataları gizlenir.
initdb -D /srv/cuzdan/data --auth-local=trust --auth-host=scram-sha-256 > /dev/null 2>&1
#? AYAR satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır, toplam bağlantı sınırını 6 yapar, 2 yeri süper kullanıcılara ve 1 yeri pg_use_reserved_connections rolünün üyelerine ayırır.
cat >> /srv/cuzdan/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
max_connections = 6
superuser_reserved_connections = 2
reserved_connections = 1
AYAR
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start > /dev/null
#? Giriş yapabilen iki rol oluşturur: uygulama ve izleme. izleme, ayrılmış bağlantıları kullanabilen pg_use_reserved_connections rolüne üye yapılır.
psql -q -c "CREATE ROLE uygulama LOGIN" -c "CREATE ROLE izleme LOGIN IN ROLE pg_use_reserved_connections"
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo ok

# @example doldur
#? uygulama rolüyle 60 saniye uyuyan 3 oturumu arka planda açar; sıradan rollerin kullanabileceği yerleri doldurur.
for i in 1 2 3; do
  psql -U uygulama -d postgres -c "SELECT pg_sleep(60)" > /dev/null 2>&1 &
done
#? Kabuğu 2 saniye bekletir; arka plandaki oturumların bağlanmasına zaman tanır.
sleep 2
#? pg_stat_activity'den istemci oturumlarını kullanıcıya göre sayar.
psql -U postgres -c "SELECT usename, count(*) FROM pg_stat_activity WHERE backend_type = 'client backend' GROUP BY usename ORDER BY usename"

# @example uygulama-dorduncu error
#? uygulama rolüyle dördüncü bir bağlantı açmayı dener; kalan yerler ayrılmış olduğu için reddedilir.
psql -U uygulama -d postgres -c "SELECT 1"

# @example izleme
#? izleme rolüyle bağlanır; bu rol pg_use_reserved_connections üyesi olduğu için ayrılmış yeri kullanabilir.
psql -U izleme -d postgres -Atc "SELECT 'izleme bağlandı'"

# @example izleme-ikinci error
#? izleme rolüyle 60 saniye uyuyan bir oturum açar ve ayrılmış yeri doldurur.
psql -U izleme -d postgres -c "SELECT pg_sleep(60)" > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? izleme rolüyle ikinci bir bağlantı açmayı dener; ona ayrılmış yer dolu.
psql -U izleme -d postgres -c "SELECT 1"

# @example yonetici
#? postgres süper kullanıcısıyla bağlanır; süper kullanıcılara ayrılmış yerlerden birini kullanır.
psql -U postgres -Atc "SELECT 'postgres bağlandı'"

# @example tamamen-dolu error
#? postgres ile 60 saniye uyuyan 2 oturum açar ve süper kullanıcılara ayrılmış yerleri de doldurur.
for i in 1 2; do
  psql -U postgres -c "SELECT pg_sleep(60)" > /dev/null 2>&1 &
done
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? Tüm yerler dolduğu için süper kullanıcı bile bağlanamaz.
psql -U postgres -c "SELECT 1"
