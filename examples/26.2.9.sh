# 26.2.9 Read-Your-Writes Consistency: a standby that replays 5 seconds late
# (recovery_min_apply_delay) so the lag is repeatable, a write on the primary
# that the standby does not show yet, WAIT FOR LSN (new in PostgreSQL 19)
# waiting for the commit's LSN, TIMEOUT and NO_THROW, and the rules about
# snapshots and locks held before the wait.

# @example kur
#? Birincil sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/otel/birincil > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/otel/birincil/postgresql.conf
#? Birincil sunucuyu başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/otel/birincil -l /srv/otel/birincil.log start > /dev/null
#? otel veritabanını oluşturur.
psql -q -c "CREATE DATABASE otel"
#? rezervasyonlar tablosunu oluşturur.
psql -d otel -q -c "CREATE TABLE rezervasyonlar (id int PRIMARY KEY, misafir text, oda int)"
#? Birincilin fiziksel yedeğini alarak replikayı oluşturur. -R, replikanın birincile bağlanması için standby.signal dosyasını ve primary_conninfo ayarını yazar; -c fast hemen bir checkpoint ister.
pg_basebackup -D /srv/otel/replika -R -c fast
#? Replikanın postgresql.conf'una recovery_min_apply_delay = '5s' ekler; replika her değişikliği 5 saniye geç uygular.
echo "recovery_min_apply_delay = '5s'" >> /srv/otel/replika/postgresql.conf
#? Replikayı 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/otel/replika -o "-p 5433" -l /srv/otel/replika.log start -w > /dev/null
#? Replika WAL akışına (streaming) başlayana kadar bekler.
until [ "$(psql -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
#? Replikada uygulama gecikmesini gösterir.
psql -p 5433 -c "SHOW recovery_min_apply_delay"

# @example gormuyor
#? Birincile bir rezervasyon ekler.
psql -d otel -c "INSERT INTO rezervasyonlar VALUES (1, 'Elif Kaya', 204)"
#? Replikada hemen okur; değişiklik henüz uygulanmamıştır.
psql -p 5433 -d otel -c "SELECT * FROM rezervasyonlar"

# @example bekle
#? Birincile bir satır ekler ve pg_current_wal_insert_lsn() ile bu yazmanın WAL konumunu (LSN) LSN değişkenine saklar.
LSN=$(psql -d otel -Atq <<'SQL'
INSERT INTO rezervasyonlar VALUES (2, 'Can Demir', 310);
SELECT pg_current_wal_insert_lsn();
SQL
)
#? LSN'in saklandığını gösteren bir mesaj yazar.
echo "uygulama LSN'i sakladı"
#? Replikada WAIT FOR LSN ile bu konum uygulanana kadar bekler, sonra rezervasyonları okur. SQL tırnaksız olduğu için $LSN değişkeninin değeri yazılır.
psql -p 5433 -d otel <<SQL
WAIT FOR LSN '$LSN';
SELECT * FROM rezervasyonlar ORDER BY id;
SQL

# @example zaman-asimi error
#? Birincile bir satır ekler ve pg_current_wal_insert_lsn() ile bu yazmanın WAL konumunu (LSN) LSN değişkenine saklar.
LSN=$(psql -d otel -Atq <<'SQL'
INSERT INTO rezervasyonlar VALUES (3, 'Deniz Ak', 112);
SELECT pg_current_wal_insert_lsn();
SQL
)
#? Replikada en fazla 1 saniye bekler; konum bu sürede uygulanmadığı için hata verir. sed değişen LSN'leri X/XXXXXXXX yapar.
psql -p 5433 -d otel -c "WAIT FOR LSN '$LSN' WITH (TIMEOUT '1s')" 2>&1 | sed -E 's|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g'
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example no-throw
#? Birincile bir satır ekler ve pg_current_wal_insert_lsn() ile bu yazmanın WAL konumunu (LSN) LSN değişkenine saklar.
LSN=$(psql -d otel -Atq <<'SQL'
INSERT INTO rezervasyonlar VALUES (4, 'Ozan Er', 115);
SELECT pg_current_wal_insert_lsn();
SQL
)
#? NO_THROW ile 1 saniye bekler; hata yerine timeout durumunu döndürür.
psql -p 5433 -d otel -c "WAIT FOR LSN '$LSN' WITH (TIMEOUT '1s', NO_THROW)"
#? NO_THROW ile 10 saniyeye kadar bekler; konum uygulanınca success döndürür.
psql -p 5433 -d otel -c "WAIT FOR LSN '$LSN' WITH (TIMEOUT '10s', NO_THROW)"
#? Aynı komutu birincilde çalıştırır; birincil kurtarma modunda olmadığı için not in recovery döndürür.
psql -d otel -c "WAIT FOR LSN '$LSN' WITH (NO_THROW)"

# @example kilit error
#? Birincile bir satır ekler ve pg_current_wal_insert_lsn() ile bu yazmanın WAL konumunu (LSN) LSN değişkenine saklar.
LSN=$(psql -d otel -Atq <<'SQL'
INSERT INTO rezervasyonlar VALUES (5, 'Selin Uz', 401);
SELECT pg_current_wal_insert_lsn();
SQL
)
#? Replikada bir işlem açar, tabloyu okur, sonra WAIT FOR LSN dener. Tabloyu okuyan işlem kilit tuttuğu için beklemeye izin verilmez.
psql -p 5433 -d otel <<SQL
\set ON_ERROR_STOP on
BEGIN;
SELECT count(*) FROM rezervasyonlar;
WAIT FOR LSN '$LSN';
SQL
