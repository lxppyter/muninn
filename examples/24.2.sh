# 24.2 Routine Reindexing: a B-tree index keeps its size after most rows are
# deleted (VACUUM cannot free pages that still hold a few entries), pgstattuple
# shows the low leaf density, REINDEX rebuilds it compactly, REINDEX
# CONCURRENTLY does the same without blocking writes, and a canceled
# REINDEX CONCURRENTLY leaves an invalid _ccnew index behind.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/patili/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/patili/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz, her adımı elle yaparız.
echo "autovacuum = off" >> /srv/patili/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/patili/veri -l /srv/patili/veri.log start > /dev/null
#? patili veritabanını oluşturur.
psql -q -c "CREATE DATABASE patili"
#? pgstattuple eklentisini kurar, muayeneler tablosunu oluşturur, 200.000 satır ekler ve hayvan_id'ye bir indeks oluşturur.
psql -d patili -q -c "CREATE EXTENSION pgstattuple" -c "CREATE TABLE muayeneler (id int PRIMARY KEY, hayvan_id int, notlar text)" -c "INSERT INTO muayeneler SELECT g, g % 5000, 'kontrol' FROM generate_series(1, 200000) g" -c "CREATE INDEX muayeneler_hayvan_idx ON muayeneler (hayvan_id)"
#? pgstatindex ile birincil anahtar indeksinin boyutunu ve yaprak sayfalarının ortalama doluluğunu gösterir.
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_pkey')) AS boyut, round(avg_leaf_density) AS doluluk FROM pgstatindex('muayeneler_pkey')"

# @example sisme
#? Satırların onda dokuzunu siler ve VACUUM çalıştırır.
psql -d patili -c "DELETE FROM muayeneler WHERE id % 10 <> 0" -c "VACUUM muayeneler"
#? Kalan satırları sayar.
psql -d patili -c "SELECT count(*) FROM muayeneler"
#? pgstatindex ile birincil anahtar indeksinin boyutunu ve yaprak sayfalarının ortalama doluluğunu gösterir. İndeks küçülmez, sayfaları seyrekleşir.
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_pkey')) AS boyut, round(avg_leaf_density) AS doluluk FROM pgstatindex('muayeneler_pkey')"

# @example reindex
#? Birincil anahtar indeksini baştan oluşturur.
psql -d patili -c "REINDEX INDEX muayeneler_pkey"
#? pgstatindex ile birincil anahtar indeksinin boyutunu ve yaprak sayfalarının ortalama doluluğunu gösterir.
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_pkey')) AS boyut, round(avg_leaf_density) AS doluluk FROM pgstatindex('muayeneler_pkey')"

# @example kilit error
#? Arka planda bir işlem içinde REINDEX çalıştırır ve 4 saniye bekler; REINDEX, işlem bitene kadar kilidini tutar.
psql -d patili -c "BEGIN" -c "REINDEX INDEX muayeneler_hayvan_idx" -c "SELECT pg_sleep(4)" -c "ROLLBACK" > /srv/patili/reindex.txt 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? lock_timeout'u 1 saniye yapıp tabloyu okumayı dener; REINDEX'in kilidi yüzünden bekler ve zaman aşımına uğrar.
psql -d patili -c "SET lock_timeout = '1s'" -c "SELECT count(*) FROM muayeneler WHERE id = 10"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example concurrently
#? İndeksin REINDEX'ten önceki boyutunu gösterir.
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_hayvan_idx')) AS once"
#? İndeksi CONCURRENTLY ile baştan oluşturur: tablo okunup yazılmaya devam ederken yeni bir kopya oluşturulur, sonra eskisiyle değiştirilir.
psql -d patili -c "REINDEX INDEX CONCURRENTLY muayeneler_hayvan_idx"
#? İndeksin REINDEX'ten sonraki boyutunu gösterir.
psql -d patili -c "SELECT pg_size_pretty(pg_relation_size('muayeneler_hayvan_idx')) AS sonra"

# @example yarim error
#? Arka planda bir işlem açar, tabloyu okur ve 4 saniye bekler.
psql -d patili -c "BEGIN" -c "SELECT count(*) FROM muayeneler" -c "SELECT pg_sleep(4)" -c "COMMIT" > /srv/patili/uzun.txt 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? statement_timeout'u 2 saniye yapıp REINDEX CONCURRENTLY dener; açık işlemi beklerken zaman aşımına uğrar. sed değişen işlem numarasını … yapar.
psql -d patili -c "SET statement_timeout = '2s'" -c "REINDEX INDEX CONCURRENTLY muayeneler_hayvan_idx" 2>&1 | sed -E "s#transaction [0-9]+/[0-9]+#transaction …#"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Tablonun indekslerini ve geçerli olup olmadıklarını (indisvalid) listeler. Yarım kalan REINDEX geçersiz bir _ccnew indeksi bırakır.
psql -d patili -c "SELECT c.relname, i.indisvalid FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid WHERE i.indrelid = 'muayeneler'::regclass ORDER BY 1"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example temizle
#? Yarım kalan geçersiz indeksi CONCURRENTLY ile siler.
psql -d patili -c "DROP INDEX CONCURRENTLY muayeneler_hayvan_idx_ccnew"
#? Tablonun indekslerini ve geçerli olup olmadıklarını (indisvalid) listeler.
psql -d patili -c "SELECT c.relname, i.indisvalid FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid WHERE i.indrelid = 'muayeneler'::regclass ORDER BY 1"
