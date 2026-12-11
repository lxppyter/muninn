-- 41.3 Declarations
-- Hızlı Kargo: variable declarations (DEFAULT, CONSTANT, NOT NULL), defaults
-- evaluated each time the block is entered, OUT parameters, %TYPE,
-- %ROWTYPE, RECORD, and $0 for polymorphic results.

-- @example kurulum
CREATE TABLE gonderiler (
  id       int PRIMARY KEY,
  alici    text NOT NULL,
  agirlik  numeric(6,2) NOT NULL,
  ucret    numeric(8,2) NOT NULL
);
INSERT INTO gonderiler VALUES (1, 'Ayşe', 2.5, 52.50), (2, 'Mehmet', 12.0, 168.00);

-- @example degiskenler
CREATE FUNCTION tanim_ornegi() RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  adet     integer DEFAULT 32;
  sube     text := 'Konak';
  kdv      CONSTANT numeric := 0.20;
  bos      numeric;                 -- no default: NULL
  x        integer := 1;
  y        integer := x + 1;        -- may use an earlier variable
BEGIN
  RETURN format('adet=%s sube=%s kdv=%s bos=%s y=%s', adet, sube, kdv, bos, y);
END
$$;

SELECT tanim_ornegi();

-- @example sabit error
CREATE FUNCTION sabit_degistir() RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
  kdv CONSTANT numeric := 0.20;
BEGIN
  kdv := 0.18;
  RETURN kdv;
END
$$;

-- @example not-null error
CREATE FUNCTION bos_olamaz() RETURNS int
LANGUAGE plpgsql
AS $$
DECLARE
  adet integer NOT NULL := 1;
BEGIN
  adet := NULL;
  RETURN adet;
END
$$;

SELECT bos_olamaz();

-- @example her-giriste
CREATE FUNCTION her_giriste() RETURNS SETOF integer
LANGUAGE plpgsql
AS $$
BEGIN
  FOR i IN 1..3 LOOP
    DECLARE
      sayac integer := 0;           -- set again every time the block is entered
    BEGIN
      sayac := sayac + i;
      RETURN NEXT sayac;
    END;
  END LOOP;
END
$$;

SELECT * FROM her_giriste();

-- @example out
CREATE FUNCTION gonderi_ozeti(p_id int, OUT kdvsiz numeric, OUT kdvli numeric)
LANGUAGE plpgsql
AS $$
BEGIN
  SELECT ucret INTO kdvsiz FROM gonderiler WHERE id = p_id;
  kdvli := round(kdvsiz * 1.20, 2);
END
$$;

SELECT * FROM gonderi_ozeti(2);

-- @example type-rowtype
CREATE FUNCTION etiket(p_id gonderiler.id%TYPE) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  g     gonderiler%ROWTYPE;
  agir  gonderiler.agirlik%TYPE;
BEGIN
  SELECT * INTO g FROM gonderiler WHERE id = p_id;
  agir := g.agirlik;
  RETURN format('#%s %s (%s kg, %s TL)', g.id, g.alici, agir, g.ucret);
END
$$;

SELECT etiket(1), etiket(2);

-- @example type-degisir
ALTER TABLE gonderiler ALTER COLUMN agirlik TYPE numeric(8,3);
UPDATE gonderiler SET agirlik = 2.375 WHERE id = 1;
SELECT etiket(1);

-- @example record
CREATE FUNCTION record_ornegi() RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  r record;
  sonuc text := '';
BEGIN
  SELECT id, alici INTO r FROM gonderiler WHERE id = 1;
  sonuc := sonuc || r.alici;
  SELECT count(*) AS adet, sum(ucret) AS toplam INTO r FROM gonderiler;
  sonuc := sonuc || ' | ' || r.adet || ' gönderi, ' || r.toplam || ' TL';
  RETURN sonuc;
END
$$;

SELECT record_ornegi();

-- @example record-bos error
CREATE FUNCTION record_bos() RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  r record;
BEGIN
  RETURN r.alici;
END
$$;

SELECT record_bos();

-- @example polimorfik
CREATE FUNCTION uc_topla(v1 anycompatible, v2 anycompatible, v3 anycompatible)
RETURNS anycompatible
LANGUAGE plpgsql
AS $$
DECLARE
  sonuc ALIAS FOR $0;
BEGIN
  sonuc := v1 + v2 + v3;
  RETURN sonuc;
END
$$;

SELECT uc_topla(1, 2, 3) AS tamsayi, uc_topla(1, 2, 4.7) AS ondalik;
