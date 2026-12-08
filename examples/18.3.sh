# 18.3 Starting the Database Server: a cluster on the default port 5432, started,
# broken and reached for real in the shell container.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için peer, TCP/IP bağlantıları için scram-sha-256 yöntemini pg_hba.conf'a yazar. Çıktısı gizlenir.
initdb -D /srv/cuzdan/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
#? AYAR satırına kadar olan iki ayarı postgresql.conf'un sonuna ekler: log önekini kapatır ve sunucunun yalnızca 127.0.0.1 adresini dinlemesini sağlar.
cat >> /srv/cuzdan/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
listen_addresses = '127.0.0.1'
AYAR

# @example baslat
#? Sunucuyu bu veri diziniyle başlatır; -l log dosyasını verir. pg_ctl sunucunun hazır olmasını bekler ve sonucu yazar.
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start

# @example log
#? Sunucu logunda dinlenen adresleri ve sunucunun bağlantı kabul etmeye hazır olduğunu gösteren satırı bulur.
grep -E "listening|ready" /srv/cuzdan/sunucu.log

# @example ayni-port error
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için peer, TCP/IP bağlantıları için scram-sha-256 yöntemini pg_hba.conf'a yazar. Çıktısı gizlenir.
initdb -D /srv/cuzdan2/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
#? AYAR satırına kadar olan iki ayarı postgresql.conf'un sonuna ekler: log önekini kapatır ve sunucunun yalnızca 127.0.0.1 adresini dinlemesini sağlar.
cat >> /srv/cuzdan2/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
listen_addresses = '127.0.0.1'
AYAR
#? İkinci kümeyi başlatmayı dener; aynı port (5432) ilk sunucu tarafından kullanıldığı için başlatılamaz.
pg_ctl -D /srv/cuzdan2/data -l /srv/cuzdan2/sunucu.log start

# @example ayni-port-log
#? İkinci sunucunun log dosyasını gösterir; başlayamama sebebi burada yazar.
cat /srv/cuzdan2/sunucu.log

# @example reddedildi error
#? 127.0.0.1 adresinin 5999 portuna TCP/IP ile bağlanmayı dener; o portta dinleyen sunucu yok.
psql -h 127.0.0.1 -p 5999 -c 'SELECT 1'

# @example soket error
#? -h verilmediği için TCP yerine Unix soketiyle, 5999 portunun soket dosyası üzerinden bağlanmayı dener.
psql -p 5999 -c 'SELECT 1'

# @example dinlemiyor error
#? IPv6 yerel adresine (::1) bağlanmayı dener; sunucu yalnızca 127.0.0.1'i dinlediği için bağlantı kurulamaz.
psql -h ::1 -c 'SELECT 1'
