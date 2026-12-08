# 26.2.5 Streaming Replication (with the setup steps of 26.2.3-26.2.4):
# a replication role and pg_hba.conf line, pg_basebackup -R creating a
# standby, pg_stat_replication on the primary and pg_stat_wal_receiver on
# the standby, changes flowing, writes refused on the standby, lag in bytes,
# and a standby catching up after being stopped.

# @example kur
#? Birincil sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kargo/birincil > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kargo/birincil/postgresql.conf
#? pg_hba.conf'a replikator rolünün 127.0.0.1'den replikasyon bağlantısı açmasına izin veren, parola soran bir satır ekler.
echo "host replication replikator 127.0.0.1/32 scram-sha-256" >> /srv/kargo/birincil/pg_hba.conf
#? Birincil sunucuyu başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/birincil -l /srv/kargo/birincil.log start > /dev/null
#? Replikasyon yapabilen (REPLICATION) ve parolalı replikator rolünü ve kargo veritabanını oluşturur.
psql -q <<'SQL'
CREATE ROLE replikator REPLICATION LOGIN PASSWORD 'deneme-repl';
CREATE DATABASE kargo;
SQL
#? gonderiler tablosunu oluşturur ve 1.000 satır ekler.
psql -d kargo -q -c "CREATE TABLE gonderiler (takip_no int PRIMARY KEY, durum text)" -c "INSERT INTO gonderiler SELECT g, 'yolda' FROM generate_series(1, 1000) g"
#? wal_level ve max_wal_senders'ın varsayılan değerlerini gösterir; replikasyon için varsayılanlar yeterlidir.
psql -c "SHOW wal_level" -c "SHOW max_wal_senders"

# @example replika
#? replikator rolüyle TCP üzerinden birincilin yedeğini alır ve replikayı oluşturur. -R, standby.signal dosyasını ve bağlantı bilgisini (primary_conninfo) yazar.
PGPASSWORD=deneme-repl pg_basebackup -h 127.0.0.1 -U replikator -D /srv/kargo/replika -R -c fast
#? Replika dizinindeki signal dosyasını gösterir; standby.signal, sunucunun replika olarak açılmasını söyler.
ls /srv/kargo/replika | grep signal
#? postgresql.auto.conf'taki primary_conninfo'dan kullanıcı, adres ve port parçalarını gösterir.
grep -o "user=[a-z]*\|host=[0-9.]*\|port=[0-9]*" /srv/kargo/replika/postgresql.auto.conf
#? Replikayı 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/kargo/replika -o "-p 5433" -l /srv/kargo/replika.log start -w > /dev/null
#? Replika logunda beklemeye geçtiğini, tutarlı duruma ulaştığını, WAL akışına başladığını ve salt okunur bağlantı kabul ettiğini gösteren satırları bulur.
grep -E 'entering standby|consistent recovery|started streaming|read-only' /srv/kargo/replika.log | sed 's/ at 0.*//'

# @example durum
#? Birincilde pg_stat_replication'dan bağlı replikayı gösterir: kullanıcı, adres, durum ve eşzamanlılık (sync_state).
psql -c "SELECT usename, application_name, client_addr, state, sync_state FROM pg_stat_replication"
#? Replikada kurtarma modunda olduğunu ve pg_stat_wal_receiver'dan bağlı olduğu birincili gösterir.
psql -p 5433 -c "SELECT pg_is_in_recovery(), status, sender_host, sender_port FROM pg_stat_wal_receiver"

# @example akis
#? Birincilde 300 satırı günceller.
psql -d kargo -q -c "UPDATE gonderiler SET durum = 'teslim edildi' WHERE takip_no <= 300"
#? Replika birincilin son WAL konumuna kadar her şeyi uygulayana kadar bekler.
until [ "$(psql -Atc "SELECT replay_lsn = pg_current_wal_lsn() FROM pg_stat_replication")" = "t" ]; do sleep 0.2; done
#? Replikada durumları sayar; güncelleme replikaya ulaşmıştır.
psql -p 5433 -d kargo -c "SELECT durum, count(*) FROM gonderiler GROUP BY durum ORDER BY durum"

# @example yazma error
#? Replikada güncelleme yapmayı dener; replika salt okunurdur.
psql -p 5433 -d kargo -c "UPDATE gonderiler SET durum = 'kayıp' WHERE takip_no = 1"

# @example gecikme
#? Replikayı durdurur.
pg_ctl -D /srv/kargo/replika stop > /dev/null
#? Replika kapalıyken birincile 5.000 satır ekler.
psql -d kargo -q -c "INSERT INTO gonderiler SELECT g, 'yolda' FROM generate_series(1001, 6000) g"
#? Birincile bağlı replika sayısını gösterir.
psql -c "SELECT count(*) AS bagli_replika FROM pg_stat_replication"
#? Replikayı 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/kargo/replika -o "-p 5433" -l /srv/kargo/replika.log start -w > /dev/null
#? Replika birincilin son WAL konumuna kadar her şeyi uygulayana kadar bekler.
until [ "$(psql -Atc "SELECT replay_lsn = pg_current_wal_lsn() FROM pg_stat_replication")" = "t" ]; do sleep 0.2; done
#? Replikanın birincilden kaç bayt geride olduğunu gösterir.
psql -c "SELECT application_name, pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) AS gecikme_bayt FROM pg_stat_replication"
#? Replikadaki satır sayısını gösterir; kapalıyken kaçırdıkları uygulanmıştır.
psql -p 5433 -d kargo -c "SELECT count(*) FROM gonderiler"
