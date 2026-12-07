# 22.2 Creating a Database: CREATE DATABASE and createdb, OWNER, locale and
# ICU (and why a different locale needs template0), STRATEGY.

# @example kur
initdb -D /srv/eczane/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/eczane/data/postgresql.conf
pg_ctl -D /srv/eczane/data -l /srv/eczane/sunucu.log start > /dev/null
psql -c "SELECT datname, pg_get_userbyid(datdba) AS sahibi, pg_encoding_to_char(encoding) AS encoding,
       datlocprovider AS saglayici, datcollate, datistemplate, datallowconn
FROM pg_database ORDER BY oid"

# @example olustur
psql -q -c "CREATE USER muhasebeci"
psql -c "CREATE DATABASE stok"
psql -c "CREATE DATABASE muhasebe OWNER muhasebeci"
psql -Atc "SELECT datname || ' sahibi: ' || pg_get_userbyid(datdba) FROM pg_database WHERE datname IN ('stok', 'muhasebe') ORDER BY datname"

# @example createdb
createdb --echo --owner=muhasebeci receteler

# @example yetki error
psql -U muhasebeci -d postgres -c "CREATE DATABASE kampanya"

# @example locale error
psql -c "CREATE DATABASE musteriler LOCALE_PROVIDER icu ICU_LOCALE 'tr-TR'"

# @example locale-template0
psql -c "CREATE DATABASE musteriler LOCALE_PROVIDER icu ICU_LOCALE 'tr-TR' TEMPLATE template0"
psql -Atc "SELECT datname || ': ' || datlocprovider::text || ', ' || coalesce(datlocale, datcollate) FROM pg_database WHERE datname IN ('stok', 'musteriler') ORDER BY datname"

# @example siralama
for db in stok musteriler; do
  psql -d $db -Atc "SELECT current_database() || ': ' || string_agg(ad, ', ' ORDER BY ad)
    FROM (VALUES ('Çınar'), ('Cem'), ('İpek'), ('Irmak'), ('Deniz')) AS t(ad)"
done

# @example strateji
psql -c "CREATE DATABASE arsiv STRATEGY file_copy"
grep -oE "checkpoint (starting|complete): [a-z ]+" /srv/eczane/sunucu.log | tail -n 2
