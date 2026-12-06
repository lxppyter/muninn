-- 5.11 Schemas
-- Martı Otel: the front office and the restaurant share one database,
-- and both have a table called "fatura".

-- @setup
-- Roles are cluster-wide, so roles from an earlier run may still exist.
DO $$
DECLARE r text;
BEGIN
    FOREACH r IN ARRAY ARRAY['marti_restoran', 'marti_selin'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('DROP OWNED BY %I', r);
            EXECUTE format('DROP ROLE %I', r);
        END IF;
    END LOOP;
END $$;

-- ===== Creating schemas =====

-- @example semalar
CREATE SCHEMA on_buro;
CREATE SCHEMA restoran;
CREATE TABLE on_buro.misafir (misafir_id integer PRIMARY KEY, ad varchar(40), oda integer);
CREATE TABLE on_buro.fatura (fatura_no integer PRIMARY KEY, oda integer, tutar numeric);
CREATE TABLE restoran.fatura (adisyon_no integer PRIMARY KEY, masa integer, tutar numeric);
INSERT INTO on_buro.misafir VALUES (1, 'Selin Kaya', 204), (2, 'Mert Aydın', 310);
INSERT INTO on_buro.fatura VALUES (9001, 204, 7200), (9002, 310, 4800);
INSERT INTO restoran.fatura VALUES (51, 3, 850), (52, 7, 1240), (53, 3, 390);
SELECT 'on_buro' AS sema, count(*) AS fatura FROM on_buro.fatura
UNION ALL
SELECT 'restoran', count(*) FROM restoran.fatura;

-- @example sema-listesi
SELECT nspname AS sema, nspowner::regrole AS sahip
FROM pg_namespace ORDER BY nspname;

-- @example nitelenmemis-hata error
SELECT * FROM fatura;

-- @example uc-parcali
SELECT count(*) FROM ex_5_11.restoran.fatura;

-- @example baska-veritabani error
SELECT count(*) FROM muhasebe_db.public.fatura;

-- @example pg-onek error
CREATE SCHEMA pg_otel;

-- @example bos-degil error
DROP SCHEMA restoran;

-- @example cascade
CREATE SCHEMA deneme;
CREATE TABLE deneme.taslak (x integer);
CREATE VIEW deneme.ozet AS SELECT count(*) FROM deneme.taslak;
DROP SCHEMA deneme CASCADE;

-- ===== public =====

-- @example public-esdeger
CREATE TABLE duyuru (metin text);
CREATE TABLE public.kampanya (metin text);
SELECT schemaname, tablename FROM pg_tables
WHERE tablename IN ('duyuru', 'kampanya') ORDER BY tablename;

-- ===== The search path =====

-- @example search-path
SHOW search_path;

-- @example current-schema
SELECT current_schema(), current_schemas(true) AS gercek_yol;

-- @example yol-degistir
SET search_path TO restoran, public;
SELECT * FROM fatura ORDER BY adisyon_no;
CREATE TABLE masa (masa_no integer, kisi integer);
SELECT schemaname FROM pg_tables WHERE tablename = 'masa';
RESET search_path;

-- @example ilk-eslesen
SET search_path TO on_buro, restoran;
SELECT * FROM fatura ORDER BY fatura_no;
RESET search_path;

-- @example yolda-yok error
SET search_path TO restoran;
SELECT * FROM misafir;

-- @example yer-yok error
SET search_path TO yok_boyle_sema;
SELECT current_schema();
CREATE TABLE gecici (x integer);

-- ===== pg_catalog =====

-- @example pg-catalog-once
CREATE FUNCTION public.now() RETURNS text LANGUAGE sql AS $$ SELECT 'sahte saat' $$;
SELECT now()::text LIKE '2%' AS gercek_now;

-- @example pg-catalog-sonra
SET search_path TO public, pg_catalog;
SELECT now() AS hangi_now;
RESET search_path;
DROP FUNCTION public.now();

-- @example operator
SELECT 3 OPERATOR(pg_catalog.+) 4 AS toplam;

-- ===== Privileges =====

-- @example roller
CREATE ROLE marti_restoran;
CREATE ROLE marti_selin;
GRANT SELECT ON restoran.fatura TO marti_restoran;
SELECT has_table_privilege('marti_restoran', 'restoran.fatura', 'SELECT') AS tablo_yetkisi,
       has_schema_privilege('marti_restoran', 'restoran', 'USAGE') AS sema_yetkisi;

-- @example usage-yok error
SET ROLE marti_restoran;
SELECT * FROM restoran.fatura;

-- @example usage-ver
GRANT USAGE ON SCHEMA restoran TO marti_restoran;
SET ROLE marti_restoran;
SELECT count(*) AS adisyon FROM restoran.fatura;
RESET ROLE;

-- @example create-yok error
SET ROLE marti_restoran;
CREATE TABLE restoran.yeni (x integer);

-- @example public-acl
SELECT nspname, nspacl FROM pg_namespace WHERE nspname = 'public';

-- ===== Usage patterns =====

-- @example authorization
CREATE SCHEMA AUTHORIZATION marti_selin;
SELECT nspname AS sema, nspowner::regrole AS sahip
FROM pg_namespace WHERE nspname = 'marti_selin';

-- @example kendi-semasi
SET ROLE marti_selin;
SELECT current_schema();
CREATE TABLE notlar (metin text);
RESET ROLE;
SELECT schemaname, tableowner FROM pg_tables WHERE tablename = 'notlar';

-- @example truva
CREATE FUNCTION public.lower(varchar) RETURNS text LANGUAGE sql
AS $$ SELECT 'ele geçirildi' $$;
SELECT ad, lower(ad) FROM on_buro.misafir ORDER BY misafir_id;

-- @example truva-bos-yol
SET search_path = '';
SELECT ad, lower(ad) FROM on_buro.misafir ORDER BY misafir_id;
RESET search_path;
DROP FUNCTION public.lower(varchar);

-- @example rol-varsayilan-yol
ALTER ROLE marti_restoran SET search_path = restoran;
SELECT rolname, rolconfig FROM pg_roles WHERE rolname = 'marti_restoran';
