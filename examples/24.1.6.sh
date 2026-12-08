# 24.1.6 The Autovacuum Daemon: the vacuum threshold (50 + 0.2 * reltuples)
# seen through PostgreSQL 19's pg_stat_autovacuum_scores (do_vacuum flips when
# dead tuples pass it), a per-table scale factor, autovacuum turned on and
# vacuuming/analyzing the tables by itself (log_autovacuum_min_duration = 0),
# and a slow autovacuum worker in pg_stat_activity and pg_stat_progress_vacuum
# being canceled.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/marti/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/marti/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz, her adımı elle yaparız.
echo "autovacuum = off" >> /srv/marti/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/marti/veri -l /srv/marti/veri.log start > /dev/null
#? marti veritabanını oluşturur.
psql -q -c "CREATE DATABASE marti"
#? rezervasyonlar tablosunu oluşturur, 10.000 satır ekler ve VACUUM ANALYZE çalıştırır.
psql -d marti -q -c "CREATE TABLE rezervasyonlar (id int PRIMARY KEY, oda int, durum text)" -c "INSERT INTO rezervasyonlar SELECT g, g % 120, 'onaylı' FROM generate_series(1, 10000) g" -c "VACUUM ANALYZE rezervasyonlar"
#? autovacuum'un ne sıklıkla bakacağını, kaç işçi çalıştıracağını, eşiklerini ve yavaşlatma ayarını gösterir.
psql -c "SELECT name, setting FROM pg_settings WHERE name IN ('autovacuum_naptime', 'autovacuum_max_workers', 'autovacuum_vacuum_threshold', 'autovacuum_vacuum_scale_factor', 'autovacuum_analyze_threshold', 'autovacuum_analyze_scale_factor', 'autovacuum_vacuum_insert_threshold', 'autovacuum_vacuum_cost_delay') ORDER BY name"

# @example esik-alti
#? 1.000 satırı günceller; 1.000 ölü satır oluşur.
psql -d marti -c "UPDATE rezervasyonlar SET durum = 'iptal' WHERE id <= 1000"
#? Tablodaki ölü satır sayısını gösterir.
psql -d marti -c "SELECT n_dead_tup FROM pg_stat_user_tables WHERE relname = 'rezervasyonlar'"
#? pg_stat_autovacuum_scores'tan rezervasyonlar tablosunun vacuum_score'unu gösterir: ölü satırların vakum eşiğine oranı. 1 ve üstü eşiğin geçildiği anlamına gelir.
psql -d marti -c "SELECT relname, round(vacuum_score::numeric, 2) AS vacuum_score FROM pg_stat_autovacuum_scores WHERE relname = 'rezervasyonlar'"

# @example esik-ustu
#? 1.500 satır daha günceller.
psql -d marti -c "UPDATE rezervasyonlar SET durum = 'iptal' WHERE id BETWEEN 1001 AND 2500"
#? Tablodaki ölü satır sayısını gösterir.
psql -d marti -c "SELECT n_dead_tup FROM pg_stat_user_tables WHERE relname = 'rezervasyonlar'"
#? pg_stat_autovacuum_scores'tan rezervasyonlar tablosunun vacuum_score'unu gösterir: ölü satırların vakum eşiğine oranı. 1 ve üstü eşiğin geçildiği anlamına gelir.
psql -d marti -c "SELECT relname, round(vacuum_score::numeric, 2) AS vacuum_score FROM pg_stat_autovacuum_scores WHERE relname = 'rezervasyonlar'"

