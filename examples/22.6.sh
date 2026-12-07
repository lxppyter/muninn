# 22.6 Tablespaces: CREATE TABLESPACE on another directory, the pg_tblspc
# link, putting a table there, the CREATE privilege on a tablespace, moving
# a table (ACCESS EXCLUSIVE lock), DROP TABLESPACE only when empty, and what
# happens when the tablespace directory is lost.

# @example kur
initdb -D /srv/klinik/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/klinik/data/postgresql.conf
pg_ctl -D /srv/klinik/data -l /srv/klinik/sunucu.log start > /dev/null
psql -q -c "CREATE DATABASE klinik"
psql -c "\db"

# @example olustur
mkdir /srv/arsiv_disk
psql -c "CREATE TABLESPACE arsiv LOCATION '/srv/arsiv_disk'"
psql -c "\db"
ls /srv/klinik/data/pg_tblspc
readlink /srv/klinik/data/pg_tblspc/*

# @example yok error
psql -c "CREATE TABLESPACE yedek LOCATION '/srv/yedek_disk'"

# @example tablo
psql -d klinik -q <<'SQL'
CREATE TABLE randevular (id int, hasta text, tarih date);
CREATE TABLE rontgenler (id int, hasta text, goruntu text) TABLESPACE arsiv;
INSERT INTO rontgenler SELECT g, 'hasta ' || g, repeat('x', 500) FROM generate_series(1, 2000) g;
SQL
psql -d klinik -c "SELECT relname, pg_relation_filepath(oid) FROM pg_class WHERE relname IN ('randevular', 'rontgenler') ORDER BY relname"
psql -d klinik -c "SELECT spcname, pg_size_pretty(pg_tablespace_size(spcname)) FROM pg_tablespace ORDER BY spcname"

# @example yetki error
psql -q -c "CREATE ROLE hekim LOGIN" -d klinik -c "GRANT CREATE ON SCHEMA public TO hekim"
psql -U hekim -d klinik -c "CREATE TABLE eski_filmler (id int) TABLESPACE arsiv"

# @example yetki-ver
psql -c "GRANT CREATE ON TABLESPACE arsiv TO hekim"
psql -U hekim -d klinik -c "CREATE TABLE eski_filmler (id int) TABLESPACE arsiv"
psql -c "SELECT spcname, spcacl FROM pg_tablespace WHERE spcname = 'arsiv'"

# @example tasi
psql -d klinik <<'SQL'
BEGIN;
ALTER TABLE randevular SET TABLESPACE arsiv;
SELECT mode FROM pg_locks WHERE relation = 'randevular'::regclass;
COMMIT;
SELECT pg_relation_filepath('randevular');
SQL

# @example sil error
psql -c "DROP TABLESPACE arsiv"

# @example sil-bos
psql -d klinik -q -c "ALTER TABLE randevular SET TABLESPACE pg_default" -c "DROP TABLE rontgenler, eski_filmler"
psql -c "DROP TABLESPACE arsiv"
ls /srv/klinik/data/pg_tblspc | wc -l

# @example kayip error
mkdir /srv/usb_disk
psql -c "CREATE TABLESPACE usb LOCATION '/srv/usb_disk'"
psql -d klinik -q -c "CREATE TABLE faturalar (id int) TABLESPACE usb" -c "INSERT INTO faturalar SELECT generate_series(1, 100)"
pg_ctl -D /srv/klinik/data stop > /dev/null
rm -rf /srv/usb_disk/*
pg_ctl -D /srv/klinik/data -l /srv/klinik/sunucu.log start > /dev/null
psql -d klinik -c "SELECT count(*) FROM faturalar"
