# 22.6 Tablespaces: CREATE TABLESPACE on another directory, the pg_tblspc
# link, putting a table there, the CREATE privilege on a tablespace, moving
# a table (ACCESS EXCLUSIVE lock), DROP TABLESPACE only when empty, and what
# happens when the tablespace directory is lost.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/klinik/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/klinik/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/klinik/data -l /srv/klinik/sunucu.log start > /dev/null
#? klinik veritabanını oluşturur.
psql -q -c "CREATE DATABASE klinik"
#? psql'in \db meta-komutu tablespace'leri adları, sahipleri ve dizinleriyle listeler.
psql -c "\db"

# @example olustur
#? Tablespace için boş bir dizin oluşturur.
mkdir /srv/arsiv_disk
#? Bu dizini arsiv adlı bir tablespace yapar.
psql -c "CREATE TABLESPACE arsiv LOCATION '/srv/arsiv_disk'"
#? psql'in \db meta-komutu tablespace'leri adları, sahipleri ve dizinleriyle listeler.
psql -c "\db"
#? Veri dizinindeki pg_tblspc klasörünü listeler; her tablespace için OID'si adında bir bağlantı (symlink) vardır.
ls /srv/klinik/data/pg_tblspc
#? Bu bağlantının gösterdiği dizini yazar.
readlink /srv/klinik/data/pg_tblspc/*

# @example yok error
#? Var olmayan bir dizinde tablespace oluşturmayı dener; dizin önceden var olmalıdır.
psql -c "CREATE TABLESPACE yedek LOCATION '/srv/yedek_disk'"

# @example tablo
#? randevular'ı varsayılan yerde, rontgenler'i arsiv tablespace'inde oluşturur ve rontgenler'e 2.000 satır ekler.
psql -d klinik -q <<'SQL'
CREATE TABLE randevular (id int, hasta text, tarih date);
CREATE TABLE rontgenler (id int, hasta text, goruntu text) TABLESPACE arsiv;
INSERT INTO rontgenler SELECT g, 'hasta ' || g, repeat('x', 500) FROM generate_series(1, 2000) g;
SQL
#? İki tablonun veri dizinine göre dosya yolunu gösterir; arsiv'deki tablonun yolu pg_tblspc ile başlar.
psql -d klinik -c "SELECT relname, pg_relation_filepath(oid) FROM pg_class WHERE relname IN ('randevular', 'rontgenler') ORDER BY relname"
#? Her tablespace'in diskte kapladığı alanı gösterir.
psql -d klinik -c "SELECT spcname, pg_size_pretty(pg_tablespace_size(spcname)) FROM pg_tablespace ORDER BY spcname"

# @example yetki error
# -d nerede yazılırsa yazılsın bağlantının tamamı için geçerlidir: iki -c de klinik'te çalışır.
#? hekim rolünü oluşturur ve klinik'in public şemasında tablo oluşturma hakkı verir.
psql -q -c "CREATE ROLE hekim LOGIN" -d klinik -c "GRANT CREATE ON SCHEMA public TO hekim"
#? hekim olarak arsiv'de tablo oluşturmayı dener; tablespace üzerinde CREATE hakkı yok.
psql -U hekim -d klinik -c "CREATE TABLE eski_filmler (id int) TABLESPACE arsiv"

# @example yetki-ver
#? hekim'e arsiv tablespace'inde CREATE hakkı verir.
psql -c "GRANT CREATE ON TABLESPACE arsiv TO hekim"
#? hekim olarak tabloyu yeniden oluşturur.
psql -U hekim -d klinik -c "CREATE TABLE eski_filmler (id int) TABLESPACE arsiv"
#? arsiv'in yetki listesini (spcacl) gösterir.
psql -c "SELECT spcname, spcacl FROM pg_tablespace WHERE spcname = 'arsiv'"

# @example tasi
#? Bir işlem içinde randevular'ı arsiv'e taşır, taşıma sırasında tablodaki kilidi gösterir ve yeni dosya yolunu yazar. Taşıma ACCESS EXCLUSIVE kilidi alır: bu sürede tabloya kimse erişemez.
psql -d klinik <<'SQL'
BEGIN;
ALTER TABLE randevular SET TABLESPACE arsiv;
SELECT mode FROM pg_locks WHERE relation = 'randevular'::regclass;
COMMIT;
SELECT pg_relation_filepath('randevular');
SQL

# @example sil error
#? arsiv'i silmeyi dener; içinde nesneler olduğu sürece silinemez.
psql -c "DROP TABLESPACE arsiv"

# @example sil-bos
#? randevular'ı varsayılan tablespace'e geri taşır ve arsiv'deki iki tabloyu siler.
psql -d klinik -q -c "ALTER TABLE randevular SET TABLESPACE pg_default" -c "DROP TABLE rontgenler, eski_filmler"
#? Artık boş olan arsiv'i siler.
psql -c "DROP TABLESPACE arsiv"
#? pg_tblspc'de kalan bağlantıları sayar.
ls /srv/klinik/data/pg_tblspc | wc -l

# @example kayip error
# Tablespace dizini kaybolursa ne olur?
#? usb_disk dizinini oluşturur.
mkdir /srv/usb_disk
#? Bu dizini usb adlı bir tablespace yapar.
psql -c "CREATE TABLESPACE usb LOCATION '/srv/usb_disk'"
#? usb'de faturalar tablosunu oluşturur ve 100 satır ekler.
psql -d klinik -q -c "CREATE TABLE faturalar (id int) TABLESPACE usb" -c "INSERT INTO faturalar SELECT generate_series(1, 100)"
#? Sunucuyu durdurur.
pg_ctl -D /srv/klinik/data stop > /dev/null
#? Tablespace dizininin içini siler; diskin kaybolması gibi.
rm -rf /srv/usb_disk/*
#? Sunucuyu yeniden başlatır.
pg_ctl -D /srv/klinik/data -l /srv/klinik/sunucu.log start > /dev/null
#? faturalar'ı okumayı dener; tablonun dosyası artık yok.
psql -d klinik -c "SELECT count(*) FROM faturalar"
