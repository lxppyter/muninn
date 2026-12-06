-- 9.2 Comparison Functions and Operators
-- Cüzdan: daily transaction reports and a check for changed card limits.
-- Two classic traps: BETWEEN with timestamps, and = / <> with NULL.

-- @example kurulum
SET TIME ZONE 'Europe/Istanbul';
CREATE TABLE islem (
    islem_no  integer PRIMARY KEY,
    zaman     timestamptz NOT NULL,
    tutar     numeric(10,2) NOT NULL
);
INSERT INTO islem VALUES
    (1, '2026-12-05 09:00', 120.00),
    (2, '2026-12-05 23:30',  45.50),
    (3, '2026-12-06 00:00', 300.00),
    (4, '2026-12-06 10:15',  80.00);

-- @example between
SELECT islem_no, zaman
FROM islem
WHERE zaman BETWEEN '2026-12-05' AND '2026-12-06'
ORDER BY islem_no;

-- @example yari-acik
SELECT islem_no, zaman
FROM islem
WHERE zaman >= '2026-12-05' AND zaman < '2026-12-06'
ORDER BY islem_no;

-- @example null-esitlik
SELECT NULL = NULL      AS esit_mi,
       NULL <> 5        AS farkli_mi,
       NULL IS NULL     AS is_null,
       NULL IS DISTINCT FROM NULL AS distinct_mi;

-- @example limit-kurulum
CREATE TABLE limit_degisim (
    kullanici   text PRIMARY KEY,
    eski_limit  numeric(10,2),
    yeni_limit  numeric(10,2)
);
INSERT INTO limit_degisim VALUES
    ('ayse',   5000, 7500),
    ('mehmet', 3000, 3000),
    ('zeynep', NULL, 2000),
    ('can',    1000, NULL);

-- @example esit-degil
SELECT kullanici FROM limit_degisim
WHERE eski_limit <> yeni_limit
ORDER BY kullanici;

-- @example distinct-from
SELECT kullanici, eski_limit, yeni_limit FROM limit_degisim
WHERE eski_limit IS DISTINCT FROM yeni_limit
ORDER BY kullanici;
