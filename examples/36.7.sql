-- 36.7 Function Volatility Categories
-- Hızlı Kargo: VOLATILE, STABLE, IMMUTABLE; what the planner does with each,
-- what each function sees, and what goes wrong with a wrong label.

-- @example kurulum
CREATE TABLE gonderiler (
  id          int PRIMARY KEY,
  sube        int NOT NULL,
  teslim      timestamptz NOT NULL
);
INSERT INTO gonderiler
SELECT g, g % 50, timestamptz '2026-03-01 00:00+03' + g * interval '7 minutes'
FROM generate_series(1, 20000) AS g;
ANALYZE gonderiler;

-- @example varsayilan
CREATE FUNCTION sube_kodu(int) RETURNS text
LANGUAGE sql AS $$ SELECT 'S' || lpad($1::text, 3, '0') $$;

SELECT DISTINCT proname AS fonksiyon, provolatile AS kategori
FROM pg_proc
WHERE proname IN ('sube_kodu', 'upper', 'now', 'random', 'to_char')
ORDER BY provolatile, proname;

-- @example katlama
EXPLAIN (COSTS OFF) SELECT * FROM gonderiler WHERE id = 2 + 2;

-- @example indeks
CREATE FUNCTION son_id_v() RETURNS int LANGUAGE plpgsql VOLATILE AS $$ BEGIN RETURN 19990; END $$;
CREATE FUNCTION son_id_s() RETURNS int LANGUAGE plpgsql STABLE   AS $$ BEGIN RETURN 19990; END $$;

EXPLAIN (COSTS OFF) SELECT * FROM gonderiler WHERE id > son_id_v();
EXPLAIN (COSTS OFF) SELECT * FROM gonderiler WHERE id > son_id_s();

-- @example gorunurluk
CREATE TABLE sayim (adim int, volatile_gordu bigint, stable_gordu bigint);
CREATE FUNCTION say_v() RETURNS bigint LANGUAGE sql VOLATILE AS $$ SELECT count(*) FROM sayim $$;
CREATE FUNCTION say_s() RETURNS bigint LANGUAGE sql STABLE   AS $$ SELECT count(*) FROM sayim $$;

INSERT INTO sayim SELECT g, say_v(), say_s() FROM generate_series(1, 4) AS g;
SELECT * FROM sayim ORDER BY adim;

-- @example stable-update error
CREATE FUNCTION teslim_et(int) RETURNS void
LANGUAGE sql STABLE
AS $$ UPDATE gonderiler SET teslim = now() WHERE id = $1 $$;

SELECT teslim_et(1);

-- @example indeks-ifadesi error
CREATE FUNCTION gun_s(timestamptz) RETURNS date
LANGUAGE sql STABLE AS $$ SELECT $1::date $$;

CREATE INDEX ON gonderiler (gun_s(teslim));

-- @example yanlis-etiket tek-tek
CREATE FUNCTION gun(timestamptz) RETURNS date
LANGUAGE sql IMMUTABLE AS $$ SELECT $1::date $$;   -- wrong: depends on TimeZone
SET TimeZone = 'Europe/Istanbul';
CREATE INDEX gonderiler_gun_idx ON gonderiler (gun(teslim));
SET TimeZone = 'UTC';
SET enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT count(*) FROM gonderiler WHERE gun(teslim) = '2026-03-01';
SELECT count(*) AS indeksle FROM gonderiler WHERE gun(teslim) = '2026-03-01';
SET enable_seqscan = on;
SET enable_indexscan = off;
SET enable_bitmapscan = off;
SELECT count(*) AS indekssiz FROM gonderiler WHERE gun(teslim) = '2026-03-01';
RESET ALL;
