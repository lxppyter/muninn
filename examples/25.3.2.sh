# 25.3.2 Making a Base Backup: pg_basebackup -X stream, backup_label,
# backup_manifest and pg_verifybackup (and a tampered backup failing it),
# starting a copy from the backup, the tar format, and pg_basebackup
# refusing a source page whose checksum is wrong.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/otel/data > /dev/null 2>&1
#? Arşiv ve yedek dizinlerini oluşturur.
mkdir /srv/arsiv /srv/yedek
#? CONF satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır, WAL arşivlemeyi açar ve archive_command'ı verir. %p arşivlenecek WAL dosyasının yolu, %f adıdır; test ! -f aynı adda bir dosyanın üzerine yazılmasını önler.
cat >> /srv/otel/data/postgresql.conf <<'CONF'
log_line_prefix = ''
archive_mode = on
archive_command = 'test ! -f /srv/arsiv/%f && cp %p /srv/arsiv/%f'
CONF
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/otel/data -l /srv/otel/sunucu.log start > /dev/null
#? otel veritabanını oluşturur.
psql -q -c "CREATE DATABASE otel"
#? rezervasyonlar tablosunu oluşturur ve 5.000 satır ekler.
psql -d otel -q <<'SQL'
CREATE TABLE rezervasyonlar (id int PRIMARY KEY, misafir text, giris date);
INSERT INTO rezervasyonlar SELECT g, 'misafir ' || g, date '2026-12-01' + g % 30 FROM generate_series(1, 5000) g;
SQL
#? Tablonun satır sayısını gösterir.
psql -d otel -c "SELECT count(*) FROM rezervasyonlar"

# @example al
#? Çalışan sunucunun fiziksel yedeğini alır. -X stream yedek sırasında üretilen WAL'ı da yedeğe katar; -c fast, yedeğin başında hemen bir checkpoint yapılmasını ister.
pg_basebackup -D /srv/yedek/taban -X stream -c fast
#? Yedek dizinini listeler; veri dizininin bir kopyasıdır.
ls /srv/yedek/taban

# @example etiket
#? Yedeğin backup_label dosyasını gösterir; yedeğin başladığı WAL konumunu ve checkpoint'i yazar. Zaman satırı atılır.
grep -v 'TIME' /srv/yedek/taban/backup_label

# @example dogrula
#? pg_verifybackup, yedekteki dosyaları backup_manifest'e göre doğrular.
pg_verifybackup /srv/yedek/taban

# @example bozuk-yedek error
#? Yedeğin bir kopyasını alır.
cp -r /srv/yedek/taban /srv/yedek/kurcalanmis
#? rezervasyonlar tablosunun veri dosyasının yolunu dosya değişkenine saklar.
dosya=$(psql -d otel -Atc "SELECT pg_relation_filepath('rezervasyonlar')")
#? Kopyadaki bu dosyanın sonuna bir bayt ekler.
printf 'x' >> /srv/yedek/kurcalanmis/$dosya
#? Kurcalanmış kopyayı doğrulamayı dener; dosyanın boyutu manifesttekiyle uyuşmaz.
pg_verifybackup /srv/yedek/kurcalanmis

# @example calistir
#? Yedeği 5433 portunda, arşivlemeyi kapatarak ayrı bir sunucu olarak başlatır; -w açılışı bekler.
pg_ctl -D /srv/yedek/taban -o "-p 5433 -c archive_mode=off" -l /srv/yedek/kopya.log start -w > /dev/null
#? Yedekten açılan sunucuda tablonun satır sayısını gösterir.
psql -p 5433 -d otel -c "SELECT count(*) FROM rezervasyonlar"
#? Yedekten açılan sunucuyu durdurur.
pg_ctl -D /srv/yedek/taban stop > /dev/null

# @example tar
#? Yedeği tar biçiminde (-Ft) ve sıkıştırılmış (-z) olarak alır.
pg_basebackup -D /srv/yedek/tar -Ft -z -X stream -c fast
#? Tar yedeğin dosyalarını listeler.
ls /srv/yedek/tar
#? Tar yedeği doğrular; -n, WAL'ın ayrıştırılarak kontrol edilmesini atlar.
pg_verifybackup -n /srv/yedek/tar

# @example checksum error
#? rezervasyonlar tablosunun veri dosyasının yolunu dosya değişkenine saklar.
dosya=$(psql -d otel -Atc "SELECT pg_relation_filepath('rezervasyonlar')")
#? CHECKPOINT ile bellekteki değişiklikleri diske yazar.
psql -q -c "CHECKPOINT"
#? Çalışan sunucunun veri dosyasında bir baytı değiştirir; sayfanın checksum'ı artık tutmaz.
printf 'x' | dd of=/srv/otel/data/$dosya bs=1 seek=5000 conv=notrunc status=none
#? Yedek almayı dener; pg_basebackup yedek alırken sayfa checksum'larını doğrular ve bozuk sayfayı bulur.
pg_basebackup -D /srv/yedek/bozuk -X stream -c fast
