-- 36.12 User-Defined Aggregates
-- Market: chained discounts are multiplied, so a product aggregate is
-- needed. sfunc/stype, NULL initcond with a strict sfunc, initcond, a final
-- function with an array state, and the aggregate as a window function.

-- @example kurulum
CREATE TABLE indirimler (
  urun   text NOT NULL,
  sira   int  NOT NULL,
  carpan numeric(4,2)            -- 0.90 = %10 off; NULL = not decided yet
);
INSERT INTO indirimler VALUES
  ('çay',    1, 0.90), ('çay',    2, 0.95), ('çay',    3, NULL),
  ('kahve',  1, 0.80), ('kahve',  2, 0.50),
  ('şeker',  1, NULL);

-- @example carpim
CREATE AGGREGATE carpim(numeric) (
  sfunc = numeric_mul,
  stype = numeric
);

SELECT urun, carpim(carpan) AS toplam_carpan
FROM indirimler
GROUP BY urun
ORDER BY urun;

-- @example initcond
CREATE AGGREGATE carpim1(numeric) (
  sfunc = numeric_mul,
  stype = numeric,
  initcond = '1'
);

SELECT urun, carpim(carpan) AS initcond_yok, carpim1(carpan) AS initcond_1
FROM indirimler
GROUP BY urun
ORDER BY urun;

-- @example final
CREATE FUNCTION geo_adim(durum numeric[], x numeric) RETURNS numeric[]
LANGUAGE sql IMMUTABLE STRICT
AS $$ SELECT ARRAY[durum[1] * x, durum[2] + 1] $$;

CREATE FUNCTION geo_son(durum numeric[]) RETURNS numeric
LANGUAGE sql IMMUTABLE
AS $$ SELECT CASE WHEN durum[2] = 0 THEN NULL
                  ELSE round(power(durum[1], 1 / durum[2]), 4) END $$;

CREATE AGGREGATE ortalama_carpan(numeric) (
  sfunc     = geo_adim,
  stype     = numeric[],
  finalfunc = geo_son,
  initcond  = '{1,0}'
);

SELECT urun, ortalama_carpan(carpan) AS adim_basina
FROM indirimler
GROUP BY urun
ORDER BY urun;

-- @example pencere
SELECT urun, sira, carpan,
       carpim(carpan) OVER (PARTITION BY urun ORDER BY sira) AS buraya_kadar
FROM indirimler
WHERE urun IN ('çay', 'kahve')
ORDER BY urun, sira;
