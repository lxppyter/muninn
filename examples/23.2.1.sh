# 23.2.1 Collation Concepts: a table whose columns carry different
# collations (ICU Turkish, ICU German, C) in an en_US.UTF-8 database.
# Implicit collation from a column, the default collation of a literal,
# an explicit COLLATE clause, pg_collation_for, conflicting implicit
# collations (error, fixed with COLLATE), || versus ORDER BY on the
# concatenation, and two different explicit collations (error).

# @example kur
LANG=en_US.UTF-8 initdb -D /srv/kitap/veri > /dev/null 2>&1
pg_ctl -D /srv/kitap/veri -l /srv/kitap/veri.log start > /dev/null
psql -q -c "CREATE DATABASE kitap"
psql -d kitap -q -c 'CREATE TABLE kitaplar (baslik_tr text COLLATE "tr-x-icu", baslik_de text COLLATE "de-x-icu", kod text COLLATE "C")' \
  -c "INSERT INTO kitaplar VALUES ('Işık', 'Licht', 'k-10'), ('İnce Memed', 'Memed mein Falke', 'K-2'), ('Çalıkuşu', 'Zaunkönig', 'k-1'), ('Cevdet Bey', 'Cevdet Bey und seine Söhne', 'K-3')"
psql -d kitap -c '\d kitaplar'

# @example kolon
psql -d kitap -c "SELECT baslik_tr, lower(baslik_tr) AS kolonla, lower('IŞIK') AS sabitle FROM kitaplar ORDER BY baslik_tr"
psql -d kitap -c "SELECT pg_collation_for(baslik_tr) AS kolon, pg_collation_for('IŞIK'::text) AS sabit, pg_collation_for('IŞIK' COLLATE \"tr-x-icu\") AS acik FROM kitaplar LIMIT 1"

# @example acik
psql -d kitap -c "SELECT kod FROM kitaplar ORDER BY kod" -c "SELECT kod FROM kitaplar ORDER BY kod COLLATE \"tr-x-icu\""

# @example catisma error
psql -d kitap -c "SELECT baslik_tr < baslik_de FROM kitaplar"
exit 1

# @example cozum
psql -d kitap -c "SELECT baslik_tr, baslik_de, baslik_tr < baslik_de COLLATE \"tr-x-icu\" AS once_mi FROM kitaplar ORDER BY 1"

# @example birlestirme error
psql -d kitap -c "SELECT baslik_tr || ' / ' || baslik_de AS ikisi FROM kitaplar LIMIT 1"
psql -d kitap -c "SELECT baslik_tr || ' / ' || baslik_de AS ikisi FROM kitaplar ORDER BY 1"
exit 1

# @example iki-acik error
psql -d kitap -c "SELECT 'a' COLLATE \"C\" < 'b' COLLATE \"tr-x-icu\""
exit 1
