# 23.1.2 Locale Behavior: the same customer names in two databases of one
# cluster, one en_US.UTF-8 and one C. Sort order, upper/lower/initcap,
# case-insensitive matching and regular expression character classes, and
# LIKE prefix searches that can use an ordinary index only in the C
# database; text_pattern_ops fixes that in the en_US database.

# @example kur
LANG=en_US.UTF-8 initdb -D /srv/kargo/veri > /dev/null 2>&1
pg_ctl -D /srv/kargo/veri -l /srv/kargo/veri.log start > /dev/null
psql -q -c "CREATE DATABASE kargo_en LOCALE 'en_US.UTF-8' TEMPLATE template0" -c "CREATE DATABASE kargo_c LOCALE 'C' TEMPLATE template0"
for db in kargo_en kargo_c; do
  psql -d $db -q -c "CREATE TABLE musteriler (ad text)" -c "INSERT INTO musteriler VALUES ('Cem'), ('Çelik'), ('cansu'), ('Zeynep'), ('Şahin'), ('Selin'), ('Ömer'), ('Oya'), ('_test')"
done
psql -c "SELECT datname, datcollate, datctype FROM pg_database WHERE datname LIKE 'kargo%' ORDER BY 1"

# @example siralama
for db in kargo_en kargo_c; do
  echo "$db: $(psql -d $db -Atc "SELECT string_agg(ad, ', ' ORDER BY ad) FROM musteriler")"
done

# @example harfler
for db in kargo_en kargo_c; do
  psql -d $db -c "SELECT current_database(), upper('çağrı öz'), lower('ÇAĞRI ÖZ'), initcap('çağrı şahin')"
done

# @example desen
for db in kargo_en kargo_c; do
  psql -d $db -c "SELECT current_database(), 'Çelik' ILIKE 'çelik' AS ilike, 'Çelik' ~ '^[[:alpha:]]+$' AS hepsi_harf, 'Çelik' ~* '^ç' AS regex_buyuk_kucuk"
done

# @example like-indeks
for db in kargo_en kargo_c; do
  psql -d $db -q -c "INSERT INTO musteriler SELECT 'Müşteri ' || g FROM generate_series(1, 100000) g" -c "CREATE INDEX musteriler_ad_idx ON musteriler (ad)" -c "VACUUM ANALYZE musteriler"
  echo "== $db"
  psql -d $db -Atc "EXPLAIN (COSTS OFF) SELECT * FROM musteriler WHERE ad LIKE 'Çel%'"
done

# @example pattern-ops
psql -d kargo_en -q -c "CREATE INDEX musteriler_ad_desen_idx ON musteriler (ad text_pattern_ops)" -c "VACUUM ANALYZE musteriler"
psql -d kargo_en -Atc "EXPLAIN (COSTS OFF) SELECT * FROM musteriler WHERE ad LIKE 'Çel%'"
psql -d kargo_en -Atc "EXPLAIN (COSTS OFF) SELECT * FROM musteriler WHERE ad < 'D'"
