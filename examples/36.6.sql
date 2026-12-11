-- 36.6 Function Overloading
-- Hızlı Kargo: one name, several argument lists; how PostgreSQL picks one,
-- and where it cannot decide or picks something surprising.

-- @example kurulum
CREATE TABLE gonderiler (id int PRIMARY KEY, agirlik numeric(6,2) NOT NULL, sehir text NOT NULL);
INSERT INTO gonderiler VALUES (1, 2.5, 'İzmir'), (2, 12.0, 'Van'), (3, 0.8, 'Ankara');

-- @example ucret
CREATE FUNCTION ucret(kg numeric) RETURNS numeric
LANGUAGE sql AS $$ SELECT 50 + kg * 10 $$;

CREATE FUNCTION ucret(kg numeric, sehir text) RETURNS numeric
LANGUAGE sql AS $$ SELECT 50 + kg * 10 + CASE WHEN sehir = 'Van' THEN 40 ELSE 0 END $$;

SELECT id, ucret(agirlik) AS sehirsiz, ucret(agirlik, sehir) AS sehirli
FROM gonderiler ORDER BY id;

-- @example imzalar
SELECT p.oid::regprocedure AS imza
FROM pg_proc p
WHERE p.proname = 'ucret'
ORDER BY 1::text;

-- @example belirsiz
CREATE FUNCTION test(int, real) RETURNS text
LANGUAGE sql AS $$ SELECT 'test(int, real)' $$;
CREATE FUNCTION test(smallint, double precision) RETURNS text
LANGUAGE sql AS $$ SELECT 'test(smallint, double precision)' $$;

SELECT test(1, 1.5);

-- @example default-cakisma error
CREATE FUNCTION indirim(tutar numeric) RETURNS numeric
LANGUAGE sql AS $$ SELECT tutar * 0.9 $$;
CREATE FUNCTION indirim(tutar numeric, oran numeric DEFAULT 0.1) RETURNS numeric
LANGUAGE sql AS $$ SELECT tutar * (1 - oran) $$;

SELECT indirim(100);

-- @example out-imza error
CREATE FUNCTION hacim(int, OUT litre numeric)
LANGUAGE sql AS $$ SELECT $1 * 1.5 $$;
CREATE FUNCTION hacim(int) RETURNS numeric
LANGUAGE sql AS $$ SELECT $1 * 2.0 $$;

-- @example kolon-adi
CREATE FUNCTION agirlik(g gonderiler) RETURNS numeric
LANGUAGE sql AS $$ SELECT g.agirlik * 1000 $$;   -- grams

SELECT g.agirlik AS nokta_ile, agirlik(g) AS fonksiyon_gibi, public.agirlik(g) AS sema_ile
FROM gonderiler g WHERE id = 1;

-- @example variadic
CREATE FUNCTION toplam(numeric) RETURNS text
LANGUAGE sql AS $$ SELECT 'tek parametreli' $$;
CREATE FUNCTION toplam(VARIADIC numeric[]) RETURNS text
LANGUAGE sql AS $$ SELECT 'variadic' $$;

SELECT toplam(10.1) AS bir_deger, toplam(10.1, 2) AS iki_deger;
