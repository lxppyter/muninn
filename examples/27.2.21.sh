# 27.2.21 Table and index statistics: seq_scan vs idx_scan per table,
# idx_scan per index and an index that is never used, HOT updates
# (n_tup_hot_upd) vs updates of an indexed column, vacuum counts and times,
# and pg_statio_user_tables showing heap and index blocks read vs hit.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/patili/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/patili/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz ve sayaçları bozmaz.
echo "autovacuum = off" >> /srv/patili/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/patili/veri -l /srv/patili/veri.log start > /dev/null
#? patili veritabanını oluşturur.
psql -q -c "CREATE DATABASE patili"
#? Sayfalarında %10 boş yer bırakan (fillfactor = 90) hayvanlar tablosunu oluşturur, 50.000 satır ekler, iki indeks oluşturur ve VACUUM ANALYZE çalıştırır.
psql -d patili -q -c "CREATE TABLE hayvanlar (id int PRIMARY KEY, sahip_id int, tur text, renk text, kilo numeric) WITH (fillfactor = 90)" -c "INSERT INTO hayvanlar SELECT g, g % 5000, CASE WHEN g % 2 = 0 THEN 'kedi' ELSE 'köpek' END, 'kahverengi', 4 FROM generate_series(1, 50000) g" -c "CREATE INDEX hayvanlar_sahip_idx ON hayvanlar (sahip_id)" -c "CREATE INDEX hayvanlar_renk_idx ON hayvanlar (renk)" -c "VACUUM ANALYZE hayvanlar"
#? pg_stat_reset() ile bu veritabanının istatistik sayaçlarını sıfırlar.
psql -d patili -q -c "SELECT pg_stat_reset()" > /dev/null

# @example taramalar
#? Üç sorgu çalıştırır: birincil anahtarla bir satır, indeksli sahip_id ile bir sayım ve indekssiz tur ile bir sayım.
psql -d patili -c "SELECT tur FROM hayvanlar WHERE id = 42" -c "SELECT count(*) FROM hayvanlar WHERE sahip_id = 7" -c "SELECT count(*) FROM hayvanlar WHERE tur = 'kedi'" > /dev/null
#? Tablonun sıralı tarama ve indeks tarama sayılarını, okunan satırları ve son sıralı tarama zamanının dolu olup olmadığını gösterir.
psql -d patili -c "SELECT seq_scan, seq_tup_read, idx_scan, idx_tup_fetch, last_seq_scan IS NOT NULL AS son_tarama_var FROM pg_stat_user_tables WHERE relname = 'hayvanlar'"
#? Her indeksin kaç kez kullanıldığını, okunan girdileri ve boyutunu gösterir; hiç kullanılmayan indeks burada görünür.
psql -d patili -c "SELECT indexrelname, idx_scan, idx_tup_read, pg_size_pretty(pg_relation_size(indexrelid)) AS boyut FROM pg_stat_user_indexes WHERE relname = 'hayvanlar' ORDER BY indexrelname"

# @example hot
#? İndeksli olmayan kilo kolonunu 500 satırda günceller; yeni sürümler aynı sayfaya sığarsa HOT güncelleme olur.
psql -d patili -c "UPDATE hayvanlar SET kilo = kilo + 1 WHERE id % 100 = 0"
#? İndeksli sahip_id kolonunu 500 satırda günceller; indeksli kolon değiştiği için HOT olamaz.
psql -d patili -c "UPDATE hayvanlar SET sahip_id = sahip_id + 1 WHERE id % 100 = 50"
#? Toplam, HOT ve yeni sayfaya yazılan güncelleme sayılarını ve ölü satırları gösterir.
psql -d patili -c "SELECT n_tup_upd, n_tup_hot_upd, n_tup_newpage_upd, n_dead_tup FROM pg_stat_user_tables WHERE relname = 'hayvanlar'"

# @example vakum
#? Tabloya iki kez VACUUM çalıştırır.
psql -d patili -c "VACUUM hayvanlar" -c "VACUUM hayvanlar" > /dev/null
#? VACUUM sayısını, toplam süresinin dolu olup olmadığını ve kalan ölü satırları gösterir.
psql -d patili -c "SELECT vacuum_count, total_vacuum_time > 0 AS sure_var, n_dead_tup FROM pg_stat_user_tables WHERE relname = 'hayvanlar'"

# @example statio
#? Sunucuyu fast modda durdurup yeniden başlatır; paylaşılan bellek (shared_buffers) boşalır.
pg_ctl -D /srv/patili/veri restart -m fast -l /srv/patili/veri.log > /dev/null
#? pg_stat_reset() ile bu veritabanının istatistik sayaçlarını sıfırlar.
psql -d patili -q -c "SELECT pg_stat_reset()" > /dev/null
#? Aynı indeksli sorguyu iki kez çalıştırır.
psql -d patili -c "SELECT count(*) FROM hayvanlar WHERE sahip_id = 7" -c "SELECT count(*) FROM hayvanlar WHERE sahip_id = 7" > /dev/null
#? pg_statio_user_tables'tan tablo ve indeks bloklarının diskten okunan ve bellekte bulunan sayılarını gösterir.
psql -d patili -c "SELECT heap_blks_read, heap_blks_hit, idx_blks_read, idx_blks_hit FROM pg_statio_user_tables WHERE relname = 'hayvanlar'"
