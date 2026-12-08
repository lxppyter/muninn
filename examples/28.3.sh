# 28.3 Write-Ahead Logging: the pg_wal directory, LSNs moving with each
# change, pg_waldump showing a transfer's WAL records, and crash recovery:
# after an immediate stop the committed transfer is replayed from WAL and
# the uncommitted one is gone.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; checksum'lar varsayılan olarak açıktır ve yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/cuzdan/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/cuzdan/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start > /dev/null
#? cuzdan veritabanını oluşturur.
psql -q -c "CREATE DATABASE cuzdan"
#? hesaplar tablosunu oluşturur ve iki hesap ekler.
psql -d cuzdan -q <<'SQL'
CREATE TABLE hesaplar (ad text PRIMARY KEY, bakiye int);
INSERT INTO hesaplar VALUES ('Ayşe', 1000), ('Mehmet', 500);
SQL
#? pg_wal dizinindeki WAL dosyalarını listeler.
ls /srv/cuzdan/data/pg_wal

# @example lsn
#? WAL konumunu \gset ile once değişkenine saklar, bir işlem içinde 200 TL transfer eder, sonra önceki ve sonraki konumu ve aradaki WAL miktarını bayt olarak gösterir.
psql -d cuzdan <<'SQL'
SELECT pg_current_wal_lsn() AS once \gset
BEGIN;
UPDATE hesaplar SET bakiye = bakiye - 200 WHERE ad = 'Ayşe';
UPDATE hesaplar SET bakiye = bakiye + 200 WHERE ad = 'Mehmet';
COMMIT;
SELECT :'once' AS once, pg_current_wal_lsn() AS sonra,
       pg_wal_lsn_diff(pg_current_wal_lsn(), :'once') AS bayt;
SQL

# @example waldump
#? Bir psql oturumunda WAL konumunu okur, Mehmet'in bakiyesini günceller ve konumu yeniden okur. İki konum aralik dosyasına yazılır.
psql -d cuzdan -Atq <<'SQL' > /srv/cuzdan/aralik
SELECT pg_current_wal_lsn();
UPDATE hesaplar SET bakiye = bakiye - 50 WHERE ad = 'Mehmet';
SELECT pg_current_wal_lsn();
SQL
#? pg_waldump ile pg_wal dizinindeki WAL'ı, aralik dosyasındaki iki konum (-s başlangıç, -e bitiş) arasında okur. grep işlemsiz (tx: 0) kayıtları atar, sed her kaydı kaynak yöneticisi (rmgr), işlem numarası, konum ve tür olarak sadeleştirir.
pg_waldump -p /srv/cuzdan/data/pg_wal -s $(sed -n 1p /srv/cuzdan/aralik) -e $(sed -n 2p /srv/cuzdan/aralik) 2>/dev/null \
  | grep -v 'tx: *0,' \
  | sed -E 's/^rmgr: (\S+) .*tx: +([0-9]+), lsn: (\S+),.*desc: (\S+).*/\1  tx=\2  lsn=\3  \4/'

# @example cokme
# Commit edilmemiş bir işlem açıkken sunucu çöker.
#? Arka planda bir işlem açar, Ayşe'nin bakiyesini artırır ve commit etmeden 30 saniye bekler.
psql -d cuzdan -c "BEGIN; UPDATE hesaplar SET bakiye = bakiye + 300 WHERE ad = 'Ayşe'; SELECT pg_sleep(30);" > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? Açık oturumun durumunu ve sorgusunu gösterir.
psql -d cuzdan -c "SELECT state, query FROM pg_stat_activity WHERE datname = 'cuzdan' AND pid <> pg_backend_pid()"
#? Bakiyeleri gösterir; commit edilmemiş değişiklik diğer oturumlarda görünmez.
psql -d cuzdan -c "SELECT ad, bakiye FROM hesaplar ORDER BY ad"
#? Sunucuyu immediate modda durdurur: düzgün kapanış yapılmaz, çökmüş gibi.
pg_ctl -D /srv/cuzdan/data stop -m immediate
#? Arka plandaki oturumun bitmesini bekler; sunucu kapandığı için bağlantısı kopar.
wait

# @example kurtarma
#? Sunucuyu başlatır; açılışta WAL'dan kurtarma (redo) yapılır.
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start -w > /dev/null
#? Logda düzgün kapanmadığının tespit edildiği, redo'nun başladığı ve bittiği ve sunucunun hazır olduğu satırları gösterir.
grep -E 'not properly shut down|redo starts|redo done|ready to accept' /srv/cuzdan/sunucu.log | tail -4 | sed 's/ system usage.*//'
#? Bakiyeleri gösterir; commit edilen transferler yerinde, commit edilmeyen işlem yoktur.
psql -d cuzdan -c "SELECT ad, bakiye FROM hesaplar ORDER BY ad"
