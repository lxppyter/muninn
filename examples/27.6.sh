# 27.6 Monitoring Disk Usage: a table with a TOAST table and indexes,
# relpages before and after VACUUM, the file on disk found with
# pg_relation_filepath, the catalog queries from the docs for TOAST and
# index sizes and the largest relations, the size functions, and oid2name.
# The cluster is new for each run, so OIDs and file names are stable.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kuyum/veri > /dev/null 2>&1
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kuyum/veri -l /srv/kuyum/veri.log start > /dev/null
#? kuyum veritabanını oluşturur.
psql -q -c "CREATE DATABASE kuyum"
#? urunler tablosunu oluşturur, aciklama kolonunu sıkıştırmasız TOAST'ta saklanacak şekilde (STORAGE EXTERNAL) ayarlar, ad kolonuna indeks ekler ve uzun açıklamalı 5.000 satır ekler.
psql -d kuyum -q -c "CREATE TABLE urunler (id int PRIMARY KEY, ad text, aciklama text)" -c "ALTER TABLE urunler ALTER COLUMN aciklama SET STORAGE EXTERNAL" -c "CREATE INDEX urunler_ad_idx ON urunler (ad)" -c "INSERT INTO urunler SELECT g, 'bilezik ' || g, repeat('altın ', 600) FROM generate_series(1, 5000) g"
#? Tablonun veri dosyasının yolunu ve pg_class'taki sayfa sayısını (relpages) gösterir; relpages henüz güncellenmemiştir.
psql -d kuyum -c "SELECT pg_relation_filepath(oid), relpages FROM pg_class WHERE relname = 'urunler'"
#? VACUUM ANALYZE çalıştırır; relpages güncellenir.
psql -d kuyum -q -c "VACUUM ANALYZE urunler"
#? Yolu ve sayfa sayısını yeniden gösterir.
psql -d kuyum -c "SELECT pg_relation_filepath(oid), relpages FROM pg_class WHERE relname = 'urunler'"

# @example dosya
#? Kabuğun çalışma dizinini veri dizini yapar; pg_relation_filepath yolu bu dizine göre verir.
cd /srv/kuyum/veri
#? Tablonun dosya yolunu DOSYA değişkenine saklar.
DOSYA=$(psql -d kuyum -Atc "SELECT pg_relation_filepath('urunler')")
#? Dosyanın boyutunu ve adını gösterir.
ls -l "$DOSYA" | awk '{print $5, $9}'
#? Dosya boyutunu 8192'ye (sayfa boyutu) bölerek sayfa sayısını yazar.
echo "$(( $(stat -c %s "$DOSYA") / 8192 )) sayfa"

# @example toast
#? Tablonun TOAST tablosunun ve TOAST indeksinin sayfa sayılarını gösterir; uzun açıklamalar oradadır.
psql -d kuyum -c "SELECT relname, relpages, pg_relation_size(oid) / 8192 AS dosyadaki_sayfa FROM pg_class, (SELECT reltoastrelid FROM pg_class WHERE relname = 'urunler') AS ss WHERE oid = ss.reltoastrelid OR oid = (SELECT indexrelid FROM pg_index WHERE indrelid = ss.reltoastrelid) ORDER BY relname"

# @example indeksler
#? Tablonun indekslerinin sayfa sayılarını gösterir.
psql -d kuyum -c "SELECT c2.relname, c2.relpages FROM pg_class c, pg_class c2, pg_index i WHERE c.relname = 'urunler' AND c.oid = i.indrelid AND c2.oid = i.indexrelid ORDER BY c2.relname"

# @example en-buyuk
#? Veritabanındaki en büyük beş nesneyi sayfa sayısına göre gösterir.
psql -d kuyum -c "SELECT relname, relkind, relpages FROM pg_class ORDER BY relpages DESC LIMIT 5"

# @example fonksiyonlar
#? Boyut fonksiyonlarını karşılaştırır: yalnızca ana dosya, TOAST dahil tablo, indeksler ve hepsinin toplamı.
psql -d kuyum -c "SELECT pg_size_pretty(pg_relation_size('urunler')) AS ana_dosya, pg_size_pretty(pg_table_size('urunler')) AS tablo, pg_size_pretty(pg_indexes_size('urunler')) AS indeksler, pg_size_pretty(pg_total_relation_size('urunler')) AS toplam"
#? Toplamın tablo ile indekslerin toplamına eşit olduğunu gösterir.
psql -d kuyum -c "SELECT pg_total_relation_size('urunler') = pg_table_size('urunler') + pg_indexes_size('urunler') AS toplam_tutuyor"
#? kuyum veritabanının toplam boyutunu gösterir.
psql -d kuyum -c "SELECT datname, pg_size_pretty(pg_database_size(datname)) AS boyut FROM pg_database WHERE datname = 'kuyum'"

# @example oid2name
#? oid2name ile urunler tablosunun veri dosyasının adını (filenode) gösterir; dosya adından tabloyu bulmanın kabuktaki yoludur.
oid2name -d kuyum -t urunler
