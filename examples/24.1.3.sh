# 24.1.3 Updating Planner Statistics: a bulk load after ANALYZE leaves the
# planner with stale column statistics (n_mod_since_analyze, bad estimate),
# ANALYZE fixes the estimate, per-column statistics target changes the size of
# pg_stats, and autovacuum analyzes partitions but never the partitioned parent.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/market/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/market/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz, her adımı elle yaparız.
echo "autovacuum = off" >> /srv/market/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/market/veri -l /srv/market/veri.log start > /dev/null
#? market veritabanını oluşturur.
psql -q -c "CREATE DATABASE market"
#? satislar tablosunu oluşturur ve sebze kategorisinde 10.000 satır ekler.
psql -d market -q -c "CREATE TABLE satislar (id int PRIMARY KEY, kategori text, urun_kodu int, tutar numeric)" -c "INSERT INTO satislar SELECT g, 'sebze', g, 25 FROM generate_series(1, 10000) g"
#? ANALYZE ile istatistikleri toplar ve pg_stat_user_tables'tan satır sayısını, son ANALYZE'dan beri değişen satır sayısını ve ANALYZE yapılıp yapılmadığını gösterir.
psql -d market -c "ANALYZE satislar" -c "SELECT n_live_tup, n_mod_since_analyze, last_analyze IS NOT NULL AS analiz_var FROM pg_stat_user_tables WHERE relname = 'satislar'"

# @example bayat
#? meyve kategorisinde 20.000 satır daha ekler; istatistikler artık eskidir.
psql -d market -c "INSERT INTO satislar SELECT g, 'meyve', g, 40 FROM generate_series(10001, 30000) g"
#? Canlı satır sayısını ve son ANALYZE'dan beri değişen satır sayısını gösterir.
psql -d market -c "SELECT n_live_tup, n_mod_since_analyze FROM pg_stat_user_tables WHERE relname = 'satislar'"
#? meyve satırlarını arayan sorgunun gerçek planını gösterir: planlayıcının tahmini satır sayısını (rows) gerçekle karşılaştır.
psql -d market -c "EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT * FROM satislar WHERE kategori = 'meyve'"

# @example analyze
#? İstatistikleri yeniden toplar.
psql -d market -c "ANALYZE satislar"
#? meyve satırlarını arayan sorgunun gerçek planını gösterir: planlayıcının tahmini satır sayısını (rows) gerçekle karşılaştır.
psql -d market -c "EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT * FROM satislar WHERE kategori = 'meyve'"
#? Son ANALYZE'dan beri değişen satır sayısını ve ANALYZE'ın kaç kez çalıştığını gösterir.
psql -d market -c "SELECT n_mod_since_analyze, analyze_count FROM pg_stat_user_tables WHERE relname = 'satislar'"

# @example hedef
#? Kolon başına toplanacak istatistik miktarının varsayılanını gösterir.
psql -d market -c "SHOW default_statistics_target"
#? pg_stats'tan urun_kodu kolonunun histogramında kaç sınır değeri olduğunu gösterir.
psql -d market -c "SELECT attname, array_length(histogram_bounds, 1) AS sinir FROM pg_stats WHERE tablename = 'satislar' AND attname = 'urun_kodu'"
#? urun_kodu kolonunun istatistik hedefini 500'e çıkarır ve yalnızca bu kolon için ANALYZE çalıştırır.
psql -d market -c "ALTER TABLE satislar ALTER COLUMN urun_kodu SET STATISTICS 500" -c "ANALYZE satislar (urun_kodu)"
#? pg_stats'tan urun_kodu kolonunun histogramında kaç sınır değeri olduğunu gösterir.
psql -d market -c "SELECT attname, array_length(histogram_bounds, 1) AS sinir FROM pg_stats WHERE tablename = 'satislar' AND attname = 'urun_kodu'"

# @example bolumlu
#? Şubeye göre bölümlenmiş siparisler tablosunu ve iki bölümünü oluşturur.
psql -d market -q -c "CREATE TABLE siparisler (id int, sube text, tutar numeric) PARTITION BY LIST (sube)" -c "CREATE TABLE siparisler_izmir PARTITION OF siparisler FOR VALUES IN ('İzmir')" -c "CREATE TABLE siparisler_bursa PARTITION OF siparisler FOR VALUES IN ('Bursa')"
#? İki şubeye eşit dağılan 20.000 satır ekler.
psql -d market -c "INSERT INTO siparisler SELECT g, CASE WHEN g % 2 = 0 THEN 'İzmir' ELSE 'Bursa' END, 10 FROM generate_series(1, 20000) g"
#? autovacuum'u açar, kontrol aralığını 1 saniye yapar ve ayarları yeniden yükletir.
psql -q -c "ALTER SYSTEM SET autovacuum = on" -c "ALTER SYSTEM SET autovacuum_naptime = '1s'" -c "SELECT pg_reload_conf()" > /dev/null
#? İki bölüm de otomatik ANALYZE görene kadar saniyede bir kontrol ederek bekler.
until [ "$(psql -d market -Atc "SELECT count(*) FROM pg_stat_user_tables WHERE relname LIKE 'siparisler_%' AND last_autoanalyze IS NOT NULL")" = 2 ]; do sleep 1; done
#? siparisler ile bölümlerinin türünü (relkind: p bölümlü üst tablo, r tablo) ve otomatik ANALYZE görüp görmediklerini gösterir.
psql -d market -c "SELECT c.relname, c.relkind, s.last_autoanalyze IS NOT NULL AS otomatik_analiz FROM pg_class c LEFT JOIN pg_stat_all_tables s ON s.relid = c.oid WHERE c.relname LIKE 'siparisler%' ORDER BY 1"
#? Üst tablonun pg_stats'ta istatistiği olup olmadığını sayar; autovacuum bölümlü üst tabloları analiz etmez.
psql -d market -c "SELECT count(*) AS ust_tablo_istatistigi FROM pg_stats WHERE tablename = 'siparisler'"

# @example elle
#? Üst tabloya elle ANALYZE çalıştırır.
psql -d market -c "ANALYZE siparisler"
#? Üst tablonun pg_stats'taki istatistiklerini yeniden sayar.
psql -d market -c "SELECT count(*) AS ust_tablo_istatistigi FROM pg_stats WHERE tablename = 'siparisler'"
#? Üst tablonun tahmini satır sayısını (reltuples) gösterir.
psql -d market -c "SELECT reltuples FROM pg_class WHERE relname = 'siparisler'"
