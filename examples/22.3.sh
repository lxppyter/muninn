# 22.3 Template Databases: what template1 passes on, a custom template for
# every branch, IS_TEMPLATE and ALLOW_CONNECTIONS, the "being accessed by other
# users" error, and rebuilding template1 from template0.

# @example kur
initdb -D /srv/foto/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/foto/data/postgresql.conf
pg_ctl -D /srv/foto/data -l /srv/foto/sunucu.log start > /dev/null
psql -q -c "CREATE USER yonetici CREATEDB"
echo hazır

# @example template1
psql -q -d template1 -c "CREATE EXTENSION pg_trgm" \
  -c "CREATE TABLE deneme (not_metni text)"
psql -q -c "CREATE DATABASE stok"
for db in postgres stok; do
  psql -d $db -Atc "SELECT current_database() || ': pg_trgm ' ||
    CASE WHEN EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_trgm') THEN 'var' ELSE 'yok' END ||
    ', deneme tablosu ' || CASE WHEN to_regclass('public.deneme') IS NULL THEN 'yok' ELSE 'var' END"
done

# @example yeniden
psql <<'SQL'
ALTER DATABASE template1 IS_TEMPLATE false;
DROP DATABASE template1;
CREATE DATABASE template1 TEMPLATE template0 IS_TEMPLATE true;
SQL
psql -q -c "CREATE DATABASE stok2"
psql -d stok2 -Atc "SELECT current_database() || ': deneme tablosu ' || CASE WHEN to_regclass('public.deneme') IS NULL THEN 'yok' ELSE 'var' END"

# @example sablon error
psql -q -c "CREATE DATABASE sablon_studyo"
psql -q -d sablon_studyo <<'SQL'
CREATE TABLE cekimler (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, musteri text, tarih date);
CREATE TABLE paketler (ad text PRIMARY KEY, fiyat numeric);
INSERT INTO paketler VALUES ('vesikalık', 250), ('düğün', 18000), ('ürün', 3500);
SQL
psql -U yonetici -d postgres -c "CREATE DATABASE sube_kadikoy TEMPLATE sablon_studyo"

# @example is-template
psql -q -c "ALTER DATABASE sablon_studyo IS_TEMPLATE true"
psql -U yonetici -d postgres -c "CREATE DATABASE sube_kadikoy TEMPLATE sablon_studyo"
psql -d sube_kadikoy -c "SELECT ad, fiyat FROM paketler ORDER BY fiyat"

# @example baglanti error
psql -d sablon_studyo -c "SELECT pg_sleep(9)" > /dev/null &
sleep 1
psql -c "CREATE DATABASE sube_besiktas TEMPLATE sablon_studyo"
status=$?
wait
exit $status

# @example allow-connections
psql -q -c "ALTER DATABASE sablon_studyo ALLOW_CONNECTIONS false"
psql -d sablon_studyo -c "SELECT 1"
psql -c "CREATE DATABASE sube_besiktas TEMPLATE sablon_studyo"
psql -c "SELECT datname, datistemplate, datallowconn FROM pg_database WHERE datname LIKE 'template%' OR datname LIKE 'sablon%' ORDER BY datname"

# @example sil error
psql -c "DROP DATABASE sablon_studyo"
