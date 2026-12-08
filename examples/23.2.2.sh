# 23.2.2 Managing Collations: the collations initdb put in pg_collation,
# the standard collations side by side, libc names with and without the
# encoding suffix, ICU names, creating collations (ICU, copying, a libc
# locale the OS does not have, ICU name canonicalization), a
# nondeterministic case-insensitive collation used for a unique e-mail
# column, and what it cannot do.

# @example kur
#? LANG=en_US.UTF-8 ile yeni bir veritabanı kümesi oluşturur; initdb locale'i bu ortam değişkeninden alır. Çıktısı ve hataları gizlenir.
LANG=en_US.UTF-8 initdb -D /srv/patili/veri > /dev/null 2>&1
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/patili/veri -l /srv/patili/veri.log start > /dev/null
#? patili veritabanını oluşturur.
psql -q -c "CREATE DATABASE patili"
#? pg_collation'daki collation'ları sağlayıcıya göre sayar.
psql -d patili -c "SELECT collprovider, count(*) FROM pg_collation GROUP BY 1 ORDER BY 1"

# @example standart
#? Standart collation'ları sağlayıcısı, encoding'i ve deterministik olup olmadıklarıyla gösterir.
psql -d patili -c "SELECT collname, collprovider, collencoding, collisdeterministic FROM pg_collation WHERE collname IN ('default', 'C', 'POSIX', 'ucs_basic', 'pg_c_utf8', 'pg_unicode_fast', 'unicode') ORDER BY oid"

# @example siralama
#? Aynı altı değeri beş farklı collation ile sıralar; $c döngü değişkenidir.
for c in C ucs_basic pg_c_utf8 unicode en_US; do
  psql -d patili -Atc "SELECT rpad('$c', 10) || string_agg(ad, ' ' ORDER BY ad COLLATE \"$c\") FROM (VALUES ('b'), ('B'), ('a'), ('ç'), ('_x'), ('Z')) AS v(ad)"
done

# @example onceden
#? en_US ve tr ile başlayan, initdb'nin hazır eklediği libc ve ICU collation'larını gösterir.
psql -d patili -c "SELECT collname, collprovider, collcollate, colllocale FROM pg_collation WHERE collname LIKE 'en_US%' OR collname LIKE 'tr%' ORDER BY 1"

# @example olustur
#? Üç collation oluşturur: ICU Türkçe, var olan en_US'ten bir kopya ve libc biçiminde adla verilen bir ICU collation'ı.
psql -d patili -c "CREATE COLLATION turkce (provider = icu, locale = 'tr-TR')" -c "CREATE COLLATION ingilizce FROM \"en_US\"" -c "CREATE COLLATION turkce2 (provider = icu, locale = 'tr_TR.utf8')"
#? psql'in \dO meta-komutu kullanıcının oluşturduğu collation'ları listeler.
psql -d patili -c '\dO'

# @example libc-yok error
#? İşletim sisteminde olmayan bir libc locale'iyle collation oluşturmayı dener.
psql -d patili -c "CREATE COLLATION almanca (provider = libc, locale = 'de_DE')"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example duyarsiz error
# Büyük küçük harfe duyarsız bir collation ve onu kullanan UNIQUE e-posta kolonu.
#? Büyük küçük harf duyarsız, deterministik olmayan bir ICU collation'ı oluşturur, eposta kolonu bunu kullanan UNIQUE bir tablo oluşturur ve bir satır ekler.
psql -d patili -q -c "CREATE COLLATION harf_duyarsiz (provider = icu, locale = 'und-u-ks-level2', deterministic = false)" \
  -c "CREATE TABLE sahipler (ad text, eposta text COLLATE harf_duyarsiz UNIQUE)" \
  -c "INSERT INTO sahipler VALUES ('Ayşe', 'Ayse.Kaya@Patili.com')"
#? Küçük harfli e-postayla arar; collation büyük küçük harfi ayırmadığı için satır bulunur.
psql -d patili -c "SELECT ad, eposta FROM sahipler WHERE eposta = 'ayse.kaya@patili.com'"
#? Aynı e-postayı büyük harflerle eklemeyi dener; UNIQUE kısıtı ikisini aynı sayar.
psql -d patili -c "INSERT INTO sahipler VALUES ('Ayşe K.', 'AYSE.KAYA@PATILI.COM')"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example sinirlar error
#? Deterministik olmayan kolonda LIKE ile aramayı dener.
psql -d patili -c "SELECT eposta LIKE 'ayse%' AS like_ FROM sahipler"
#? Deterministik olmayan kolonda düzenli ifade (~) ile aramayı dener; bu collation'larla desteklenmez.
psql -d patili -c "SELECT eposta ~ '^ayse' AS regex FROM sahipler"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1
