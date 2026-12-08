# 25.1 SQL Dump: pg_dump plain and custom formats, pg_restore --list,
# restoring one table's data after a mistake, restoring to a new server
# where the roles are missing, pg_dumpall --globals-only, a single-transaction
# restore that rolls back, and the parallel directory format.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kitapci/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kitapci/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kitapci/data -l /srv/kitapci/sunucu.log start > /dev/null
#? sayfa_sahibi ve giriş yapabilen kasiyer rollerini ve sahibi sayfa_sahibi olan kitapci veritabanını oluşturur.
psql -q <<'SQL'
CREATE ROLE sayfa_sahibi;
CREATE ROLE kasiyer LOGIN;
CREATE DATABASE kitapci OWNER sayfa_sahibi;
SQL
#? sayfa_sahibi rolüne geçip iki tablo oluşturur, doldurur ve kasiyer'e okuma hakkı verir; tabloların sahibi sayfa_sahibi olur.
psql -d kitapci -q <<'SQL'
SET ROLE sayfa_sahibi;
CREATE TABLE kitaplar (id int PRIMARY KEY, ad text, yazar text);
CREATE TABLE satislar (id int PRIMARY KEY, kitap_id int REFERENCES kitaplar, adet int);
INSERT INTO kitaplar VALUES (1, 'Kürk Mantolu Madonna', 'Sabahattin Ali'), (2, 'Tutunamayanlar', 'Oğuz Atay'), (3, 'İnce Memed', 'Yaşar Kemal');
INSERT INTO satislar SELECT g, g % 3 + 1, 1 FROM generate_series(1, 1000) g;
GRANT SELECT ON kitaplar, satislar TO kasiyer;
SQL
#? İki tablonun satır sayısını gösterir.
psql -d kitapci -c "SELECT (SELECT count(*) FROM kitaplar) AS kitap, (SELECT count(*) FROM satislar) AS satis"

# @example duz
#? kitaplar tablosunu düz SQL olarak yedekler; grep, çıktının yalnızca komut ve veri satırlarını gösterir.
pg_dump -d kitapci -t kitaplar | grep -E '^(CREATE|ALTER|COPY|GRANT|[0-9])'

# @example ozel
#? Yedekler için bir dizin oluşturur.
mkdir /srv/yedek
#? Veritabanını özel biçimde (-Fc) tek bir dosyaya yedekler; bu biçim pg_restore ile seçerek geri yüklenebilir.
pg_dump -d kitapci -Fc -f /srv/yedek/kitapci.dump
#? Yedeğin içindekiler listesini gösterir; grep yorum satırlarını atar.
pg_restore --list /srv/yedek/kitapci.dump | grep -v '^;'

# @example kaza
#? Kaza: satislar tablosunun tüm satırlarını siler.
psql -d kitapci -c "TRUNCATE satislar"
#? Yedekten yalnızca satislar tablosunun verisini geri yükler; tablonun kendisi yerinde olduğu için --data-only yeter.
pg_restore -d kitapci --data-only -t satislar /srv/yedek/kitapci.dump
#? satislar'ın satır sayısını gösterir.
psql -d kitapci -c "SELECT count(*) AS satis FROM satislar"

# @example yeni-sunucu error
# Yedeği yeni bir sunucuya taşımak.
#? İkinci bir küme oluşturur.
initdb -D /srv/yeni/data > /dev/null 2>&1
#? İkinci kümeyi 5433 portunda başlatır; -o seçenekleri sunucuya iletir.
pg_ctl -D /srv/yeni/data -o "-p 5433" -l /srv/yeni/sunucu.log start > /dev/null
#? Yeni sunucuda boş bir kitapci veritabanı oluşturur.
createdb -p 5433 kitapci
#? Yedeği yeni sunucuya geri yüklemeyi dener; yedekteki roller (sayfa_sahibi, kasiyer) bu sunucuda yok.
pg_restore -p 5433 -d kitapci /srv/yedek/kitapci.dump

# @example globals
#? pg_dumpall --globals-only ile rolleri ve tablespace'leri (kümeye ait nesneleri) bir SQL dosyasına yedekler.
pg_dumpall --globals-only -f /srv/yedek/roller.sql
#? Dosyadaki CREATE ROLE satırlarını gösterir.
grep '^CREATE ROLE' /srv/yedek/roller.sql
#? Rolleri yeni sunucuda oluşturur.
psql -p 5433 -q -f /srv/yedek/roller.sql
#? Yarım kalan geri yüklemenin veritabanını siler.
dropdb -p 5433 kitapci
#? Veritabanını boş olarak yeniden oluşturur.
createdb -p 5433 kitapci
#? Yedeği yeniden geri yükler; roller artık var.
pg_restore -p 5433 -d kitapci /srv/yedek/kitapci.dump
#? Yeni sunucudaki tabloları listeler.
psql -p 5433 -d kitapci -c "\dt"

# @example tek-islem error
#? Yeni sunucuda satislar tablosunu siler.
psql -p 5433 -d kitapci -q -c "DROP TABLE satislar"
#? Yedeği tek bir işlem içinde ve ilk hatada durarak geri yüklemeyi dener; kitaplar zaten var olduğu için hata alınır ve işlemin tamamı geri alınır.
pg_restore -p 5433 -d kitapci --single-transaction --exit-on-error /srv/yedek/kitapci.dump
#? Bir önceki komutun çıkış kodunu status değişkenine saklar.
status=$?
#? Tabloları listeler; satislar geri gelmemiştir.
psql -p 5433 -d kitapci -c "\dt"
#? Kutuyu saklanan çıkış koduyla bitirir; böylece kutunun sonucu asıl denenen komutun sonucudur.
exit $status

# @example paralel
#? Veritabanını dizin biçiminde (-Fd) ve 2 paralel işle (-j 2) yedekler.
pg_dump -d kitapci -Fd -j 2 -f /srv/yedek/kitapci.dir
#? Yedek dizinindeki dosyaları listeler: her tablo için bir dosya ve içindekiler listesi (toc.dat).
ls /srv/yedek/kitapci.dir
#? Boş bir kitapci_kopya veritabanı oluşturur.
createdb kitapci_kopya
#? Dizin yedeğini 2 paralel işle geri yükler.
pg_restore -d kitapci_kopya -j 2 /srv/yedek/kitapci.dir
#? Kopyadaki satislar'ın satır sayısını gösterir.
psql -d kitapci_kopya -c "SELECT count(*) AS satis FROM satislar"
