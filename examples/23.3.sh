# 23.3 Character Set Support: a UTF8 cluster with a LATIN5 (Turkish
# ISO 8859-9) and an SQL_ASCII database. Encoding must match the locale,
# automatic conversion between a UTF8 client and a LATIN5 server, a
# character LATIN5 cannot hold, SQL_ASCII storing bytes without checking
# them, invalid bytes rejected by UTF8, and setting client_encoding.

# @example kur
#? LANG=en_US.UTF-8 ile yeni bir veritabanı kümesi oluşturur; initdb locale'i bu ortam değişkeninden alır. Çıktısı ve hataları gizlenir.
LANG=en_US.UTF-8 initdb -D /srv/kuyum/veri > /dev/null 2>&1
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kuyum/veri -l /srv/kuyum/veri.log start > /dev/null
#? Sunucunun ve istemcinin karakter encoding'ini gösterir.
psql -c "SHOW server_encoding" -c "SHOW client_encoding"

# @example uyumsuz error
#? LATIN5 encoding'li bir veritabanı oluşturmayı dener; en_US.UTF-8 locale'i bu encoding ile uyuşmaz.
psql -c "CREATE DATABASE eski ENCODING 'LATIN5' TEMPLATE template0"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example veritabanlari
#? C locale'iyle bir LATIN5 ve bir SQL_ASCII veritabanı oluşturur; C locale'i her encoding ile çalışır.
psql -q -c "CREATE DATABASE eski ENCODING 'LATIN5' LOCALE 'C' TEMPLATE template0" -c "CREATE DATABASE ham ENCODING 'SQL_ASCII' LOCALE 'C' TEMPLATE template0"
#? pg_database'ten veritabanlarının encoding'lerini ve locale'lerini gösterir.
psql -c "SELECT datname, pg_encoding_to_char(encoding) AS encoding, datcollate FROM pg_database WHERE datname IN ('postgres', 'eski', 'ham') ORDER BY 1"

# @example donusum
#? İstemci encoding'ini UTF8 yapar; psql bunu sunucuya bildirir.
export PGCLIENTENCODING=UTF8
# UTF8 istemci, iki farklı encoding'li sunucu veritabanı.
#? UTF8 ve LATIN5 veritabanlarına aynı metni yazar, sonra karakter ve bayt sayısını okur; sunucu metni kendi encoding'ine çevirir.
for db in postgres eski; do
  psql -d $db -q -c "CREATE TABLE urunler (ad text)" -c "INSERT INTO urunler VALUES ('Çeyrek altın, gümüş küpe')"
  psql -d $db -Atc "SELECT rpad(current_database(), 9) || ad || ' | ' || length(ad) || ' karakter, ' || octet_length(ad) || ' bayt' FROM urunler"
done

# @example euro error
#? İstemci encoding'ini UTF8 yapar.
export PGCLIENTENCODING=UTF8
#? LATIN5 veritabanına € içeren bir metin eklemeyi dener; € LATIN5'te yok.
psql -d eski -c "INSERT INTO urunler VALUES ('Fiyat: 100 €')"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example sql-ascii
#? SQL_ASCII veritabanında bir tablo oluşturur ve aynı kelimeyi iki farklı bayt dizisiyle ekler: UTF8 ve LATIN5 baytları.
psql -d ham -q -c "CREATE TABLE urunler (ad text)" -c "INSERT INTO urunler VALUES ('gümüş')" -c "INSERT INTO urunler VALUES (E'g\xfcm\xfc\xfe')"
#? İki satırın karakter ve bayt sayısını, büyük harf karşılaştırmasını ve baytlarını gösterir; SQL_ASCII baytları denetlemeden saklar.
psql -d ham -c "SELECT length(ad), octet_length(ad), upper(ad) = 'GÜMÜŞ' AS buyuk_harf_dogru, encode(ad::bytea, 'hex') AS baytlar FROM urunler"

# @example yanlis-istemci
# PGCLIENTENCODING verilmedi.
#? Bu oturumda istemci encoding'inin ne olduğunu gösterir.
psql -d eski -Atc "SHOW client_encoding"
#? UTF8 baytlarıyla yazılmış metni bu istemci encoding'iyle ekler.
psql -d eski -q -c "INSERT INTO urunler VALUES ('Çeyrek altın, gümüş küpe')"
#? Satırların karakter ve bayt sayılarını gösterir.
psql -d eski -Atc "SELECT length(ad) || ' karakter, ' || octet_length(ad) || ' bayt' FROM urunler ORDER BY ctid"
#? Satırları UTF8 istemciyle okur.
PGCLIENTENCODING=UTF8 psql -d eski -Atc "SELECT ad FROM urunler ORDER BY ctid"

# @example gecersiz error
#? UTF8 veritabanında geçersiz baytlar içeren bir metin oluşturmayı dener; UTF8 geçersiz baytları kabul etmez.
psql -c "SELECT E'g\xfcm\xfc\xfe'"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example istemci
#? İstemci encoding'ini UTF8 yapar.
export PGCLIENTENCODING=UTF8
#? Oturumda SET ile istemci encoding'ini LATIN5'e çevirir ve gösterir.
psql -d eski -c "SET client_encoding TO 'LATIN5'" -c "SHOW client_encoding"
#? Aynı kelimenin LATIN5 ve UTF8'de kaç bayt tuttuğunu gösterir.
psql -c "SELECT octet_length(convert_to('gümüş', 'LATIN5')) AS latin5_bayt, octet_length(convert_to('gümüş', 'UTF8')) AS utf8_bayt"
#? pg_conversion'da LATIN5'ten veya LATIN5'e yapılan dönüşümleri sayar.
psql -Atc "SELECT count(*) FROM pg_conversion WHERE pg_encoding_to_char(conforencoding) = 'LATIN5' OR pg_encoding_to_char(contoencoding) = 'LATIN5'"
