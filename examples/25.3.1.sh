# 25.3.1 Setting Up WAL Archiving: archive_mode and archive_command,
# pg_switch_wal sending a finished segment to the archive, pg_stat_archiver,
# a failing archive_command leaving .ready files and WAL piling up in pg_wal,
# and the archiver catching up once the archive is back.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/veteriner/data > /dev/null 2>&1
#? WAL arşivi için bir dizin oluşturur.
mkdir /srv/arsiv
#? CONF satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır, WAL arşivlemeyi açar ve archive_command'ı verir. %p arşivlenecek WAL dosyasının yolu, %f adıdır; test ! -f aynı adda bir dosyanın üzerine yazılmasını önler.
cat >> /srv/veteriner/data/postgresql.conf <<'CONF'
log_line_prefix = ''
archive_mode = on
archive_command = 'test ! -f /srv/arsiv/%f && cp %p /srv/arsiv/%f'
CONF
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/veteriner/data -l /srv/veteriner/sunucu.log start > /dev/null
#? archive_mode ve archive_command'ın değerlerini gösterir.
psql -c "SHOW archive_mode" -c "SHOW archive_command"
#? veteriner veritabanını oluşturur.
psql -q -c "CREATE DATABASE veteriner"
#? asilar tablosunu oluşturur.
psql -d veteriner -q -c "CREATE TABLE asilar (hayvan text, asi text, tarih date)"

# @example gecis
#? Bir satır ekler.
psql -d veteriner -q -c "INSERT INTO asilar VALUES ('Pamuk', 'kuduz', '2026-12-01')"
#? Sunucunun şu an yazdığı WAL dosyasının adını gösterir.
psql -Atc "SELECT pg_walfile_name(pg_current_wal_lsn())"
#? pg_switch_wal() sunucuyu yeni bir WAL dosyasına geçirir; dolan dosya arşivlenmeye hazır olur.
psql -q -c "SELECT pg_switch_wal()" > /dev/null
#? En az bir dosya arşivlenene kadar bekler.
until [ "$(psql -Atc 'SELECT archived_count FROM pg_stat_archiver')" -ge 1 ]; do sleep 0.2; done
#? Arşiv dizinini listeler.
ls /srv/arsiv
#? pg_stat_archiver'dan kaç WAL dosyasının arşivlendiğini, son arşivleneni ve başarısız deneme bilgisini gösterir.
psql -c "SELECT archived_count, last_archived_wal, failed_count FROM pg_stat_archiver"

# @example hata
#? Arşiv dizininin adını değiştirir; disk takılı değilmiş gibi, archive_command artık başarısız olur.
mv /srv/arsiv /srv/arsiv_takili_degil
#? Üç kez bir satır ekleyip WAL dosyasını değiştirir.
for i in 1 2 3; do
  psql -d veteriner -q -c "INSERT INTO asilar VALUES ('Karabaş', 'karma', '2026-12-0$i')"
  psql -q -c "SELECT pg_switch_wal()" > /dev/null
done
#? Arşivleme en az bir kez başarısız olana kadar bekler.
until [ "$(psql -Atc 'SELECT failed_count FROM pg_stat_archiver')" -ge 1 ]; do sleep 0.2; done
#? Sunucu logunda arşiv komutunun başarısız olduğunu söyleyen ilk satırları gösterir.
grep -m 2 -A 1 'archive command failed' /srv/veteriner/sunucu.log | head -2
#? pg_wal/archive_status dizinini listeler: .ready arşivlenmeyi bekleyen, .done arşivlenmiş dosyaları gösterir.
ls /srv/veteriner/data/pg_wal/archive_status
#? pg_stat_archiver'dan kaç WAL dosyasının arşivlendiğini, son arşivleneni ve başarısız deneme bilgisini gösterir.
psql -c "SELECT archived_count, last_archived_wal, last_failed_wal FROM pg_stat_archiver"

# @example duzeldi
#? Arşiv dizinini eski adına döndürür.
mv /srv/arsiv_takili_degil /srv/arsiv
#? Bir satır daha ekler.
psql -d veteriner -q -c "INSERT INTO asilar VALUES ('Tekir', 'kuduz', '2026-12-05')"
#? pg_switch_wal() sunucuyu yeni bir WAL dosyasına geçirir; dolan dosya arşivlenmeye hazır olur.
psql -q -c "SELECT pg_switch_wal()" > /dev/null
#? Bekleyen dosyalar da arşivlenene kadar bekler; sunucu başarısız dosyaları kendiliğinden yeniden dener.
until [ "$(psql -Atc 'SELECT archived_count FROM pg_stat_archiver')" -ge 5 ]; do sleep 0.2; done
#? Arşiv dizinini listeler.
ls /srv/arsiv
#? archive_status dizinini listeler.
ls /srv/veteriner/data/pg_wal/archive_status
