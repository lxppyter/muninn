# 23.2.2 Managing Collations: the collations initdb put in pg_collation,
# the standard collations side by side, libc names with and without the
# encoding suffix, ICU names, creating collations (ICU, copying, a libc
# locale the OS does not have, ICU name canonicalization), a
# nondeterministic case-insensitive collation used for a unique e-mail
# column, and what it cannot do.

# @example kur
LANG=en_US.UTF-8 initdb -D /srv/patili/veri > /dev/null 2>&1
pg_ctl -D /srv/patili/veri -l /srv/patili/veri.log start > /dev/null
psql -q -c "CREATE DATABASE patili"
psql -d patili -c "SELECT collprovider, count(*) FROM pg_collation GROUP BY 1 ORDER BY 1"

# @example standart
psql -d patili -c "SELECT collname, collprovider, collencoding, collisdeterministic FROM pg_collation WHERE collname IN ('default', 'C', 'POSIX', 'ucs_basic', 'pg_c_utf8', 'pg_unicode_fast', 'unicode') ORDER BY oid"

# @example siralama
for c in C ucs_basic pg_c_utf8 unicode en_US; do
  psql -d patili -Atc "SELECT rpad('$c', 10) || string_agg(ad, ' ' ORDER BY ad COLLATE \"$c\") FROM (VALUES ('b'), ('B'), ('a'), ('ç'), ('_x'), ('Z')) AS v(ad)"
done

# @example onceden
psql -d patili -c "SELECT collname, collprovider, collcollate, colllocale FROM pg_collation WHERE collname LIKE 'en_US%' OR collname LIKE 'tr%' ORDER BY 1"

# @example olustur
psql -d patili -c "CREATE COLLATION turkce (provider = icu, locale = 'tr-TR')" -c "CREATE COLLATION ingilizce FROM \"en_US\"" -c "CREATE COLLATION turkce2 (provider = icu, locale = 'tr_TR.utf8')"
psql -d patili -c '\dO'

# @example libc-yok error
psql -d patili -c "CREATE COLLATION almanca (provider = libc, locale = 'de_DE')"
exit 1

# @example duyarsiz error
psql -d patili -q -c "CREATE COLLATION harf_duyarsiz (provider = icu, locale = 'und-u-ks-level2', deterministic = false)" \
  -c "CREATE TABLE sahipler (ad text, eposta text COLLATE harf_duyarsiz UNIQUE)" \
  -c "INSERT INTO sahipler VALUES ('Ayşe', 'Ayse.Kaya@Patili.com')"
psql -d patili -c "SELECT ad, eposta FROM sahipler WHERE eposta = 'ayse.kaya@patili.com'"
psql -d patili -c "INSERT INTO sahipler VALUES ('Ayşe K.', 'AYSE.KAYA@PATILI.COM')"
exit 1

# @example sinirlar error
psql -d patili -c "SELECT eposta LIKE 'ayse%' AS like_ FROM sahipler"
psql -d patili -c "SELECT eposta ~ '^ayse' AS regex FROM sahipler"
exit 1
