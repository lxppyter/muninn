# 25.1 SQL Dump: pg_dump plain and custom formats, pg_restore --list,
# restoring one table's data after a mistake, restoring to a new server
# where the roles are missing, pg_dumpall --globals-only, a single-transaction
# restore that rolls back, and the parallel directory format.

# @example kur
initdb -D /srv/kitapci/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kitapci/data/postgresql.conf
pg_ctl -D /srv/kitapci/data -l /srv/kitapci/sunucu.log start > /dev/null
psql -q <<'SQL'
CREATE ROLE sayfa_sahibi;
CREATE ROLE kasiyer LOGIN;
CREATE DATABASE kitapci OWNER sayfa_sahibi;
SQL
psql -d kitapci -q <<'SQL'
SET ROLE sayfa_sahibi;
CREATE TABLE kitaplar (id int PRIMARY KEY, ad text, yazar text);
CREATE TABLE satislar (id int PRIMARY KEY, kitap_id int REFERENCES kitaplar, adet int);
INSERT INTO kitaplar VALUES (1, 'Kürk Mantolu Madonna', 'Sabahattin Ali'), (2, 'Tutunamayanlar', 'Oğuz Atay'), (3, 'İnce Memed', 'Yaşar Kemal');
INSERT INTO satislar SELECT g, g % 3 + 1, 1 FROM generate_series(1, 1000) g;
GRANT SELECT ON kitaplar, satislar TO kasiyer;
SQL
psql -d kitapci -c "SELECT (SELECT count(*) FROM kitaplar) AS kitap, (SELECT count(*) FROM satislar) AS satis"

# @example duz
pg_dump -d kitapci -t kitaplar | grep -E '^(CREATE|ALTER|COPY|GRANT|[0-9])'

# @example ozel
mkdir /srv/yedek
pg_dump -d kitapci -Fc -f /srv/yedek/kitapci.dump
pg_restore --list /srv/yedek/kitapci.dump | grep -v '^;'

# @example kaza
psql -d kitapci -c "TRUNCATE satislar"
pg_restore -d kitapci --data-only -t satislar /srv/yedek/kitapci.dump
psql -d kitapci -c "SELECT count(*) AS satis FROM satislar"

# @example yeni-sunucu error
initdb -D /srv/yeni/data > /dev/null 2>&1
pg_ctl -D /srv/yeni/data -o "-p 5433" -l /srv/yeni/sunucu.log start > /dev/null
createdb -p 5433 kitapci
pg_restore -p 5433 -d kitapci /srv/yedek/kitapci.dump

# @example globals
pg_dumpall --globals-only -f /srv/yedek/roller.sql
grep '^CREATE ROLE' /srv/yedek/roller.sql
psql -p 5433 -q -f /srv/yedek/roller.sql
dropdb -p 5433 kitapci
createdb -p 5433 kitapci
pg_restore -p 5433 -d kitapci /srv/yedek/kitapci.dump
psql -p 5433 -d kitapci -c "\dt"

# @example tek-islem error
psql -p 5433 -d kitapci -q -c "DROP TABLE satislar"
pg_restore -p 5433 -d kitapci --single-transaction --exit-on-error /srv/yedek/kitapci.dump
status=$?
psql -p 5433 -d kitapci -c "\dt"
exit $status

# @example paralel
pg_dump -d kitapci -Fd -j 2 -f /srv/yedek/kitapci.dir
ls /srv/yedek/kitapci.dir
createdb kitapci_kopya
pg_restore -d kitapci_kopya -j 2 /srv/yedek/kitapci.dir
psql -d kitapci_kopya -c "SELECT count(*) AS satis FROM satislar"