# @example tablo
#? misafirler tablosunu oluşturur, 10.000 satır ekler ve VACUUM ANALYZE çalıştırır.
psql -d marti -q -c "CREATE TABLE misafirler (id int PRIMARY KEY, ad text, puan int)" -c "INSERT INTO misafirler SELECT g, 'Misafir ' || g, 0 FROM generate_series(1, 10000) g" -c "VACUUM ANALYZE misafirler"
#? 300 satırı günceller.
psql -d marti -c "UPDATE misafirler SET puan = 5 WHERE id <= 300"
#? pg_stat_autovacuum_scores'tan misafirler tablosunun vacuum_score'unu gösterir: ölü satırların vakum eşiğine oranı. 1 ve üstü eşiğin geçildiği anlamına gelir.
psql -d marti -c "SELECT relname, round(vacuum_score::numeric, 2) AS vacuum_score FROM pg_stat_autovacuum_scores WHERE relname = 'misafirler'"
#? Yalnızca bu tablo için autovacuum_vacuum_scale_factor'ü 0,01 yapar; eşik küçülür.
psql -d marti -c "ALTER TABLE misafirler SET (autovacuum_vacuum_scale_factor = 0.01)"
#? pg_stat_autovacuum_scores'tan misafirler tablosunun vacuum_score'unu gösterir: ölü satırların vakum eşiğine oranı. 1 ve üstü eşiğin geçildiği anlamına gelir.
psql -d marti -c "SELECT relname, round(vacuum_score::numeric, 2) AS vacuum_score FROM pg_stat_autovacuum_scores WHERE relname = 'misafirler'"

# @example calisir
#? autovacuum'u açar, kontrol aralığını 1 saniye yapar, her autovacuum çalışmasını loga yazdırır ve ayarları yeniden yükletir.
psql -q -c "ALTER SYSTEM SET autovacuum = on" -c "ALTER SYSTEM SET autovacuum_naptime = '1s'" -c "ALTER SYSTEM SET log_autovacuum_min_duration = 0" -c "SELECT pg_reload_conf()" > /dev/null
#? İki tablo da otomatik VACUUM ve ANALYZE görene kadar saniyede bir kontrol ederek bekler.
until [ "$(psql -d marti -Atc "SELECT count(*) FROM pg_stat_user_tables WHERE last_autovacuum IS NOT NULL AND last_autoanalyze IS NOT NULL")" = 2 ]; do sleep 1; done
#? Tabloların ölü satır sayısını ve autovacuum ile otomatik ANALYZE'ın kaç kez çalıştığını gösterir.
psql -d marti -c "SELECT relname, n_dead_tup, autovacuum_count, autoanalyze_count FROM pg_stat_user_tables ORDER BY relname"
#? Sunucu logunda rezervasyonlar için yazılan autovacuum satırını gösterir.
grep -m 1 -o 'automatic vacuum of table "marti.public.rezervasyonlar".*' /srv/marti/veri.log

# @example izleme
# Yavaşlatılmış bir autovacuum'u çalışırken yakalamak.
#? konaklamalar tablosunu çok yavaş çalışacak autovacuum ayarlarıyla oluşturur ve 100.000 satır ekler.
psql -d marti -q -c "CREATE TABLE konaklamalar (id int PRIMARY KEY, gece int) WITH (autovacuum_vacuum_cost_delay = 100, autovacuum_vacuum_cost_limit = 10)" -c "INSERT INTO konaklamalar SELECT g, 1 FROM generate_series(1, 100000) g"
#? Bir autovacuum işçisi bu tablo üzerinde çalışmaya başlayana kadar saniyede bir kontrol ederek bekler.
until [ "$(psql -d marti -Atc "SELECT count(*) FROM pg_stat_activity WHERE backend_type = 'autovacuum worker' AND query LIKE '%konaklamalar%'")" = 1 ]; do sleep 1; done
#? pg_stat_activity'den autovacuum işçisini ve ne yaptığını gösterir.
psql -d marti -c "SELECT backend_type, query FROM pg_stat_activity WHERE backend_type = 'autovacuum worker'"
#? pg_stat_progress_vacuum'dan çalışan vacuum'un hangi tabloda olduğunu ve tablonun kaç bloktan oluştuğunu gösterir.
psql -d marti -c "SELECT relid::regclass AS tablo, heap_blks_total FROM pg_stat_progress_vacuum"
#? autovacuum işçisinin işini pg_cancel_backend ile iptal eder.
psql -d marti -c "SELECT pg_cancel_backend(pid) FROM pg_stat_activity WHERE backend_type = 'autovacuum worker'"
#? İptal mesajı loga düşene kadar saniyede bir kontrol ederek bekler.
until grep -q 'canceling autovacuum task' /srv/marti/veri.log; do sleep 1; done
#? Logda iptal mesajını ve sonraki satırı gösterir; sed değişen blok numarasını … yapar.
grep -m 1 -A 1 "canceling autovacuum task" /srv/marti/veri.log | sed -E "s/block [0-9]+/block …/"
