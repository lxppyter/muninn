# psql 3: output formats and the query buffer. Otel: rooms and reservations.
# \x, \pset, \g with options, \gx, \gdesc, \g and \o to files, \p and \r, \watch,
# \timing, \echo. Timestamps and timings are masked so the output is repeatable.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/otel/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/otel/data -l /srv/otel/sunucu.log -w start > /dev/null
#? otel veritabanını oluşturur.
createdb otel
#? SQL satırına kadar olan komutları otel veritabanında çalıştırır.
psql -q -d otel -v ON_ERROR_STOP=1 <<'SQL'
CREATE TABLE odalar (no int PRIMARY KEY, tip text, kat int, fiyat numeric(8,2), manzara text);
INSERT INTO odalar VALUES
  (101, 'tek', 1, 1800, NULL), (102, 'çift', 1, 2600, 'bahçe'),
  (201, 'suit', 2, 5200, 'deniz'), (202, 'çift', 2, 2900, 'deniz');
SQL

# @example genis
#? Varsayılan, hizalı çıktı; NULL değer boş görünür.
psql -d otel -c "SELECT * FROM odalar WHERE kat = 2 OR manzara IS NULL ORDER BY no"
#? Aynı sorgu genişletilmiş (expanded) çıktıyla: her kolon ayrı satırda.
psql -d otel -x -c "SELECT * FROM odalar WHERE no = 201"

# @example pset
#? P satırına kadar olan psql komutlarını sırayla çalıştırır.
psql -d otel <<'P'
\pset null '(yok)'
\pset border 2
\pset linestyle unicode
\C 'Birinci kat'
SELECT no, tip, manzara FROM odalar WHERE kat = 1 ORDER BY no;
P

# @example g-secenek
#? P satırına kadar olan psql komutlarını sırayla çalıştırır.
psql -d otel <<'P'
SELECT no, fiyat FROM odalar WHERE tip = 'çift' ORDER BY no \g (format=csv)
SELECT no, fiyat FROM odalar WHERE tip = 'çift' ORDER BY no;
SELECT * FROM odalar WHERE no = 102 \gx
SELECT no, fiyat * 1.2 AS kdvli, now() AS zaman FROM odalar \gdesc
P

# @example g-dosya
#? P satırına kadar olan psql komutlarını sırayla çalıştırır.
psql -d otel <<'P'
SELECT no, fiyat FROM odalar ORDER BY no \g /srv/otel/fiyatlar.txt
\o /srv/otel/rapor.txt
SELECT count(*) AS oda FROM odalar;
\echo bu satır ekrana yazılır
\qecho bu satır rapora yazılır
\o
SELECT 'çıktı yeniden ekranda' AS durum;
P
#? İki dosyanın içeriğini gösterir.
cat /srv/otel/fiyatlar.txt /srv/otel/rapor.txt

# @example tampon
#? P satırına kadar olan psql komutlarını sırayla çalıştırır.
psql -d otel <<'P'
SELECT tip, count(*)
FROM odalar
\p
GROUP BY tip ORDER BY tip
\p
\g
\r
\p
P

# @example watch
#? P satırına kadar olan psql komutlarını çalıştırır; sed, başlıktaki saati maskeler.
psql -d otel <<'P' | sed -E 's/[A-Z][a-z]{2} [A-Z][a-z]{2} +[0-9]+ [0-9:]+ [0-9]{4}/<saat>/'
\pset title 'Deniz manzaralı odalar'
SELECT count(*) FROM odalar WHERE manzara = 'deniz' \watch i=0.2 c=3
P

# @example timing
#? P satırına kadar olan psql komutlarını çalıştırır; sed, süreleri maskeler.
psql -d otel <<'P' | sed -E 's/Time: [0-9.]+ ms/Time: <süre> ms/'
\timing on
SELECT pg_sleep(0.1);
P
