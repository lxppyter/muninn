-- 15.4 Parallel Safety
-- Martı Otel: 2,000,000 reservations. A report uses the hotel's own price
-- function. Why does the plan stop being parallel, and what is safe to mark?

-- @example kurulum
CREATE TABLE rezervasyonlar (
  id     bigint PRIMARY KEY,
  oda_no int NOT NULL,
  tutar  numeric(10,2) NOT NULL
);
INSERT INTO rezervasyonlar
SELECT g, 100 + g % 400, 1000 + g % 9000 FROM generate_series(1, 2000000) AS g;
ANALYZE rezervasyonlar;
CREATE FUNCTION kdv_dahil(tutar numeric) RETURNS numeric
LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  RETURN round(tutar * 1.20, 2);
END $$;
SELECT pg_size_pretty(pg_table_size('rezervasyonlar')) AS boyut;

-- @example yerlesik
EXPLAIN (COSTS OFF)
SELECT sum(round(tutar * 1.20, 2)) FROM rezervasyonlar;

-- @example varsayilan
EXPLAIN (COSTS OFF)
SELECT sum(kdv_dahil(tutar)) FROM rezervasyonlar;

-- @example etiket
SELECT oid::regprocedure AS fonksiyon, proparallel FROM pg_proc
WHERE oid IN ('kdv_dahil(numeric)'::regprocedure, 'round(numeric,integer)'::regprocedure,
              'random()'::regprocedure, 'nextval(regclass)'::regprocedure)
ORDER BY proparallel DESC, 1;

-- @example guvenli
ALTER FUNCTION kdv_dahil(numeric) PARALLEL SAFE;
EXPLAIN (COSTS OFF)
SELECT sum(kdv_dahil(tutar)) FROM rezervasyonlar;

-- @example kisitli
EXPLAIN (COSTS OFF)
SELECT sum(tutar) FROM rezervasyonlar WHERE random() < 0.5;

-- @example yalan-kurulum
CREATE TABLE fiyat_log (tutar numeric);
CREATE FUNCTION kdv_logla(tutar numeric) RETURNS numeric
LANGUAGE plpgsql PARALLEL SAFE AS $$
BEGIN
  INSERT INTO fiyat_log VALUES (tutar);
  RETURN round(tutar * 1.20, 2);
END $$;

-- @example yalan error
SELECT sum(kdv_logla(tutar)) FROM rezervasyonlar;
