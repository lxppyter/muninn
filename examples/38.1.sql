-- 38.1 Overview of Event Trigger Behavior
-- Kitapçı: every schema change is logged, DROP TABLE is forbidden, table
-- rewrites are reported. Shared objects (roles) do not fire DDL triggers.

-- @setup
DROP ROLE IF EXISTS kitapci_stajyer;
DROP ROLE IF EXISTS kitapci_yeni;

-- @example kurulum
CREATE TABLE ddl_kaydi (
  sira   int GENERATED ALWAYS AS IDENTITY,
  olay   text NOT NULL,
  komut  text NOT NULL,
  nesne  text
);

-- @example ddl-end
CREATE FUNCTION ddl_yaz() RETURNS event_trigger
LANGUAGE plpgsql
AS $$
DECLARE
  k record;
BEGIN
  FOR k IN SELECT * FROM pg_event_trigger_ddl_commands() LOOP
    INSERT INTO ddl_kaydi (olay, komut, nesne)
    VALUES (TG_EVENT, k.command_tag, k.object_type || ' ' || k.object_identity);
  END LOOP;
END
$$;

CREATE EVENT TRIGGER ddl_yaz ON ddl_command_end EXECUTE FUNCTION ddl_yaz();

CREATE TABLE kitaplar (isbn text PRIMARY KEY, ad text NOT NULL);
ALTER TABLE kitaplar ADD COLUMN fiyat numeric(8,2);
CREATE INDEX ON kitaplar (ad);

SELECT olay, komut, nesne FROM ddl_kaydi ORDER BY sira;

-- @example sql-drop
CREATE FUNCTION silinen_yaz() RETURNS event_trigger
LANGUAGE plpgsql
AS $$
DECLARE
  s record;
BEGIN
  FOR s IN SELECT * FROM pg_event_trigger_dropped_objects() LOOP
    INSERT INTO ddl_kaydi (olay, komut, nesne)
    VALUES (TG_EVENT, TG_TAG, s.object_type || ' ' || s.object_identity);
  END LOOP;
END
$$;

CREATE EVENT TRIGGER silinen_yaz ON sql_drop EXECUTE FUNCTION silinen_yaz();

CREATE TABLE eski_kampanyalar (id int PRIMARY KEY, ad text);
DELETE FROM ddl_kaydi;
DROP TABLE eski_kampanyalar;

SELECT olay, komut, nesne FROM ddl_kaydi WHERE nesne NOT LIKE '%pg_toast%' ORDER BY sira;

-- @example yasak
CREATE FUNCTION drop_yasak() RETURNS event_trigger
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION '% komutu bu veritabanında yasak', TG_TAG;
END
$$;

CREATE EVENT TRIGGER drop_yasak ON ddl_command_start
WHEN TAG IN ('DROP TABLE')
EXECUTE FUNCTION drop_yasak();

-- @example yasak-dene error
DROP TABLE kitaplar;

-- @example yasak-sonra
SELECT count(*) AS kitaplar_duruyor FROM pg_class WHERE relname = 'kitaplar';
SELECT evtname AS ad, evtevent AS olay, evttags AS komutlar, evtenabled AS durum
FROM pg_event_trigger ORDER BY evtname;

-- @example rewrite
CREATE FUNCTION yeniden_yazim() RETURNS event_trigger
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO ddl_kaydi (olay, komut, nesne)
  VALUES (TG_EVENT, TG_TAG,
          pg_event_trigger_table_rewrite_oid()::regclass::text
          || ' neden=' || pg_event_trigger_table_rewrite_reason());
END
$$;

CREATE EVENT TRIGGER yeniden_yazim ON table_rewrite EXECUTE FUNCTION yeniden_yazim();

INSERT INTO kitaplar SELECT 'isbn-' || g, 'Kitap ' || g, 100 FROM generate_series(1, 1000) g;
DELETE FROM ddl_kaydi;

ALTER TABLE kitaplar ADD COLUMN stok int DEFAULT 0;          -- no rewrite
ALTER TABLE kitaplar ALTER COLUMN fiyat TYPE numeric(10,2);  -- no rewrite
ALTER TABLE kitaplar ALTER COLUMN stok TYPE bigint;          -- rewrite

SELECT olay, komut, nesne FROM ddl_kaydi WHERE olay = 'table_rewrite' ORDER BY sira;

-- @example paylasimli
DELETE FROM ddl_kaydi;
CREATE ROLE kitapci_yeni;
CREATE SCHEMA arsiv;

SELECT olay, komut, nesne FROM ddl_kaydi ORDER BY sira;

-- @example sql-dil error
CREATE FUNCTION sql_tetik() RETURNS event_trigger
LANGUAGE sql AS $$ SELECT 1 $$;

-- @example yetki error
CREATE ROLE kitapci_stajyer;
GRANT CREATE ON SCHEMA public TO kitapci_stajyer;
SET ROLE kitapci_stajyer;
CREATE EVENT TRIGGER benim_tetigim ON ddl_command_end EXECUTE FUNCTION ddl_yaz();
