# 23.3 Character Set Support: a UTF8 cluster with a LATIN5 (Turkish
# ISO 8859-9) and an SQL_ASCII database. Encoding must match the locale,
# automatic conversion between a UTF8 client and a LATIN5 server, a
# character LATIN5 cannot hold, SQL_ASCII storing bytes without checking
# them, invalid bytes rejected by UTF8, and setting client_encoding.

# @example kur
LANG=en_US.UTF-8 initdb -D /srv/kuyum/veri > /dev/null 2>&1
pg_ctl -D /srv/kuyum/veri -l /srv/kuyum/veri.log start > /dev/null
psql -c "SHOW server_encoding" -c "SHOW client_encoding"

# @example uyumsuz error
psql -c "CREATE DATABASE eski ENCODING 'LATIN5' TEMPLATE template0"
exit 1

# @example veritabanlari
psql -q -c "CREATE DATABASE eski ENCODING 'LATIN5' LOCALE 'C' TEMPLATE template0" -c "CREATE DATABASE ham ENCODING 'SQL_ASCII' LOCALE 'C' TEMPLATE template0"
psql -c "SELECT datname, pg_encoding_to_char(encoding) AS encoding, datcollate FROM pg_database WHERE datname IN ('postgres', 'eski', 'ham') ORDER BY 1"

# @example donusum
export PGCLIENTENCODING=UTF8
for db in postgres eski; do
  psql -d $db -q -c "CREATE TABLE urunler (ad text)" -c "INSERT INTO urunler VALUES ('Çeyrek altın, gümüş küpe')"
  psql -d $db -Atc "SELECT rpad(current_database(), 9) || ad || ' | ' || length(ad) || ' karakter, ' || octet_length(ad) || ' bayt' FROM urunler"
done

# @example euro error
export PGCLIENTENCODING=UTF8
psql -d eski -c "INSERT INTO urunler VALUES ('Fiyat: 100 €')"
exit 1

# @example sql-ascii
psql -d ham -q -c "CREATE TABLE urunler (ad text)" -c "INSERT INTO urunler VALUES ('gümüş')" -c "INSERT INTO urunler VALUES (E'g\xfcm\xfc\xfe')"
psql -d ham -c "SELECT length(ad), octet_length(ad), upper(ad) = 'GÜMÜŞ' AS buyuk_harf_dogru, encode(ad::bytea, 'hex') AS baytlar FROM urunler"

# @example yanlis-istemci
psql -d eski -Atc "SHOW client_encoding"
psql -d eski -q -c "INSERT INTO urunler VALUES ('Çeyrek altın, gümüş küpe')"
psql -d eski -Atc "SELECT length(ad) || ' karakter, ' || octet_length(ad) || ' bayt' FROM urunler ORDER BY ctid"
PGCLIENTENCODING=UTF8 psql -d eski -Atc "SELECT ad FROM urunler ORDER BY ctid"

# @example gecersiz error
psql -c "SELECT E'g\xfcm\xfc\xfe'"
exit 1

# @example istemci
export PGCLIENTENCODING=UTF8
psql -d eski -c "SET client_encoding TO 'LATIN5'" -c "SHOW client_encoding"
psql -c "SELECT octet_length(convert_to('gümüş', 'LATIN5')) AS latin5_bayt, octet_length(convert_to('gümüş', 'UTF8')) AS utf8_bayt"
psql -Atc "SELECT count(*) FROM pg_conversion WHERE pg_encoding_to_char(conforencoding) = 'LATIN5' OR pg_encoding_to_char(contoencoding) = 'LATIN5'"
