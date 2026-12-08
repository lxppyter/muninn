# 28.2 Data Checksums: checksums on by default, a page corrupted on disk,
# the read error and the checksum_failures counter, pg_checksums --check
# (only on a stopped cluster), ignore_checksum_failure returning the wrong
# value, and enabling checksums offline on an old-style cluster.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; checksum'lar varsayılan olarak açıktır ve yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/noter/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/noter/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/noter/data -l /srv/noter/sunucu.log start > /dev/null
#? data_checksums'ın değerini gösterir: kümede sayfa checksum'larının açık olup olmadığını.
psql -c "SHOW data_checksums"
#? noter veritabanını oluşturur.
psql -q -c "CREATE DATABASE noter"
#? senetler tablosunu oluşturur ve üç senet ekler.
psql -d noter -q <<'SQL'
CREATE TABLE senetler (no int, belge text);
INSERT INTO senetler VALUES
  (1, 'Tapu satış senedi, bedel 1.250.000 TL'),
  (2, 'Kira sözleşmesi, aylık 18.000 TL'),
  (3, 'Vekaletname');
SQL
#? Senetleri okur.
psql -d noter -c "SELECT * FROM senetler"
#? Tablonun veri dosyasının yolunu yazar ve tee ile aynı zamanda dosya adlı bir dosyaya saklar.
psql -d noter -Atc "SELECT pg_relation_filepath('senetler')" | tee /srv/noter/dosya

# @example bozul error
# Disk bozulması: sunucu kapalıyken veri dosyasında tek bir bayt değişir.
#? Sunucuyu durdurur.
pg_ctl -D /srv/noter/data stop > /dev/null
#? Tablonun veri dosyasının tam yolunu dosya değişkenine saklar.
dosya=/srv/noter/data/$(cat /srv/noter/dosya)
#? grep -boa ile dosyada 1.250.000 metninin kaçıncı baytta olduğunu bulur ve yer değişkenine saklar.
yer=$(grep -boa '1.250.000' "$dosya" | cut -d: -f1)
#? dd ile o bayta 9 yazar: 1.250.000 → 9.250.000. conv=notrunc dosyanın geri kalanını korur.
printf '9' | dd of="$dosya" bs=1 seek="$yer" conv=notrunc status=none
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/noter/data -l /srv/noter/sunucu.log start > /dev/null
#? Senetleri okumayı dener; sayfanın checksum'ı tutmadığı için sunucu sayfayı geçersiz sayar.
psql -d noter -c "SELECT * FROM senetler"

# @example sayac
#? pg_stat_database'ten noter veritabanında kaç checksum hatası görüldüğünü gösterir.
psql -c "SELECT datname, checksum_failures FROM pg_stat_database WHERE datname = 'noter'"

# @example calisirken error
#? Sunucu çalışırken pg_checksums ile kümeyi kontrol etmeyi dener; küme kapalı olmalıdır.
pg_checksums --check -D /srv/noter/data

# @example kontrol error
#? Sunucuyu durdurur.
pg_ctl -D /srv/noter/data stop > /dev/null
#? pg_checksums --check, kapalı kümedeki her sayfanın checksum'ını doğrular ve bozuk sayfaları bildirir.
pg_checksums --check -D /srv/noter/data
#? Bir önceki komutun çıkış kodunu status değişkenine saklar.
status=$?
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/noter/data -l /srv/noter/sunucu.log start > /dev/null
#? Kutuyu saklanan çıkış koduyla bitirir; böylece kutunun sonucu asıl denenen komutun sonucudur.
exit $status

# @example yoksay
#? Oturumda ignore_checksum_failure'ı açıp senetleri okur; sunucu uyarı verir ama bozuk sayfayı okur. Bozulmuş veri de olduğu gibi gelir.
psql -d noter <<'SQL'
SET ignore_checksum_failure = on;
SELECT * FROM senetler;
SQL

# @example etkinlestir
#? noter kümesini durdurur.
pg_ctl -D /srv/noter/data stop > /dev/null
# Checksum'sız kurulmuş eski bir küme.
#? --no-data-checksums ile checksum'ları kapalı yeni bir küme oluşturur.
initdb --no-data-checksums -D /srv/eski/data > /dev/null 2>&1
#? Eski kümeyi başlatır.
pg_ctl -D /srv/eski/data -l /srv/eski/sunucu.log start > /dev/null
#? data_checksums'ın değerini gösterir: kümede sayfa checksum'larının açık olup olmadığını.
psql -c "SHOW data_checksums"
#? Eski kümeyi durdurur; pg_checksums kapalı kümede çalışır.
pg_ctl -D /srv/eski/data stop > /dev/null
#? pg_checksums --enable ile kümedeki her sayfaya checksum yazar ve checksum'ları açar.
pg_checksums --enable -D /srv/eski/data
#? Eski kümeyi yeniden başlatır.
pg_ctl -D /srv/eski/data -l /srv/eski/sunucu.log start > /dev/null
#? data_checksums'ın değerini gösterir: kümede sayfa checksum'larının açık olup olmadığını.
psql -c "SHOW data_checksums"
