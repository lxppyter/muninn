-- 41.2 Structure of PL/pgSQL
-- Hızlı Kargo: block structure, labels, nested blocks that mask a variable,
-- the hidden outer block named after the function, a semicolon after
-- BEGIN, and BEGIN/END that do not control transactions.

-- @example kurulum
CREATE TABLE gonderiler (id int PRIMARY KEY, durum text NOT NULL);
INSERT INTO gonderiler VALUES (1, 'yolda'), (2, 'yolda');

-- @example bloklar
CREATE FUNCTION blok_ornegi() RETURNS integer
LANGUAGE plpgsql
AS $$
<< disblok >>
DECLARE
  adet integer := 30;
BEGIN
  RAISE NOTICE 'Dış blok: adet = %', adet;        -- 30
  adet := 50;
  --
  -- Create a subblock
  --
  DECLARE
    adet integer := 80;
  BEGIN
    RAISE NOTICE 'İç blok: adet = %', adet;       -- 80
    RAISE NOTICE 'Dış bloğun adet''i = %', disblok.adet;  -- 50
  END;

  RAISE NOTICE 'Dış blok: adet = %', adet;        -- 50
  RETURN adet;
END disblok;
$$;

SELECT blok_ornegi();

-- @example gizli-blok
CREATE FUNCTION teslim_say(durum text) RETURNS bigint
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN (SELECT count(*) FROM gonderiler g WHERE g.durum = teslim_say.durum);
END
$$;

SELECT teslim_say('yolda');

-- @example noktali-virgul error
CREATE FUNCTION hatali() RETURNS int
LANGUAGE plpgsql
AS $$
BEGIN;
  RETURN 1;
END
$$;

-- @example islem-degil
CREATE FUNCTION teslim_et(p_id int) RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE gonderiler SET durum = 'teslim edildi' WHERE id = p_id;
END
$$;

BEGIN;
SELECT teslim_et(1);
SELECT id, durum FROM gonderiler ORDER BY id;
ROLLBACK;

SELECT id, durum FROM gonderiler ORDER BY id;
