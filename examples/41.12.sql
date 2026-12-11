-- 41.12 Tips for Developing in PL/pgSQL
-- Veteriner: patients. Single quotes vs dollar quoting, and the extra
-- checks: shadowed_variables, strict_multi_assignment, too_many_rows.

-- @example kurulum
CREATE TABLE hastalar (id int PRIMARY KEY, ad text NOT NULL, tur text NOT NULL, kilo numeric(5,1));
INSERT INTO hastalar VALUES (1, 'Pamuk', 'kedi', 4.2), (2, 'Karabaş', 'köpek', 31.0), (3, 'Tarçın', 'kedi', 5.1);

-- @example tirnak
CREATE FUNCTION selam_tek(p_ad text) RETURNS text
LANGUAGE plpgsql
AS 'BEGIN RETURN ''Geçmiş olsun, '' || p_ad || ''!''; END';

CREATE FUNCTION selam_dolar(p_ad text) RETURNS text
LANGUAGE plpgsql
AS $$BEGIN RETURN 'Geçmiş olsun, ' || p_ad || '!'; END$$;

SELECT selam_tek('Pamuk') AS tek_tirnak, selam_dolar('Pamuk') AS dolar;

-- @example golge
SET plpgsql.extra_warnings TO 'shadowed_variables';

CREATE FUNCTION kilo_farki(kilo numeric) RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
  kilo numeric := 0;
BEGIN
  RETURN kilo;
END
$$;

SELECT kilo_farki(4.2);

-- @example coklu-atama
SET plpgsql.extra_warnings TO 'strict_multi_assignment';

CREATE FUNCTION hasta_ozet(p_id int) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  v_ad text;
  v_tur text;
BEGIN
  SELECT ad INTO v_ad, v_tur FROM hastalar WHERE id = p_id;
  RETURN v_ad || ' (' || COALESCE(v_tur, 'tür yok') || ')';
END
$$;

SELECT hasta_ozet(1);

-- @example cok-satir tek-tek error
CREATE FUNCTION kedi_kilosu() RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
  k numeric;
BEGIN
  SELECT kilo INTO k FROM hastalar WHERE tur = 'kedi';
  RETURN k;
END
$$;

SELECT kedi_kilosu() AS kontrolsuz;
SET plpgsql.extra_errors TO 'too_many_rows';
SELECT kedi_kilosu() AS kontrollu;
