# 25.3.3 Making an Incremental Backup: summarize_wal, a full backup, an
# incremental backup that holds only the changed blocks, pg_combinebackup
# rebuilding a full data directory and starting it, an incremental backup
# that cannot be used alone, and summarize_wal turned off.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kuyumcu/data > /dev/null 2>&1
#? Yedek dizinini oluşturur.
mkdir /srv/yedek
#? CONF satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır ve artımlı yedeğin gerektirdiği WAL özetlemeyi (summarize_wal) açar.
cat >> /srv/kuyumcu/data/postgresql.conf <<'CONF'
log_line_prefix = ''
summarize_wal = on
CONF
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kuyumcu/data -l /srv/kuyumcu/sunucu.log start > /dev/null
#? kuyumcu veritabanını oluşturur.
psql -q -c "CREATE DATABASE kuyumcu"
#? 200.000 satırlık urunler tablosunu ve boş satislar tablosunu oluşturur.
psql -d kuyumcu -q <<'SQL'
CREATE TABLE urunler (id int PRIMARY KEY, ad text, gram numeric);
INSERT INTO urunler SELECT g, 'bilezik ' || g, 10 + g % 20 FROM generate_series(1, 200000) g;
CREATE TABLE satislar (id int, urun_id int, tarih date);
SQL
#? summarize_wal'ın değerini gösterir.
psql -c "SHOW summarize_wal"

# @example tam
#? Pazartesi günü tam bir yedek alır.
pg_basebackup -D /srv/yedek/pazartesi -c fast
#? Yedeğin base ve pg_wal dizinlerinin boyutunu gösterir.
du -sh --apparent-size /srv/yedek/pazartesi/base /srv/yedek/pazartesi/pg_wal

# @example artimli
#? satislar'a iki satır ekler.
psql -d kuyumcu -q -c "INSERT INTO satislar VALUES (1, 42, '2026-12-08'), (2, 7, '2026-12-08')"
#? Salı günü artımlı bir yedek alır: --incremental, pazartesi yedeğinin manifestini verir; yalnızca o zamandan beri değişen bloklar yedeklenir.
pg_basebackup -D /srv/yedek/sali -c fast --incremental=/srv/yedek/pazartesi/backup_manifest
#? Artımlı yedeğin boyutunu gösterir.
du -sh --apparent-size /srv/yedek/sali/base /srv/yedek/sali/pg_wal
#? Artımlı yedeğin backup_label'ındaki INCREMENTAL satırlarını gösterir; hangi yedeğe dayandığını yazar.
grep 'INCREMENTAL' /srv/yedek/sali/backup_label

# @example birlestir
# Artımlı yedek tek başına açılmaz; önce tam yedekle birleştirilir.
#? pg_combinebackup pazartesi ve salı yedeklerini birleştirip tam bir yedek oluşturur.
pg_combinebackup /srv/yedek/pazartesi /srv/yedek/sali -o /srv/yedek/birlesik
#? Birleşik yedeği doğrular.
pg_verifybackup /srv/yedek/birlesik
#? Birleşik yedeği 5433 portunda bir sunucu olarak başlatır.
pg_ctl -D /srv/yedek/birlesik -o "-p 5433" -l /srv/yedek/birlesik.log start -w > /dev/null
#? Birleşik yedekte iki tablonun satır sayısını gösterir.
psql -p 5433 -d kuyumcu -c "SELECT (SELECT count(*) FROM urunler) AS urun, (SELECT count(*) FROM satislar) AS satis"
#? Birleşik yedekten açılan sunucuyu durdurur.
pg_ctl -D /srv/yedek/birlesik stop > /dev/null

# @example tek-basina error
#? Yalnızca artımlı yedeği birleştirmeyi dener; ilk yedek tam bir yedek olmalıdır.
pg_combinebackup /srv/yedek/sali -o /srv/yedek/yalniz

# @example kapali error
#? summarize_wal'ı kapatır ve ayarları yeniden yükletir.
psql -q -c "ALTER SYSTEM SET summarize_wal = off" -c "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? Artımlı yedek almayı dener; WAL özetleme kapalıyken artımlı yedek alınamaz.
pg_basebackup -D /srv/yedek/carsamba -c fast --incremental=/srv/yedek/sali/backup_manifest
