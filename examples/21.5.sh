# 21.5 Predefined Roles: pg_read_all_data and row level security, pg_monitor,
# pg_signal_backend and its superuser limit, pg_maintain.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/servis/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/servis/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/servis/data -l /srv/servis/sunucu.log start > /dev/null
#? atolye şemasında is_emirleri tablosunu oluşturup doldurur, beş kullanıcı oluşturur ve yalnızca usta'ya tabloyu okuma hakkı verir.
psql -q <<'SQL'
CREATE SCHEMA atolye;
CREATE TABLE atolye.is_emirleri (id int PRIMARY KEY, plaka text, sube text, tutar numeric);
INSERT INTO atolye.is_emirleri VALUES
  (1, '34 ABC 12', 'kadikoy', 4500), (2, '06 DEF 34', 'cankaya', 1200), (3, '34 GHI 56', 'kadikoy', 800);
CREATE USER rapor;
CREATE USER izleme;
CREATE USER sef;
CREATE USER bakimci;
CREATE USER usta;
GRANT SELECT ON atolye.is_emirleri TO usta;
GRANT USAGE ON SCHEMA atolye TO usta;
SQL
#? pg_ ile başlayan ön tanımlı rolleri listeler.
psql -Atc "SELECT string_agg(rolname, ', ' ORDER BY rolname) FROM pg_roles WHERE rolname LIKE 'pg\_%'"

# @example yetkisiz error
#? rapor olarak tabloyu okumayı dener; hiçbir hakkı yok.
psql -U rapor -d postgres -c "SELECT count(*) FROM atolye.is_emirleri"

# @example read-all
#? rapor'u pg_read_all_data rolüne üye yapar: tüm tablo, görünüm ve dizileri okuyabilir.
psql -q -c "GRANT pg_read_all_data TO rapor"
#? rapor olarak tabloyu okur; artık hakkı var.
psql -U rapor -d postgres -c "SELECT sube, sum(tutar) FROM atolye.is_emirleri GROUP BY sube ORDER BY sube"

# @example read-all-yazamaz error
#? rapor olarak tabloyu güncellemeyi dener; pg_read_all_data yalnızca okuma hakkı verir.
psql -U rapor -d postgres -c "UPDATE atolye.is_emirleri SET tutar = 0"

# @example rls
#? Tabloda satır düzeyi güvenliği (RLS) açar ve usta için yalnızca kadikoy şubesinin satırlarını gösteren bir politika ekler.
psql -q <<'SQL'
ALTER TABLE atolye.is_emirleri ENABLE ROW LEVEL SECURITY;
CREATE POLICY sube_kadikoy ON atolye.is_emirleri FOR SELECT TO usta USING (sube = 'kadikoy');
SQL
#? usta olarak satırları sayar; politika yalnızca kadikoy satırlarını gösterir.
psql -U usta -d postgres -Atc "SELECT 'usta: ' || count(*) || ' iş emri' FROM atolye.is_emirleri"
#? rapor olarak satırları sayar; pg_read_all_data RLS'yi atlamaz ve rapor için politika olmadığından hiç satır görmez.
psql -U rapor -d postgres -Atc "SELECT 'rapor: ' || count(*) || ' iş emri' FROM atolye.is_emirleri"
#? rapor'a satır düzeyi güvenliği atlama özelliği (BYPASSRLS) verir.
psql -q -c "ALTER ROLE rapor BYPASSRLS"
#? rapor olarak yeniden sayar; artık tüm satırları görür.
psql -U rapor -d postgres -Atc "SELECT 'rapor, BYPASSRLS ile: ' || count(*) || ' iş emri' FROM atolye.is_emirleri"

# @example monitor
#? usta ile 5 saniye süren bir oturumu arka planda açar.
psql -U usta -d postgres -c "SELECT pg_sleep(5)" > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? izleme olarak usta'nın oturumunu pg_stat_activity'de arar; başka kullanıcının sorgusunu göremez.
psql -U izleme -d postgres -c "SELECT usename, state, query FROM pg_stat_activity WHERE usename = 'usta'"
#? izleme'yi pg_monitor rolüne üye yapar.
psql -q -c "GRANT pg_monitor TO izleme"
#? Aynı sorguyu tekrarlar; artık usta'nın sorgusu da görünür.
psql -U izleme -d postgres -c "SELECT usename, state, query FROM pg_stat_activity WHERE usename = 'usta'"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait

# @example signal
#? sef'i pg_signal_backend rolüne üye yapar: başka oturumların sorgusunu iptal edebilir veya oturumu sonlandırabilir.
psql -q -c "GRANT pg_signal_backend TO sef"
#? usta ile 30 saniye süren bir oturumu arka planda açar; hata mesajı usta.err dosyasına yazılır.
psql -U usta -d postgres -c "SELECT pg_sleep(30)" > /dev/null 2> /srv/servis/usta.err &
#? Süper kullanıcı postgres ile 3 saniye süren bir oturumu arka planda açar.
psql -d postgres -c "SELECT pg_sleep(3)" > /dev/null &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? usta'nın oturumunun süreç numarasını (PID) USTA_PID değişkenine saklar.
USTA_PID=$(psql -Atc "SELECT pid FROM pg_stat_activity WHERE usename = 'usta' AND query LIKE 'SELECT pg_sleep%'")
#? postgres'in oturumunun süreç numarasını ADMIN_PID değişkenine saklar.
ADMIN_PID=$(psql -Atc "SELECT pid FROM pg_stat_activity WHERE usename = 'postgres' AND query = 'SELECT pg_sleep(3)'")
#? sef olarak usta'nın sorgusunu pg_cancel_backend ile iptal eder.
psql -U sef -d postgres -Atc "SELECT 'usta oturumu iptal: ' || pg_cancel_backend($USTA_PID)"
#? sef olarak süper kullanıcının sorgusunu iptal etmeyi dener; pg_signal_backend süper kullanıcı oturumlarına sinyal gönderemez.
psql -U sef -d postgres -c "SELECT pg_cancel_backend($ADMIN_PID)"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? usta'nın oturumunun aldığı iptal mesajını gösterir.
cat /srv/servis/usta.err

# @example maintain-yok
#? 1.000 satırlık parcalar tablosunu oluşturur.
psql -q -c "CREATE TABLE parcalar AS SELECT g AS id, 'parça ' || g AS ad FROM generate_series(1, 1000) g"
#? bakimci olarak tabloya VACUUM çalıştırmayı dener; yetkisi olmadığı için tablo bir uyarıyla atlanır.
psql -U bakimci -d postgres -c "VACUUM parcalar"

# @example maintain
#? bakimci'yi pg_maintain rolüne üye yapar: tüm tablolarda VACUUM, ANALYZE gibi bakım komutlarını çalıştırabilir.
psql -q -c "GRANT pg_maintain TO bakimci"
#? bakimci olarak VACUUM ve ANALYZE çalıştırır.
psql -U bakimci -d postgres -c "VACUUM (ANALYZE) parcalar"
#? pg_stat_user_tables'tan tablonun son VACUUM ve ANALYZE zamanlarının dolu olup olmadığını gösterir.
psql -Atc "SELECT 'son vacuum: ' || (last_vacuum IS NOT NULL) || ', son analyze: ' || (last_analyze IS NOT NULL) FROM pg_stat_user_tables WHERE relname = 'parcalar'"
