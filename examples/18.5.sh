# 18.5 Shutting Down the Server: smart, fast and immediate shutdown on a real
# server, with an open session that does not end by itself.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için peer, TCP/IP bağlantıları için scram-sha-256 yöntemini pg_hba.conf'a yazar. Çıktısı gizlenir.
initdb -D /srv/kargo/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
#? AYAR satırına kadar olan iki ayarı postgresql.conf'un sonuna ekler: log önekini kapatır ve sunucunun yalnızca 127.0.0.1 adresini dinlemesini sağlar.
cat >> /srv/kargo/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
listen_addresses = '127.0.0.1'
AYAR
#? Sunucuyu başlatır; log çıktısı sunucu.log dosyasına yazılır.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start > /dev/null

# @example oturum
#? 600 saniye uyuyan bir oturumu arka planda açar; çıktısı ve hataları oturum.log dosyasına yazılır.
psql -c "SELECT pg_sleep(600)" > /srv/kargo/oturum.log 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? pg_stat_activity'de sorgusu SELECT pg_sleep ile başlayan oturumları sayar.
psql -Atc "SELECT count(*) FROM pg_stat_activity WHERE query LIKE 'SELECT pg_sleep%'"

# @example smart error
#? Smart kapatma ister: sunucu yeni bağlantı kabul etmez ve açık oturumların bitmesini bekler. -t 5 ile pg_ctl kapanmayı en fazla 5 saniye bekler.
pg_ctl -D /srv/kargo/data stop -m smart -t 5

# @example smart-yeni error
#? Smart kapatma sürerken yeni bir bağlantı açmayı dener.
psql -c 'SELECT 1'

# @example fast
#? Fast kapatma: açık işlemler geri alınır, oturumlar sonlandırılır ve sunucu düzgünce kapanır.
pg_ctl -D /srv/kargo/data stop -m fast

# @example fast-oturum
#? Arka plandaki oturumun aldığı mesajı gösterir.
cat /srv/kargo/oturum.log

# @example fast-log
#? Sunucu logunda kapatma isteğini ve kapanış adımlarını gösteren satırları bulur.
grep -E "received|aborting|database system is" /srv/kargo/sunucu.log

# @example immediate
#? Sunucuyu yeni bir log dosyasıyla yeniden başlatır.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu2.log start > /dev/null
#? 100.000 satırlık gonderiler tablosunu oluşturur.
psql -c "CREATE TABLE gonderiler AS SELECT g AS id FROM generate_series(1, 100000) AS g"
#? Immediate kapatma: sunucu düzgün bir kapanış yapmadan hemen durur; bir sonraki açılışta kurtarma çalışır.
pg_ctl -D /srv/kargo/data stop -m immediate

# @example kurtarma
#? Sunucuyu yeniden başlatır; açılışta kurtarma yapılır.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu3.log start > /dev/null
#? Logda sunucunun düzgün kapanmadığının tespit edildiği satırı ve redo (WAL'ın yeniden uygulanması) satırlarını bulur.
grep -E "not properly|redo starts|ready" /srv/kargo/sunucu3.log
#? gonderiler tablosundaki satır sayısını yazar; kurtarmadan sonra verinin yerinde olduğunu gösterir.
psql -Atc "SELECT count(*) FROM gonderiler"
