# 27.4 Progress Reporting: the pg_stat_progress_* views caught while each
# command is running. CREATE INDEX CONCURRENTLY waits behind an open
# transaction, a VACUUM is slowed down with cost-based delay, a COPY FROM
# STDIN pauses half way, a REPACK is reported as VACUUM FULL in the old
# pg_stat_progress_cluster view, and pg_basebackup is throttled with -r.
# Each example waits in an until loop for the row it wants to show, and
# prints comparisons instead of counters that differ between runs.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/asm/veri > /dev/null 2>&1
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/asm/veri -l /srv/asm/veri.log start > /dev/null
#? asm veritabanını oluşturur.
psql -q -c "CREATE DATABASE asm"
#? 1 milyon satırlık randevular tablosunu oluşturur ve VACUUM ANALYZE çalıştırır.
psql -d asm -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta_id int, notlar text)" -c "INSERT INTO randevular SELECT g, g % 1000, repeat('x', 50) FROM generate_series(1, 1000000) g" -c "VACUUM ANALYZE randevular"
#? Adı pg_stat_progress ile başlayan ilerleme görünümlerini listeler.
psql -c "SELECT viewname FROM pg_views WHERE viewname LIKE 'pg_stat_progress%' ORDER BY 1"

# @example indeks
#? Bir oturumu arka planda açar: uygulama adı kayit olan, bir satırı güncelleyen ve birkaç saniye sonra COMMIT gönderir. Parantez içindeki komutların çıktısı sırayla psql'e girdi olur, sleep işlemi açık tutar.
(echo "BEGIN; UPDATE randevular SET notlar = 'iptal' WHERE id = 1;"; sleep 3; echo "COMMIT;") | PGAPPNAME=kayit psql -d asm -q > /dev/null 2>&1 &
#? Kabuğu yarım saniye bekletir; işlemin başlamasına zaman tanır.
sleep 0.5
#? Arka planda CREATE INDEX CONCURRENTLY başlatır; açık işlemlerin bitmesini bekleyecektir.
psql -d asm -c "CREATE INDEX CONCURRENTLY randevular_hasta_idx ON randevular (hasta_id)" > /dev/null &
#? pg_stat_progress_create_index görünümünde aşama waiting ile başlayana kadar saniyenin onda biri aralıklarla bekler.
until psql -d asm -Atc "SELECT 1 FROM pg_stat_progress_create_index WHERE phase LIKE 'waiting%'" | grep -q 1; do sleep 0.1; done
#? İndeks oluşturmanın komutunu, aşamasını, beklenen ve biten işlem sayısını ve beklediği oturumun kayit olup olmadığını gösterir.
psql -d asm -c "SELECT command, phase, lockers_total, lockers_done, current_locker_pid = (SELECT pid FROM pg_stat_activity WHERE application_name = 'kayit') AS bekledigi_kayit FROM pg_stat_progress_create_index"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? psql'in \di meta-komutuyla oluşan indeksi gösterir; sed ve cut yalnızca adını ve türünü alır.
psql -d asm -c "\di randevular_hasta_idx" | sed -n '4p' | cut -d'|' -f2,4

# @example vakum
#? Satırların yarısını siler.
psql -d asm -q -c "DELETE FROM randevular WHERE id % 2 = 0"
#? PGOPTIONS ile vacuum'u çok yavaşlatan ayarlar verip arka planda VACUUM başlatır.
PGOPTIONS="-c vacuum_cost_delay=100 -c vacuum_cost_limit=1" psql -d asm -c "VACUUM randevular" > /dev/null 2>&1 &
#? pg_stat_progress_vacuum görünümünde taranan blok görünene kadar saniyenin onda biri aralıklarla bekler.
until psql -d asm -Atc "SELECT 1 FROM pg_stat_progress_vacuum WHERE heap_blks_scanned > 0" | grep -q 1; do sleep 0.1; done
#? VACUUM'un tablosunu, aşamasını, toplam blok sayısının tabloyla aynı olduğunu, sürdüğünü, kimin başlattığını ve modunu gösterir.
psql -d asm -c "SELECT relid::regclass AS tablo, phase, heap_blks_total = (SELECT relpages FROM pg_class WHERE relname = 'randevular') AS tum_tablo, heap_blks_scanned < heap_blks_total AS suruyor, started_by, mode FROM pg_stat_progress_vacuum"
#? Çalışan VACUUM'u pg_cancel_backend ile iptal eder.
psql -d asm -Atc "SELECT pg_cancel_backend(pid) FROM pg_stat_progress_vacuum" > /dev/null
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait

# @example copy
#? Arka planda COPY ... FROM STDIN ile 5.000 satır gönderir ve bitirmeden önce 3 saniye bekler; awk her sayıdan sekmeyle ayrılmış bir satır üretir.
(echo "COPY randevular FROM STDIN;"; seq 2000001 2005000 | awk '{print $1 "\t7\tyeni"}'; sleep 3; echo '\.') | psql -d asm -q &
#? pg_stat_progress_copy görünümünde işlenen satır görünene kadar saniyenin onda biri aralıklarla bekler.
until psql -d asm -Atc "SELECT 1 FROM pg_stat_progress_copy WHERE tuples_processed > 0" | grep -q 1; do sleep 0.1; done
#? COPY'nin tablosunu, komutunu, kaynak türünü, işlenen satır olup olmadığını ve toplam bayt bilgisini gösterir.
psql -d asm -c "SELECT relid::regclass AS tablo, command, type, tuples_processed > 0 AS satir_var, bytes_total FROM pg_stat_progress_copy"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Eklenen satırları sayar.
psql -d asm -Atc "SELECT count(*) FROM randevular WHERE id > 2000000"

# @example repack
#? Arka planda REPACK ile tabloyu yeniden yazar.
psql -d asm -c "REPACK randevular" > /dev/null &
#? pg_stat_progress_repack görünümünde bir satır görünene kadar bekler.
until psql -d asm -Atc "SELECT 1 FROM pg_stat_progress_repack" | grep -q 1; do sleep 0.05; done
#? İşi pg_stat_progress_repack'te ve eski pg_stat_progress_cluster görünümünde gösterir.
psql -d asm -c "SELECT relid::regclass AS tablo, command FROM pg_stat_progress_repack" -c "SELECT relid::regclass AS tablo, command FROM pg_stat_progress_cluster"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait

# @example yedek
#? Arka planda pg_basebackup başlatır; -r 32k aktarım hızını saniyede 32 kB ile sınırlar, böylece yedek uzun sürer.
pg_basebackup -D /srv/asm/yedek -X stream -r 32k &
#? pg_stat_progress_basebackup görünümünde aşama veri dosyalarının aktarımına gelene kadar saniyenin onda biri aralıklarla bekler.
until psql -Atc "SELECT 1 FROM pg_stat_progress_basebackup WHERE phase = 'streaming database files'" | grep -q 1; do sleep 0.1; done
#? Yedeğin aşamasını, toplam boyut tahmini olup olmadığını, sürdüğünü, tablespace sayısını ve yedek türünü gösterir.
psql -c "SELECT phase, backup_total > 0 AS tahmin_var, backup_streamed < backup_total AS suruyor, tablespaces_total, backup_type FROM pg_stat_progress_basebackup"
#? Arka plandaki pg_basebackup'ı (%1, ilk arka plan işi) durdurur.
kill %1
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
