# 66.2 TOAST: what happens to large values.
# Dergi: a magazine stores article texts and scanned page images.

# @example kur
initdb -D /srv/dergi > /dev/null 2>&1
cat >> /srv/dergi/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
CONF
pg_ctl -D /srv/dergi -l /srv/dergi.log -w start > /dev/null
psql -qc "CREATE TABLE makale (id int PRIMARY KEY, baslik text, metin text, okunma int DEFAULT 0)"
#? Sıkıştırılamayan rastgele metin üretmek için bir yardımcı.
psql -qc "CREATE FUNCTION rastgele(n int) RETURNS text LANGUAGE sql AS \$\$ SELECT string_agg(md5(g::text || n), '') FROM generate_series(1, n / 32) g \$\$"
psql -Atc "SELECT 'TOAST tablosu: ' || reltoastrelid::regclass FROM pg_class WHERE relname = 'makale'" | sed -E 's/pg_toast_[0-9]+/pg_toast_<oid>/'

# @example uc-deger
#? Üç makale: kısa metin, 100 kB tekrar eden (sıkışır) metin, 100 kB rastgele metin.
psql -qc "INSERT INTO makale (id, baslik, metin) VALUES (1, 'kısa', 'Kısa bir haber.'), (2, 'tekrar', repeat('dergi ', 17000)), (3, 'rastgele', rastgele(100000))"
psql -c "SELECT id, baslik, length(metin) AS karakter, pg_column_size(metin) AS saklanan_bayt, pg_column_compression(metin) AS sikistirma FROM makale ORDER BY id"
psql -c "SHOW default_toast_compression"

# @example parca
#? Rastgele metin satırın dışına, TOAST tablosuna parçalar hâlinde gitti.
t=$(psql -Atc "SELECT reltoastrelid::regclass FROM pg_class WHERE relname = 'makale'")
psql -c "SELECT count(DISTINCT chunk_id) AS deger, count(*) AS parca, max(length(chunk_data)) AS en_buyuk_parca FROM $t"
psql -Atc "SELECT 'ana tablo: ' || pg_relation_size('makale') / 8192 || ' sayfa, TOAST: ' || pg_relation_size(reltoastrelid) / 8192 || ' sayfa' FROM pg_class WHERE relname = 'makale'"

# @example update
#? Okunma sayısını güncellemek: TOAST'taki büyük değer kopyalanmaz, TOAST tablosu büyümez.
boyut() { psql -Atc "SELECT pg_relation_size(reltoastrelid) / 8192 FROM pg_class WHERE relname = 'makale'"; }
echo "başta TOAST: $(boyut) sayfa"
psql -qc "UPDATE makale SET okunma = okunma + 1 WHERE id = 3"
echo "okunma güncellenince: $(boyut) sayfa"
#? Metni değiştirmek değeri yeniden yazar: eski sürüm VACUUM'a kadar yerinde, yeni parçalar eklenir.
psql -qc "UPDATE makale SET metin = metin || '.' WHERE id = 3"
echo "metin güncellenince: $(boyut) sayfa"

# @example storage
#? SET STORAGE EXTERNAL: sıkıştırma yok, yalnızca satır dışına taşıma.
psql -qc "CREATE TABLE makale2 (id int, metin text)" -c "ALTER TABLE makale2 ALTER COLUMN metin SET STORAGE EXTERNAL" -c "INSERT INTO makale2 VALUES (2, repeat('dergi ', 17000))"
psql -c "SELECT 'EXTENDED' AS strateji, pg_column_size(metin) AS saklanan_bayt FROM makale WHERE id = 2 UNION ALL SELECT 'EXTERNAL', pg_column_size(metin) FROM makale2"
psql -c "SELECT attname, attstorage FROM pg_attribute WHERE attrelid = 'makale2'::regclass AND attnum > 0 ORDER BY attnum"
