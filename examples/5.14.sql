-- 5.14 Foreign Data
-- Hızlı Kargo: the warehouse team keeps stock in its own database
-- (kargo_depo), and a partner sends its price list as a CSV file.

-- @setup
-- Build the "remote" warehouse database on another connection (dblink runs
-- outside this transaction, so CREATE DATABASE is allowed). Local socket
-- connections in the throwaway container need no password.
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'kargo_sube') THEN
        DROP OWNED BY kargo_sube;
        DROP ROLE kargo_sube;
    END IF;
END $$;
CREATE EXTENSION dblink;
SELECT dblink_exec('dbname=postgres', 'DROP DATABASE IF EXISTS kargo_depo WITH (FORCE)');
SELECT dblink_exec('dbname=postgres', 'CREATE DATABASE kargo_depo');
SELECT dblink_exec('dbname=kargo_depo', $sql$
    CREATE TABLE stok (urun_kodu text PRIMARY KEY, raf text NOT NULL, adet integer NOT NULL);
    INSERT INTO stok VALUES ('K-100', 'A1', 42), ('K-200', 'A2', 7), ('K-300', 'B1', 3), ('K-400', 'B2', 120);
    CREATE TABLE raf (raf text PRIMARY KEY, kat integer);
    INSERT INTO raf VALUES ('A1', 1), ('A2', 1), ('B1', 2), ('B2', 2);
$sql$);
COPY (VALUES ('Marmara', 1, 85.00), ('Marmara', 5, 140.00), ('Ege', 1, 110.00), ('Ege', 5, 175.00))
TO '/tmp/tarife.csv' WITH (FORMAT csv, HEADER true);

-- ===== postgres_fdw =====

-- @example eklenti
CREATE EXTENSION postgres_fdw;
SELECT fdwname, fdwhandler::regproc, fdwvalidator::regproc
FROM pg_foreign_data_wrapper WHERE fdwname = 'postgres_fdw';

-- @example sunucu
CREATE SERVER depo_sunucu FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (dbname 'kargo_depo');
SELECT srvname, srvoptions FROM pg_foreign_server;

-- @example eslestirme
CREATE USER MAPPING FOR postgres SERVER depo_sunucu
    OPTIONS (user 'postgres');
SELECT srvname, usename, umoptions FROM pg_user_mappings;

-- @example dis-tablo
CREATE FOREIGN TABLE depo_stok (
    urun_kodu  text,
    raf        text,
    adet       integer
) SERVER depo_sunucu OPTIONS (table_name 'stok');
SELECT * FROM depo_stok ORDER BY urun_kodu;

-- @example depolama-yok
SELECT relname, relkind, pg_relation_size(oid) AS bayt
FROM pg_class WHERE relname = 'depo_stok';

-- @example kolon-hata error
CREATE FOREIGN TABLE depo_yanlis (urun_kodu text, miktar integer)
    SERVER depo_sunucu OPTIONS (table_name 'stok');
SELECT * FROM depo_yanlis;

-- ===== What runs where =====

-- @example explain-where
EXPLAIN (VERBOSE, COSTS OFF)
SELECT urun_kodu, adet FROM depo_stok WHERE adet < 10;

-- @example explain-yerel-fonksiyon
CREATE FUNCTION kritik(n integer) RETURNS boolean LANGUAGE sql IMMUTABLE
RETURN n < 10;
EXPLAIN (VERBOSE, COSTS OFF)
SELECT urun_kodu, adet FROM depo_stok WHERE kritik(adet);

-- @example plpgsql-fonksiyon
CREATE FUNCTION kritik_mi(n integer) RETURNS boolean LANGUAGE plpgsql IMMUTABLE
AS $$ BEGIN RETURN n < 10; END $$;
EXPLAIN (VERBOSE, COSTS OFF)
SELECT urun_kodu, adet FROM depo_stok WHERE kritik_mi(adet);

-- @example yazma
UPDATE depo_stok SET adet = adet - 1 WHERE urun_kodu = 'K-100'
RETURNING urun_kodu, adet;
SELECT * FROM dblink('dbname=kargo_depo', 'SELECT adet FROM stok WHERE urun_kodu = ''K-100''')
    AS uzakta(adet integer);

-- @example yazma-sonra
SELECT * FROM dblink('dbname=kargo_depo', 'SELECT adet FROM stok WHERE urun_kodu = ''K-100''')
    AS uzakta(adet integer);

-- @example import
CREATE SCHEMA depo;
IMPORT FOREIGN SCHEMA public FROM SERVER depo_sunucu INTO depo;
SELECT foreign_table_schema, foreign_table_name, foreign_server_name
FROM information_schema.foreign_tables ORDER BY foreign_table_schema, foreign_table_name;

-- @example import-join
SELECT s.urun_kodu, s.adet, r.kat
FROM depo.stok s JOIN depo.raf r USING (raf)
WHERE r.kat = 2 ORDER BY s.urun_kodu;

-- @example import-join-explain
EXPLAIN (VERBOSE, COSTS OFF)
SELECT s.urun_kodu, s.adet, r.kat
FROM depo.stok s JOIN depo.raf r USING (raf)
WHERE r.kat = 2;

-- ===== Transactions =====

-- @example tutarli-anlik
SELECT adet AS ilk_okuma FROM depo_stok WHERE urun_kodu = 'K-300';
SELECT dblink_exec('dbname=kargo_depo', 'UPDATE stok SET adet = 0 WHERE urun_kodu = ''K-300''');
SELECT adet AS ikinci_okuma FROM depo_stok WHERE urun_kodu = 'K-300';

-- @example yeni-islem
SELECT adet FROM depo_stok WHERE urun_kodu = 'K-300';

-- ===== Non-superusers =====

-- @example sube-hazirla
CREATE ROLE kargo_sube;
GRANT USAGE ON FOREIGN SERVER depo_sunucu TO kargo_sube;
CREATE USER MAPPING FOR kargo_sube SERVER depo_sunucu OPTIONS (user 'postgres');
GRANT SELECT ON depo_stok TO kargo_sube;
SELECT has_server_privilege('kargo_sube', 'depo_sunucu', 'USAGE') AS sunucu_yetkisi;

-- @example sube-sifre-hata error
SET ROLE kargo_sube;
SELECT * FROM depo_stok;

-- ===== file_fdw =====

-- @example dosya
CREATE EXTENSION file_fdw;
CREATE SERVER dosyalar FOREIGN DATA WRAPPER file_fdw;
CREATE FOREIGN TABLE tarife (
    bolge  text,
    desi   integer,
    ucret  numeric
) SERVER dosyalar OPTIONS (filename '/tmp/tarife.csv', format 'csv', header 'true');
SELECT * FROM tarife ORDER BY bolge, desi;

-- @example dosya-yazilamaz error
INSERT INTO tarife VALUES ('Akdeniz', 1, 120);

-- @example dosya-join
SELECT s.urun_kodu, s.adet, t.ucret AS marmara_1_desi
FROM depo_stok s CROSS JOIN tarife t
WHERE t.bolge = 'Marmara' AND t.desi = 1 AND s.adet < 10
ORDER BY s.urun_kodu;

-- @example sunucu-silinmez error
DROP SERVER depo_sunucu;
