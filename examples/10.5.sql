-- 10.5 Type Conversion: UNION, CASE, and Related Constructs
-- Patili Veteriner: one "upcoming work" list built from appointments and
-- vaccinations, whose columns have different types.

-- @example kurulum
SET TIME ZONE 'Europe/Istanbul';
CREATE TABLE randevular (hasta text, zaman timestamptz, ucret numeric(8,2));
CREATE TABLE asilar     (hasta text, gun date, ucret integer, doz smallint);
INSERT INTO randevular VALUES ('Pamuk', '2026-12-08 10:30+03', 300.00),
                              ('Duman', '2026-12-09 15:00+03', 450.50);
INSERT INTO asilar VALUES ('Karabaş', '2026-12-08', 400, 2),
                          ('Boncuk',  '2026-12-10', 350, 1);
SELECT 'hazır' AS durum;

-- @example union
SELECT hasta, zaman AS ne_zaman, ucret FROM randevular
UNION ALL
SELECT hasta, gun, ucret FROM asilar
ORDER BY ne_zaman;

-- @example union-tipler
SELECT pg_typeof(ne_zaman) AS ne_zaman, pg_typeof(ucret) AS ucret
FROM (SELECT zaman AS ne_zaman, ucret FROM randevular
      UNION ALL
      SELECT gun, ucret FROM asilar) AS t
LIMIT 1;

-- @example union-hata error
SELECT hasta, ucret FROM randevular
UNION ALL
SELECT hasta, doz::text FROM asilar;

-- @example case-sabit error
SELECT hasta,
       CASE WHEN doz > 1 THEN doz ELSE 'ilk doz' END AS bilgi
FROM asilar;

-- @example case-dogru
SELECT hasta,
       CASE WHEN doz > 1 THEN doz::text || '. doz' ELSE 'ilk doz' END AS bilgi
FROM asilar
ORDER BY hasta;

-- @example values
SELECT pg_typeof(column1) AS tip, column1
FROM (VALUES (1), (2.5), (3)) AS t;

-- @example null-zincir error
SELECT NULL AS indirim
UNION SELECT NULL
UNION SELECT 10;

-- @example null-dogru
SELECT NULL::integer AS indirim
UNION SELECT NULL
UNION SELECT 10;
