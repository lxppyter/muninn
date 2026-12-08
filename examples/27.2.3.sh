# 27.2.3 pg_stat_activity: backend types, three client sessions (idle in
# transaction, waiting on a lock, running pg_sleep) with application_name,
# state, wait_event_type/wait_event, the blocking pid, transaction age and
# backend_xmin, query_id with compute_query_id, and
# idle_in_transaction_session_timeout ending a forgotten transaction.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kargo/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kargo/veri/postgresql.conf
#? postgresql.conf'un sonuna compute_query_id = on ekler; her sorgu için bir query_id hesaplanır.
echo "compute_query_id = on" >> /srv/kargo/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/veri -l /srv/kargo/veri.log start > /dev/null
#? kargo veritabanını oluşturur.
psql -q -c "CREATE DATABASE kargo"
#? gonderiler tablosunu oluşturur ve bir satır ekler.
psql -d kargo -q -c "CREATE TABLE gonderiler (id int PRIMARY KEY, durum text)" -c "INSERT INTO gonderiler VALUES (1, 'yolda')"
#? pg_stat_activity'deki süreçleri türlerine (backend_type) göre sayar; listede yalnızca istemci oturumları yoktur.
psql -c "SELECT backend_type, count(*) FROM pg_stat_activity GROUP BY 1 ORDER BY 1"

# @example oturumlar
#? Bir oturumu arka planda açar: uygulama adı sube olan, bir işlem içinde gönderiyi güncelleyen ve birkaç saniye sonra COMMIT gönderir. Parantez içindeki komutların çıktısı sırayla psql'e girdi olur, sleep işlemi açık tutar.
(echo "BEGIN; UPDATE gonderiler SET durum = 'dağıtımda' WHERE id = 1;"; sleep 5; echo "COMMIT;") | PGAPPNAME=sube psql -d kargo > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? kurye uygulamasıyla aynı satırı güncellemeye çalışır; sube'nin kilidini bekler.
PGAPPNAME=kurye psql -d kargo -c "UPDATE gonderiler SET durum = 'teslim' WHERE id = 1" > /dev/null 2>&1 &
#? rapor uygulamasıyla 4 saniye uyuyan bir oturum açar.
PGAPPNAME=rapor psql -d kargo -c "SELECT pg_sleep(4)" > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? kargo'daki diğer oturumların uygulama adını, durumunu, neyi beklediğini ve son sorgusunu gösterir.
psql -d kargo -c "SELECT application_name, state, wait_event_type, wait_event, query FROM pg_stat_activity WHERE datname = 'kargo' AND pid <> pg_backend_pid() ORDER BY application_name"
#? pg_blocking_pids ile kimin kimi beklettiğini gösterir.
psql -d kargo -c "SELECT a.application_name AS bekleyen, b.application_name AS engelleyen FROM pg_stat_activity a JOIN pg_stat_activity b ON b.pid = ANY (pg_blocking_pids(a.pid)) WHERE a.datname = 'kargo'"
#? Her oturumun açık işlemi, işlem numarası (backend_xid), snapshot'ı (backend_xmin) ve query_id'si olup olmadığını gösterir.
psql -d kargo -c "SELECT application_name, xact_start IS NOT NULL AS islem_acik, backend_xid IS NOT NULL AS xid_var, backend_xmin IS NOT NULL AS xmin_var, query_id IS NOT NULL AS query_id_var FROM pg_stat_activity WHERE datname = 'kargo' AND pid <> pg_backend_pid() ORDER BY application_name"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait

# @example zaman-asimi error
#? idle_in_transaction_session_timeout'u 2 saniye yapan bir oturum açar: işlem başlatır, satırı okur, 4 saniye boşta bekler ve yeni bir sorgu gönderir. Boşta beklerken oturum sonlandırılır.
(echo "SET idle_in_transaction_session_timeout = '2s';"; echo "BEGIN;"; echo "SELECT durum FROM gonderiler WHERE id = 1;"; sleep 4; echo "SELECT 'hâlâ burada';") | psql -d kargo 2>&1
