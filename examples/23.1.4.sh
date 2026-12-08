# 23.1.4 Locale Providers: one cluster with four databases, one per
# provider and locale: libc en_US.UTF-8, ICU tr-TR, builtin C.UTF-8 and
# builtin PG_UNICODE_FAST. Turkish dotted and dotless i, the German sharp
# s (simple vs full case mapping), sort order, and the provider and
# version recorded in pg_database.

# @example kur
LANG=en_US.UTF-8 initdb -D /srv/otel/veri > /dev/null 2>&1
pg_ctl -D /srv/otel/veri -l /srv/otel/veri.log start > /dev/null
psql -q -c "CREATE DATABASE otel_libc LOCALE_PROVIDER libc LOCALE 'en_US.UTF-8' TEMPLATE template0" \
  -c "CREATE DATABASE otel_icu LOCALE_PROVIDER icu ICU_LOCALE 'tr-TR' LOCALE 'en_US.UTF-8' TEMPLATE template0" \
  -c "CREATE DATABASE otel_c_utf8 LOCALE_PROVIDER builtin BUILTIN_LOCALE 'C.UTF-8' LOCALE 'en_US.UTF-8' TEMPLATE template0" \
  -c "CREATE DATABASE otel_unicode LOCALE_PROVIDER builtin BUILTIN_LOCALE 'PG_UNICODE_FAST' LOCALE 'en_US.UTF-8' TEMPLATE template0"
psql -c "SELECT datname, datlocprovider, datlocale, datcollate, datctype FROM pg_database WHERE datname LIKE 'otel%' ORDER BY 1"

# @example turkce
for db in otel_libc otel_icu otel_c_utf8 otel_unicode; do
  psql -d $db -Atc "SELECT rpad(current_database(), 13) || upper('ılık iğne') || ' | ' || lower('IŞIK İNCİ') || ' | ' || initcap('ılgaz ırmak')"
done

# @example almanca
for db in otel_libc otel_icu otel_c_utf8 otel_unicode; do
  psql -d $db -Atc "SELECT rpad(current_database(), 13) || upper('Straße') || ' | ' || length(upper('Straße'))"
done

# @example siralama
for db in otel_libc otel_icu otel_c_utf8 otel_unicode; do
  psql -d $db -Atc "SELECT rpad(current_database(), 13) || string_agg(ad, ', ' ORDER BY ad) FROM (VALUES ('Işık'), ('İnci'), ('ılgaz'), ('Irmak'), ('Çınar'), ('Cem'), ('Öykü'), ('Zehra'), ('Ömer')) AS m(ad)"
done

# @example surum
psql -c "SELECT datname, datlocprovider, datcollversion IS NOT NULL AS surum_kayitli FROM pg_database WHERE datname LIKE 'otel%' ORDER BY 1"
psql -d otel_icu -c "SELECT pg_database_collation_actual_version(oid) = datcollversion AS ayni FROM pg_database WHERE datname = 'otel_icu'"
