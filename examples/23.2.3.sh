# 23.2.3 ICU Custom Collations: the docs' examples run on a real server
# (accent and case insensitive, upper first, numeric with ignored
# punctuation, comparison levels, tailoring rules) plus Turkish variants:
# where Turkish treats ş and ı as separate letters, level 1 and 2 give
# different answers than the language-neutral root collation.

# @example kur
#? LANG=en_US.UTF-8 ile yeni bir veritabanı kümesi oluşturur; initdb locale'i bu ortam değişkeninden alır. Çıktısı ve hataları gizlenir.
LANG=en_US.UTF-8 initdb -D /srv/defter/veri > /dev/null 2>&1
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
#? defter veritabanını oluşturur.
psql -q -c "CREATE DATABASE defter"
# Dokümandaki üç örnek collation.
#? Üç ICU collation'ı oluşturur: aksan ve büyük küçük harf duyarsız (ks-level1), önce büyük harf (kf-upper), sayıları sayı gibi sıralayan ve noktalamayı yok sayan (kn, ka-shifted).
psql -d defter -c "CREATE COLLATION ignore_accent_case (provider = icu, deterministic = false, locale = 'und-u-ks-level1')" \
  -c "CREATE COLLATION upper_first (provider = icu, locale = 'und-u-kf-upper')" \
  -c "CREATE COLLATION num_ignore_punct (provider = icu, deterministic = false, locale = 'und-u-ka-shifted-kn')"

# @example dokuman
#? Üç collation'ı dokümandaki karşılaştırmalarla dener.
psql -d defter -c "SELECT 'Å' = 'A' COLLATE ignore_accent_case AS aksan, 'z' = 'Z' COLLATE ignore_accent_case AS harf, 'B' < 'b' COLLATE upper_first AS buyuk_once, 'id-45' < 'id-123' COLLATE num_ignore_punct AS sayisal, 'w;x*y-z' = 'wxyz' COLLATE num_ignore_punct AS noktalama"

# @example fatura
#? faturalar tablosunu oluşturur ve beş fatura numarası ekler.
psql -d defter -q -c "CREATE TABLE faturalar (no text)" -c "INSERT INTO faturalar VALUES ('FTR-9'), ('FTR-10'), ('FTR-100'), ('FTR-2'), ('ftr-11')"
#? Fatura numaralarını önce varsayılan collation ile, sonra sayısal collation ile sıralar.
psql -d defter -Atc "SELECT 'varsayılan: ' || string_agg(no, ', ' ORDER BY no) FROM faturalar" -c "SELECT 'sayısal:    ' || string_agg(no, ', ' ORDER BY no COLLATE num_ignore_punct) FROM faturalar"

# @example seviyeler
#? Karşılaştırma seviyesi 3, 4 ve identic olan üç collation oluşturur.
psql -d defter -q -c "CREATE COLLATION level3 (provider = icu, deterministic = false, locale = 'und-u-ka-shifted-ks-level3')" \
  -c "CREATE COLLATION level4 (provider = icu, deterministic = false, locale = 'und-u-ka-shifted-ks-level4')" \
  -c "CREATE COLLATION identic (provider = icu, deterministic = false, locale = 'und-u-ka-shifted-ks-identic')"
#? Görünmez bir karakteri ve farklı noktalama işaretlerini bu seviyelerle karşılaştırır.
psql -d defter -c "SELECT 'ab' = U&'a\2063b' COLLATE level4 AS gorunmez_l4, 'ab' = U&'a\2063b' COLLATE identic AS gorunmez_identic, 'x-y' = 'x_y' COLLATE level3 AS noktalama_l3, 'x-y' = 'x_y' COLLATE level4 AS noktalama_l4"

# @example turkce
#? Türkçe (tr) seviye 1 ve 2 ile dilden bağımsız (und) seviye 1 collation'larını oluşturur.
psql -d defter -q -c "CREATE COLLATION tr_l1 (provider = icu, deterministic = false, locale = 'tr-u-ks-level1')" \
  -c "CREATE COLLATION tr_l2 (provider = icu, deterministic = false, locale = 'tr-u-ks-level2')" \
  -c "CREATE COLLATION und_l1 (provider = icu, deterministic = false, locale = 'und-u-ks-level1')"
#? ş ve ı içeren kelimeleri bu collation'larla karşılaştırır; Türkçe bu harfleri ayrı harf saydığı için sonuçlar und'dan farklıdır.
psql -d defter -c "SELECT 'IŞIK' = 'ışık' COLLATE tr_l2 AS tr_l2_harf, 'Şahin' = 'sahin' COLLATE tr_l1 AS tr_l1_s, 'Şahin' = 'sahin' COLLATE und_l1 AS und_l1_s, 'ışık' = 'isik' COLLATE tr_l1 AS tr_l1_i, 'ışık' = 'isik' COLLATE und_l1 AS und_l1_i"

# @example ayarlar
#? Aynı Latin ve Yunan harflerini önce varsayılan ICU İngilizcesiyle sıralar, sonra Yunan alfabesini öne alan (kr-grek-latn) ve buna ek olarak büyük harfi öne alan iki collation oluşturup onlarla sıralar.
psql -d defter -Atc "SELECT 'varsayılan: ' || string_agg(x, ' ' ORDER BY x COLLATE \"en-x-icu\") FROM (VALUES ('b'), ('B'), ('α'), ('a'), ('A'), ('β')) v(x)" \
  -c "CREATE COLLATION latinlast (provider = icu, locale = 'en-u-kr-grek-latn')" \
  -c "CREATE COLLATION special (provider = icu, locale = 'en-u-kf-upper-kr-grek-latn')" \
  -c "SELECT 'latinlast:  ' || string_agg(x, ' ' ORDER BY x COLLATE latinlast) FROM (VALUES ('b'), ('B'), ('α'), ('a'), ('A'), ('β')) v(x)" \
  -c "SELECT 'special:    ' || string_agg(x, ' ' ORDER BY x COLLATE special) FROM (VALUES ('b'), ('B'), ('α'), ('a'), ('A'), ('β')) v(x)"

# @example kurallar
#? Kendi sıralama kuralıyla bir collation oluşturur: w, V'den hemen sonra (ikincil fark), W de w'den sonra (üçüncül fark) gelir.
psql -d defter -q -c "CREATE COLLATION custom (provider = icu, locale = 'und', rules = '&V << w <<< W')"
#? Aynı değerleri önce dilden bağımsız und ile, sonra kendi kuralımızla sıralar.
psql -d defter -Atc "SELECT 'und:    ' || string_agg(x, ' ' ORDER BY x COLLATE \"und-x-icu\") FROM (VALUES ('wa'), ('vb'), ('va'), ('wb'), ('Wa')) v(x)" -c "SELECT 'custom: ' || string_agg(x, ' ' ORDER BY x COLLATE custom) FROM (VALUES ('wa'), ('vb'), ('va'), ('wb'), ('Wa')) v(x)"
#? psql'in \dO meta-komutu custom collation'ını kuralıyla gösterir.
psql -d defter -c '\dO custom'
