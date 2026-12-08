# 23.2.3 ICU Custom Collations: the docs' examples run on a real server
# (accent and case insensitive, upper first, numeric with ignored
# punctuation, comparison levels, tailoring rules) plus Turkish variants:
# where Turkish treats ş and ı as separate letters, level 1 and 2 give
# different answers than the language-neutral root collation.

# @example kur
LANG=en_US.UTF-8 initdb -D /srv/defter/veri > /dev/null 2>&1
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
psql -q -c "CREATE DATABASE defter"
psql -d defter -c "CREATE COLLATION ignore_accent_case (provider = icu, deterministic = false, locale = 'und-u-ks-level1')" \
  -c "CREATE COLLATION upper_first (provider = icu, locale = 'und-u-kf-upper')" \
  -c "CREATE COLLATION num_ignore_punct (provider = icu, deterministic = false, locale = 'und-u-ka-shifted-kn')"

# @example dokuman
psql -d defter -c "SELECT 'Å' = 'A' COLLATE ignore_accent_case AS aksan, 'z' = 'Z' COLLATE ignore_accent_case AS harf, 'B' < 'b' COLLATE upper_first AS buyuk_once, 'id-45' < 'id-123' COLLATE num_ignore_punct AS sayisal, 'w;x*y-z' = 'wxyz' COLLATE num_ignore_punct AS noktalama"

# @example fatura
psql -d defter -q -c "CREATE TABLE faturalar (no text)" -c "INSERT INTO faturalar VALUES ('FTR-9'), ('FTR-10'), ('FTR-100'), ('FTR-2'), ('ftr-11')"
psql -d defter -Atc "SELECT 'varsayılan: ' || string_agg(no, ', ' ORDER BY no) FROM faturalar" -c "SELECT 'sayısal:    ' || string_agg(no, ', ' ORDER BY no COLLATE num_ignore_punct) FROM faturalar"

# @example seviyeler
psql -d defter -q -c "CREATE COLLATION level3 (provider = icu, deterministic = false, locale = 'und-u-ka-shifted-ks-level3')" \
  -c "CREATE COLLATION level4 (provider = icu, deterministic = false, locale = 'und-u-ka-shifted-ks-level4')" \
  -c "CREATE COLLATION identic (provider = icu, deterministic = false, locale = 'und-u-ka-shifted-ks-identic')"
psql -d defter -c "SELECT 'ab' = U&'a\2063b' COLLATE level4 AS gorunmez_l4, 'ab' = U&'a\2063b' COLLATE identic AS gorunmez_identic, 'x-y' = 'x_y' COLLATE level3 AS noktalama_l3, 'x-y' = 'x_y' COLLATE level4 AS noktalama_l4"

# @example turkce
psql -d defter -q -c "CREATE COLLATION tr_l1 (provider = icu, deterministic = false, locale = 'tr-u-ks-level1')" \
  -c "CREATE COLLATION tr_l2 (provider = icu, deterministic = false, locale = 'tr-u-ks-level2')" \
  -c "CREATE COLLATION und_l1 (provider = icu, deterministic = false, locale = 'und-u-ks-level1')"
psql -d defter -c "SELECT 'IŞIK' = 'ışık' COLLATE tr_l2 AS tr_l2_harf, 'Şahin' = 'sahin' COLLATE tr_l1 AS tr_l1_s, 'Şahin' = 'sahin' COLLATE und_l1 AS und_l1_s, 'ışık' = 'isik' COLLATE tr_l1 AS tr_l1_i, 'ışık' = 'isik' COLLATE und_l1 AS und_l1_i"

# @example ayarlar
psql -d defter -Atc "SELECT 'varsayılan: ' || string_agg(x, ' ' ORDER BY x COLLATE \"en-x-icu\") FROM (VALUES ('b'), ('B'), ('α'), ('a'), ('A'), ('β')) v(x)" \
  -c "CREATE COLLATION latinlast (provider = icu, locale = 'en-u-kr-grek-latn')" \
  -c "CREATE COLLATION special (provider = icu, locale = 'en-u-kf-upper-kr-grek-latn')" \
  -c "SELECT 'latinlast:  ' || string_agg(x, ' ' ORDER BY x COLLATE latinlast) FROM (VALUES ('b'), ('B'), ('α'), ('a'), ('A'), ('β')) v(x)" \
  -c "SELECT 'special:    ' || string_agg(x, ' ' ORDER BY x COLLATE special) FROM (VALUES ('b'), ('B'), ('α'), ('a'), ('A'), ('β')) v(x)"

# @example kurallar
psql -d defter -q -c "CREATE COLLATION custom (provider = icu, locale = 'und', rules = '&V << w <<< W')"
psql -d defter -Atc "SELECT 'und:    ' || string_agg(x, ' ' ORDER BY x COLLATE \"und-x-icu\") FROM (VALUES ('wa'), ('vb'), ('va'), ('wb'), ('Wa')) v(x)" -c "SELECT 'custom: ' || string_agg(x, ' ' ORDER BY x COLLATE custom) FROM (VALUES ('wa'), ('vb'), ('va'), ('wb'), ('Wa')) v(x)"
psql -d defter -c '\dO custom'
