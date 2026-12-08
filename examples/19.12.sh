# 19.12 Lock Management: a daily-partitioned shipments table that outgrows
# a small shared lock table.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için trust, yani parolasız giriş; TCP/IP bağlantıları için scram-sha-256. Çıktısı ve hataları gizlenir.
initdb -D /srv/kargo/data --auth-local=trust --auth-host=scram-sha-256 > /dev/null 2>&1
#? AYAR satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır, bağlantı sınırını 5, max_locks_per_transaction'ı 10 yapar ve paralel sorguyu kapatır. Paylaşılan kilit tablosu bu iki değere göre küçük kalır.
cat >> /srv/kargo/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
max_connections = 5
max_locks_per_transaction = 10
max_parallel_workers_per_gather = 0
AYAR
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start > /dev/null
#? Güne göre bölümlenmiş gonderiler tablosunu oluşturur. format() her gün için bir CREATE TABLE komutu üretir, \gexec de bu komutları tek tek çalıştırır.
psql -q <<'SQL'
CREATE TABLE gonderiler (gun date NOT NULL, id bigint NOT NULL, sube int NOT NULL) PARTITION BY RANGE (gun);
SELECT format('CREATE TABLE gonderiler_%s PARTITION OF gonderiler FOR VALUES FROM (%L) TO (%L)',
              to_char(d, 'YYYYMMDD'), d::date, d::date + 1)
FROM generate_series(date '2026-01-01', date '2026-04-10', '1 day') AS d
\gexec
SQL
#? gonderiler tablosunun kaç bölümü (partition) olduğunu sayar.
psql -Atc "SELECT count(*) || ' bölüm' FROM pg_inherits WHERE inhparent = 'gonderiler'::regclass"

# @example kilitler
#? Bir işlem içinde tüm tabloyu sayar, sonra bu oturumun tuttuğu kilitleri fastpath (hızlı yol) olup olmamasına göre sayar.
psql -q <<'SQL'
BEGIN;
SELECT count(*) AS gonderi FROM gonderiler;
SELECT fastpath AS hizli_yol, count(*) AS kilit FROM pg_locks WHERE pid = pg_backend_pid() GROUP BY 1 ORDER BY 1;
COMMIT;
SQL

# @example buyut
#? Aynı yöntemle 2027 sonuna kadar her gün için bir bölüm daha oluşturur.
psql -q <<'SQL'
SELECT format('CREATE TABLE gonderiler_%s PARTITION OF gonderiler FOR VALUES FROM (%L) TO (%L)',
              to_char(d, 'YYYYMMDD'), d::date, d::date + 1)
FROM generate_series(date '2026-04-11', date '2027-12-31', '1 day') AS d
\gexec
SQL
#? gonderiler tablosunun kaç bölümü (partition) olduğunu sayar.
psql -Atc "SELECT count(*) || ' bölüm' FROM pg_inherits WHERE inhparent = 'gonderiler'::regclass"

# @example hata error
#? Tüm bölümleri tek sorguda sayar; her bölüm bir kilit ister ve paylaşılan kilit tablosu yetmez.
psql -c "SELECT count(*) FROM gonderiler"

# @example budama
#? Yalnızca tek bir günü sayar; planlayıcı diğer bölümleri budadığı için az kilit alınır.
psql -c "SELECT count(*) FROM gonderiler WHERE gun = '2027-12-07'"

# @example duzelt
#? max_locks_per_transaction'ı 128'e çıkarır; bu ayar yeniden başlatma ister.
psql -q -c "ALTER SYSTEM SET max_locks_per_transaction = 128"
#? Sunucuyu yeniden başlatır.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log restart > /dev/null
#? Tüm bölümleri yeniden sayar; kilit tablosu artık yeterlidir.
psql -c "SELECT count(*) FROM gonderiler"
