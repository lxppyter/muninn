# 22.2 Creating a Database: CREATE DATABASE and createdb, OWNER, locale and
# ICU (and why a different locale needs template0), STRATEGY.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/eczane/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/eczane/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/eczane/data -l /srv/eczane/sunucu.log start > /dev/null
#? pg_database'ten veritabanlarını gösterir: sahibi, karakter kodlaması, locale sağlayıcısı (c: libc, i: ICU, b: builtin), sıralama locale'i, şablon mu ve bağlanmaya açık mı.
psql -c "SELECT datname, pg_get_userbyid(datdba) AS sahibi, pg_encoding_to_char(encoding) AS encoding,
       datlocprovider AS saglayici, datcollate, datistemplate, datallowconn
FROM pg_database ORDER BY oid"

# @example olustur
#? Giriş yapabilen muhasebeci rolünü oluşturur.
psql -q -c "CREATE USER muhasebeci"
#? stok veritabanını oluşturur; sahibi komutu çalıştıran rol (postgres) olur.
psql -c "CREATE DATABASE stok"
#? muhasebe veritabanını oluşturur ve OWNER ile sahibini muhasebeci yapar.
psql -c "CREATE DATABASE muhasebe OWNER muhasebeci"
#? İki veritabanının sahibini gösterir.
psql -Atc "SELECT datname || ' sahibi: ' || pg_get_userbyid(datdba) FROM pg_database WHERE datname IN ('stok', 'muhasebe') ORDER BY datname"

# @example createdb
#? createdb kabuk programıyla receteler veritabanını oluşturur; --echo, sunucuya gönderdiği SQL komutunu da yazar.
createdb --echo --owner=muhasebeci receteler

# @example yetki error
#? muhasebeci olarak veritabanı oluşturmayı dener; veritabanının sahibi olmak CREATEDB hakkı vermez.
psql -U muhasebeci -d postgres -c "CREATE DATABASE kampanya"

# @example locale error
#? ICU tr-TR locale'li bir veritabanı oluşturmayı dener. Varsayılan şablon template1'in locale'i farklı olduğu için reddedilir.
psql -c "CREATE DATABASE musteriler LOCALE_PROVIDER icu ICU_LOCALE 'tr-TR'"

# @example locale-template0
#? Aynı veritabanını TEMPLATE template0 ile oluşturur; template0 locale'e bağlı veri içermediği için farklı locale'e izin verir.
psql -c "CREATE DATABASE musteriler LOCALE_PROVIDER icu ICU_LOCALE 'tr-TR' TEMPLATE template0"
#? İki veritabanının locale sağlayıcısını ve locale'ini gösterir.
psql -Atc "SELECT datname || ': ' || datlocprovider::text || ', ' || coalesce(datlocale, datcollate) FROM pg_database WHERE datname IN ('stok', 'musteriler') ORDER BY datname"

# @example siralama
# Aynı isimleri iki veritabanında sıralar.
#? Aynı beş adı iki veritabanında ayrı ayrı sıralar; sıra, veritabanının locale'ine göre değişir.
for db in stok musteriler; do
  psql -d $db -Atc "SELECT current_database() || ': ' || string_agg(ad, ', ' ORDER BY ad)
    FROM (VALUES ('Çınar'), ('Cem'), ('İpek'), ('Irmak'), ('Deniz')) AS t(ad)"
done

# @example strateji
#? arsiv veritabanını STRATEGY file_copy ile oluşturur: şablonun dosyaları doğrudan kopyalanır. Bu yöntem kopyadan önce ve sonra checkpoint yapar.
psql -c "CREATE DATABASE arsiv STRATEGY file_copy"
#? Sunucu logundaki son iki checkpoint satırını gösterir.
grep -oE "checkpoint (starting|complete): [a-z ]+" /srv/eczane/sunucu.log | tail -n 2
