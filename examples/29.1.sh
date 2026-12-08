# 29.1 Publication: CREATE PUBLICATION FOR TABLE, \dRp+ and
# pg_publication_tables, replica identity (UPDATE refused on a table without a
# primary key, fixed with REPLICA IDENTITY), a minimal subscriber, effective
# wal_level turning logical when the first logical slot appears (PostgreSQL
# 19), publish = 'insert, update' leaving deletes behind, FOR ALL TABLES EXCEPT.

# @example kur
initdb -D /srv/kitap/merkez > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kitap/merkez/postgresql.conf
pg_ctl -D /srv/kitap/merkez -l /srv/kitap/merkez.log start > /dev/null
psql -q -c "CREATE DATABASE kitapci"
psql -d kitapci -q <<'SQL'
CREATE TABLE kitaplar (isbn text PRIMARY KEY, ad text, fiyat numeric, stok int);
CREATE TABLE satislar (isbn text, adet int, tarih date);
INSERT INTO kitaplar VALUES ('978-1', 'Kürk Mantolu Madonna', 180, 12), ('978-2', 'Tutunamayanlar', 420, 3);
INSERT INTO satislar VALUES ('978-1', 1, '2026-12-01');
SQL
psql -d kitapci -c "CREATE PUBLICATION katalog FOR TABLE kitaplar"
psql -d kitapci -c "\dRp+ katalog"

# @example identity error
psql -d kitapci -c "ALTER PUBLICATION katalog ADD TABLE satislar"
psql -d kitapci -c "INSERT INTO satislar VALUES ('978-2', 1, '2026-12-02')"
psql -d kitapci -c "UPDATE satislar SET adet = 2 WHERE isbn = '978-1'"

# @example identity-full
psql -d kitapci -c "ALTER TABLE satislar REPLICA IDENTITY FULL"
psql -d kitapci -c "UPDATE satislar SET adet = 2 WHERE isbn = '978-1'"
psql -d kitapci -c "SELECT relname, relreplident FROM pg_class WHERE relname IN ('kitaplar', 'satislar') ORDER BY relname"
psql -d kitapci -c "ALTER PUBLICATION katalog DROP TABLE satislar"

# @example abone
psql -Atc "SELECT 'wal_level: ' || current_setting('wal_level') || ', effective_wal_level: ' || current_setting('effective_wal_level')"
initdb -D /srv/kitap/web > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kitap/web/postgresql.conf
pg_ctl -D /srv/kitap/web -o "-p 5433" -l /srv/kitap/web.log start -w > /dev/null
psql -p 5433 -q -c "CREATE DATABASE site"
psql -p 5433 -d site -q -c "CREATE TABLE kitaplar (isbn text PRIMARY KEY, ad text, fiyat numeric, stok int)"
psql -p 5433 -d site -c "CREATE SUBSCRIPTION katalog_abone CONNECTION 'port=5432 dbname=kitapci' PUBLICATION katalog"
until [ "$(psql -p 5433 -d site -Atc "SELECT count(*) FROM kitaplar")" = "2" ]; do sleep 0.2; done
psql -p 5433 -d site -c "SELECT * FROM kitaplar ORDER BY isbn"
psql -Atc "SELECT 'wal_level: ' || current_setting('wal_level') || ', effective_wal_level: ' || current_setting('effective_wal_level')"

# @example publish
psql -d kitapci -c "ALTER PUBLICATION katalog SET (publish = 'insert, update')"
psql -d kitapci -c "INSERT INTO kitaplar VALUES ('978-3', 'Saatleri Ayarlama Enstitüsü', 260, 7)" -c "UPDATE kitaplar SET stok = 2 WHERE isbn = '978-2'" -c "DELETE FROM kitaplar WHERE isbn = '978-1'"
LSN=$(psql -Atc "SELECT pg_current_wal_lsn()")
until [ "$(psql -Atc "SELECT confirmed_flush_lsn >= '$LSN' FROM pg_replication_slots WHERE slot_name = 'katalog_abone'")" = "t" ]; do sleep 0.2; done
psql -d kitapci -Atc "SELECT 'merkez: ' || string_agg(isbn || ' stok ' || stok, ', ' ORDER BY isbn) FROM kitaplar"
psql -p 5433 -d site -Atc "SELECT 'site:   ' || string_agg(isbn || ' stok ' || stok, ', ' ORDER BY isbn) FROM kitaplar"

# @example hepsi
psql -d kitapci -q -c "CREATE TABLE personel (id int PRIMARY KEY, ad text, maas numeric)"
psql -d kitapci -c "CREATE PUBLICATION yedekleme FOR ALL TABLES EXCEPT (TABLE personel)"
psql -d kitapci -c "SELECT pubname, tablename FROM pg_publication_tables ORDER BY pubname, tablename"
