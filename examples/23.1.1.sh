# 23.1.1 Locale Overview: initdb takes its locale from the environment
# (LANG), a single category can be overridden (--lc-messages), the values
# written to postgresql.conf, LC_ALL overriding LANG (locale C and the
# SQL_ASCII encoding), the per-database LC_COLLATE/LC_CTYPE in pg_database,
# CREATE DATABASE with a different locale needing template0, and which lc_*
# settings can be changed later.

# @example kur
export LANG=en_US.UTF-8
initdb -D /srv/kitap/veri --lc-messages=C 2>&1 | sed -n '/locale configuration/,/encoding has/p'
grep '^lc_' /srv/kitap/veri/postgresql.conf | sed 's/ *#.*//'
pg_ctl -D /srv/kitap/veri -l /srv/kitap/veri.log start > /dev/null

# @example lc-all
LANG=en_US.UTF-8 LC_ALL=C initdb -D /srv/kitap/deneme 2>&1 | grep -E 'locale "|encoding has'

# @example veritabani error
psql -c "SELECT datname, datlocprovider, datcollate, datctype, pg_encoding_to_char(encoding) AS encoding FROM pg_database ORDER BY 1"
psql -c "CREATE DATABASE katalog LOCALE 'C'"
exit 1

# @example template0
psql -q -c "CREATE DATABASE katalog LOCALE 'C' TEMPLATE template0"
psql -c "SELECT datname, datcollate, datctype FROM pg_database WHERE datname IN ('postgres', 'katalog') ORDER BY 1"

# @example ayarlar error
psql -c "SELECT name, setting, context FROM pg_settings WHERE name LIKE 'lc%' ORDER BY 1"
psql -c "SHOW lc_collate"
exit 1
