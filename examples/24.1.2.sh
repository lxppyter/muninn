# 24.1.2 Recovering Disk Space: an UPDATE of every row doubles the table
# (dead tuples in pg_stat_user_tables), VACUUM makes the space reusable but
# does not shrink the file, the next UPDATE reuses it, VACUUM truncating empty
# pages at the end, VACUUM FULL shrinking the file under an ACCESS EXCLUSIVE
# lock, and an open transaction keeping dead rows (dead but not yet removable).

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kargo/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kargo/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz, her adımı elle yaparız.
echo "autovacuum = off" >> /srv/kargo/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/veri -l /srv/kargo/veri.log start > /dev/null
#? kargo veritabanını oluşturur.
psql -q -c "CREATE DATABASE kargo"
#? gonderiler tablosunu oluşturur ve 100.000 satır ekler.
psql -d kargo -q -c "CREATE TABLE gonderiler (id int PRIMARY KEY, il text, durum text, agirlik numeric)" -c "INSERT INTO gonderiler SELECT g, 'İzmir', 'yolda', 2.5 FROM generate_series(1, 100000) g"
#? Tabloya VACUUM çalıştırır ve boyutunu gösterir.
psql -d kargo -c "VACUUM gonderiler" -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo"

# @example olu
#? Tüm satırları günceller; her UPDATE satırın yeni bir sürümünü yazar, eskisi ölü satır olarak kalır.
psql -d kargo -c "UPDATE gonderiler SET durum = 'dağıtımda'"
#? Tablonun boyutunu ve pg_stat_user_tables'tan canlı (n_live_tup) ve ölü (n_dead_tup) satır sayılarını gösterir.
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo" -c "SELECT n_live_tup, n_dead_tup FROM pg_stat_user_tables WHERE relname = 'gonderiler'"

# @example vacuum
#? VACUUM (VERBOSE) çalıştırır ve ayrıntılı raporundan yalnızca satırlarla (tuples) ilgili ilk satırı gösterir.
psql -d kargo -c "VACUUM (VERBOSE) gonderiler" 2>&1 | grep -m 1 -o 'tuples: .*'
#? Tablonun boyutunu ve pg_stat_user_tables'tan canlı (n_live_tup) ve ölü (n_dead_tup) satır sayılarını gösterir.
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo" -c "SELECT n_live_tup, n_dead_tup FROM pg_stat_user_tables WHERE relname = 'gonderiler'"

# @example yeniden
#? Tüm satırları yeniden günceller; yeni sürümler VACUUM'un boşalttığı yerlere yazılır.
psql -d kargo -c "UPDATE gonderiler SET durum = 'teslim'"
#? Tablonun diskte kapladığı alanı gösterir.
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo"

# @example kesme
# VACUUM, tablonun sonundaki boş sayfaları diske geri verebilir.
#? Önce VACUUM çalıştırır, sonra id'si 50.000'den büyük satırları siler ve VACUUM (VERBOSE) çalıştırır; grep yalnızca DELETE ve tablonun kısaltıldığını (truncated) söyleyen satırları gösterir.
psql -d kargo -c "VACUUM gonderiler" -c "DELETE FROM gonderiler WHERE id > 50000" -c "VACUUM (VERBOSE) gonderiler" 2>&1 | grep -E 'DELETE|truncated'
#? Tablonun diskte kapladığı alanı gösterir.
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS tablo"

# @example kilit error
#? Arka planda bir işlem açar, tabloyu okur ve 4 saniye bekler; okuma, tablo üzerinde bir kilit tutar.
psql -d kargo -c "BEGIN" -c "SELECT count(*) FROM gonderiler" -c "SELECT pg_sleep(4)" -c "COMMIT" > /srv/kargo/rapor.txt 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? lock_timeout'u 1 saniye yapıp VACUUM FULL'u dener; VACUUM FULL tablonun tamamına özel kilit ister ve açık işlemin kilidini 1 saniyeden fazla bekleyemez.
psql -d kargo -c "SET lock_timeout = '1s'" -c "VACUUM FULL gonderiler"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example full
#? İlk 25.000 satırı günceller ve VACUUM çalıştırır; tablonun içinde boş yerler kalır.
psql -d kargo -c "UPDATE gonderiler SET durum = 'arşiv' WHERE id <= 25000" -c "VACUUM gonderiler" > /dev/null
#? Tablonun VACUUM FULL'dan önceki boyutunu gösterir.
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS once"
#? VACUUM FULL tabloyu yeni bir dosyaya sıkıştırarak yazar ve boş yerleri diske geri verir.
psql -d kargo -c "VACUUM FULL gonderiler"
#? Tablonun VACUUM FULL'dan sonraki boyutunu gösterir.
psql -d kargo -c "SELECT pg_size_pretty(pg_relation_size('gonderiler')) AS sonra"

# @example engel
# Açık bir snapshot, VACUUM'un ölü satırları temizlemesini engeller.
#? Arka planda REPEATABLE READ bir işlem açar, tabloyu okur ve 6 saniye bekler; işlem boyunca aynı snapshot'ı tutar.
psql -d kargo -c "BEGIN ISOLATION LEVEL REPEATABLE READ" -c "SELECT count(*) FROM gonderiler" -c "SELECT pg_sleep(6)" -c "COMMIT" > /srv/kargo/uzun.txt 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? Tüm satırları günceller.
psql -d kargo -c "UPDATE gonderiler SET agirlik = 3"
#? VACUUM (VERBOSE) çalıştırır ve ayrıntılı raporundan yalnızca satırlarla (tuples) ilgili ilk satırı gösterir. Uzun işlem hâlâ eski satırları görebildiği için bu satırlar silinemez.
psql -d kargo -c "VACUUM (VERBOSE) gonderiler" 2>&1 | grep -m 1 -o 'tuples: .*'
#? pg_stat_activity'den uzun işlemin durumunu ve bir snapshot tutup tutmadığını (backend_xmin) gösterir.
psql -Atc "SELECT 'en eski snapshot: ' || state || ', ' || (backend_xmin IS NOT NULL) FROM pg_stat_activity WHERE query LIKE '%pg_sleep(6)%' AND pid <> pg_backend_pid()"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? VACUUM (VERBOSE) çalıştırır ve ayrıntılı raporundan yalnızca satırlarla (tuples) ilgili ilk satırı gösterir. Uzun işlem bittiği için ölü satırlar artık temizlenir.
psql -d kargo -c "VACUUM (VERBOSE) gonderiler" 2>&1 | grep -m 1 -o 'tuples: .*'
