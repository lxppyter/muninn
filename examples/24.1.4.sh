# 24.1.4 Updating the Visibility Map: a freshly loaded table has no
# all-visible pages, so an index-only scan still visits the heap (Heap Fetches);
# VACUUM sets the bits and heap fetches drop to zero; an UPDATE clears the bit
# of the pages it touches; the next VACUUM skips all-visible pages; VACUUM
# FREEZE marks pages all-frozen. pg_visibility shows the map.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/sayfa/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/sayfa/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz, her adımı elle yaparız.
echo "autovacuum = off" >> /srv/sayfa/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/sayfa/veri -l /srv/sayfa/veri.log start > /dev/null
#? sayfa veritabanını oluşturur.
psql -q -c "CREATE DATABASE sayfa"
#? pg_visibility eklentisini kurar, kitaplar tablosunu oluşturur, 100.000 satır ekler ve istatistik toplar.
psql -d sayfa -q -c "CREATE EXTENSION pg_visibility" -c "CREATE TABLE kitaplar (id int PRIMARY KEY, baslik text, stok int)" -c "INSERT INTO kitaplar SELECT g, 'Kitap ' || g, 5 FROM generate_series(1, 100000) g" -c "ANALYZE kitaplar"
#? Tablonun sayfa sayısını ve pg_visibility_map_summary ile tablonun kaç sayfasının tümüyle görünür (all_visible) ve tümüyle dondurulmuş (all_frozen) olduğunu gösterir.
psql -d sayfa -c "SELECT pg_relation_size('kitaplar') / 8192 AS sayfa, all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"

# @example once
#? Sıralı ve bitmap taramayı kapatıp yalnızca indeksten okunabilecek bir sorgunun gerçek planını gösterir; Heap Fetches, tabloya gidilen satır sayısıdır.
psql -d sayfa -c "SET enable_seqscan = off" -c "SET enable_bitmapscan = off" -c "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM kitaplar WHERE id <= 20000"
#? pg_visibility_map_summary ile tablonun kaç sayfasının tümüyle görünür (all_visible) ve tümüyle dondurulmuş (all_frozen) olduğunu gösterir.
psql -d sayfa -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"
#? Aynı planın yalnızca Heap Fetches satırını gösterir.
psql -d sayfa -c "SET enable_seqscan = off" -c "SET enable_bitmapscan = off" -c "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM kitaplar WHERE id <= 20000" | grep "Heap Fetches"

# @example vacuum
#? VACUUM çalıştırır; VACUUM görünürlük haritasını (visibility map) da günceller. Ardından haritanın özetini gösterir.
psql -d sayfa -c "VACUUM kitaplar" -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"
#? Sıralı ve bitmap taramayı kapatıp yalnızca indeksten okunabilecek bir sorgunun gerçek planını gösterir; Heap Fetches, tabloya gidilen satır sayısıdır.
psql -d sayfa -c "SET enable_seqscan = off" -c "SET enable_bitmapscan = off" -c "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM kitaplar WHERE id <= 20000"

# @example guncelle
#? İlk 3.000 satırı günceller; değişen sayfalar artık tümüyle görünür sayılmaz.
psql -d sayfa -c "UPDATE kitaplar SET stok = stok - 1 WHERE id <= 3000"
#? pg_visibility_map_summary ile tablonun kaç sayfasının tümüyle görünür (all_visible) ve tümüyle dondurulmuş (all_frozen) olduğunu gösterir.
psql -d sayfa -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"
#? Sıralı ve bitmap taramayı kapatıp yalnızca indeksten okunabilecek bir sorgunun gerçek planını gösterir; Heap Fetches, tabloya gidilen satır sayısıdır.
psql -d sayfa -c "SET enable_seqscan = off" -c "SET enable_bitmapscan = off" -c "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM kitaplar WHERE id <= 20000"

# @example atlama
#? VACUUM (VERBOSE) çalıştırır ve raporundan sayfalarla ilgili satırı gösterir; görünürlük haritasında işaretli sayfalar atlanır.
psql -d sayfa -c "VACUUM (VERBOSE) kitaplar" 2>&1 | grep -m 1 -o 'pages: .*'
#? pg_visibility_map_summary ile tablonun kaç sayfasının tümüyle görünür (all_visible) ve tümüyle dondurulmuş (all_frozen) olduğunu gösterir.
psql -d sayfa -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"

# @example freeze
#? VACUUM (FREEZE, VERBOSE) tüm satırları dondurur ve raporundan sayfalarla ilgili satırı gösterir.
psql -d sayfa -c "VACUUM (FREEZE, VERBOSE) kitaplar" 2>&1 | grep -m 1 -o 'pages: .*'
#? pg_visibility_map_summary ile tablonun kaç sayfasının tümüyle görünür (all_visible) ve tümüyle dondurulmuş (all_frozen) olduğunu gösterir.
psql -d sayfa -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"
