# 27.3 Viewing Locks: pg_locks for one session, a lock queue where an
# ALTER TABLE waits behind an open transaction and a plain SELECT waits
# behind the ALTER TABLE, the blocking tree with pg_blocking_pids, the
# log_lock_waits message, and PostgreSQL 19's pg_stat_lock counting waits
# longer than deadlock_timeout. PIDs in log lines are masked.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/otel/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/otel/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/otel/veri -l /srv/otel/veri.log start > /dev/null
#? otel veritabanını oluşturur.
psql -q -c "CREATE DATABASE otel"
#? odalar tablosunu oluşturur ve 20 oda ekler.
psql -d otel -q -c "CREATE TABLE odalar (no int PRIMARY KEY, durum text)" -c "INSERT INTO odalar SELECT g, 'boş' FROM generate_series(101, 120) g"
#? deadlock_timeout ve log_lock_waits'in değerlerini gösterir.
psql -c "SHOW deadlock_timeout" -c "SHOW log_lock_waits"
#? Bir işlem içinde bir satır okur ve pg_locks'tan bu oturumun tuttuğu kilitleri gösterir.
psql -d otel -c "BEGIN" -c "SELECT * FROM odalar WHERE no = 101" -c "SELECT locktype, relation::regclass AS nesne, mode, granted FROM pg_locks WHERE pid = pg_backend_pid() ORDER BY 1, 2" -c "COMMIT"

# @example kuyruk
#? pg_stat_reset_shared('lock') ile pg_stat_lock sayaçlarını sıfırlar.
psql -q -c "SELECT pg_stat_reset_shared('lock')" > /dev/null
# Dört oturum sırayla aynı tabloya gelir; kilit kuyruğu oluşur.
#? Bir oturumu arka planda açar: uygulama adı resepsiyon olan, 101 numaralı odayı güncelleyen ve birkaç saniye sonra COMMIT gönderir. Parantez içindeki komutların çıktısı sırayla psql'e girdi olur, sleep işlemi açık tutar.
(echo "BEGIN; UPDATE odalar SET durum = 'dolu' WHERE no = 101;"; sleep 5; echo "COMMIT;") | PGAPPNAME=resepsiyon psql -d otel -q > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? temizlik uygulamasıyla aynı odayı güncellemeye çalışır; resepsiyon'un satır kilidini bekler.
PGAPPNAME=temizlik psql -d otel -c "UPDATE odalar SET durum = 'temizleniyor' WHERE no = 101" > /dev/null 2>&1 &
#? Kabuğu yarım saniye bekletir; oturumların sırayla kuyruğa girmesini sağlar.
sleep 0.5
#? gelistirici uygulamasıyla tabloya kolon eklemeye çalışır; ALTER TABLE tablonun tamamına özel kilit ister ve açık işlemleri bekler.
PGAPPNAME=gelistirici psql -d otel -c "ALTER TABLE odalar ADD COLUMN notlar text" > /dev/null 2>&1 &
#? Kabuğu yarım saniye bekletir; oturumların sırayla kuyruğa girmesini sağlar.
sleep 0.5
#? rapor uygulamasıyla tabloyu saymaya çalışır; basit bir okuma bile kuyrukta ALTER TABLE'ın arkasında bekler.
PGAPPNAME=rapor psql -d otel -c "SELECT count(*) FROM odalar" > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? pg_locks'tan verilmemiş (granted = f) kilitleri, bekleyen uygulamayla birlikte gösterir.
psql -d otel -c "SELECT a.application_name, l.locktype, l.mode, l.granted FROM pg_locks l JOIN pg_stat_activity a USING (pid) WHERE NOT l.granted ORDER BY a.application_name"
#? pg_blocking_pids ile her bekleyeni engelleyen oturumları gösterir.
psql -d otel -c "SELECT a.application_name AS bekleyen, string_agg(b.application_name, ', ' ORDER BY b.application_name) AS engelleyenler FROM pg_stat_activity a JOIN pg_stat_activity b ON b.pid = ANY (pg_blocking_pids(a.pid)) WHERE a.datname = 'otel' GROUP BY 1 ORDER BY 1"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait

# @example log
#? Sunucu logundaki ilk üç kilit bekleme satırını gösterir; log_lock_waits açık olduğu için deadlock_timeout'tan uzun beklemeler loglanır. sed değişen numaraları … yapar.
grep -m 3 'still waiting for' /srv/otel/veri.log | sed -E 's/process [0-9]+/process …/; s/transaction [0-9]+/transaction …/; s/relation [0-9]+ of database [0-9]+/relation … of database …/; s/ after [0-9.]+ ms/ after … ms/'

# @example pg-stat-lock
#? pg_stat_lock'tan kilit türüne göre bekleme sayısını ve toplam bekleme süresinin 1 saniyeyi geçip geçmediğini gösterir.
psql -c "SELECT locktype, waits, wait_time > 1000 AS bir_saniyeden_uzun FROM pg_stat_lock WHERE waits > 0 ORDER BY locktype"
