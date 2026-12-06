-- 9.1 Logical Operators
-- Patili Veteriner: each pet has two vaccines. Some records are not known
-- yet (NULL). AND, OR and NOT use three-valued logic: true, false, unknown.

-- @example dogruluk-tablosu
SELECT a, b, a AND b AS ve, a OR b AS veya, NOT a AS degil_a
FROM (VALUES (true), (false), (NULL::boolean)) AS x(a)
CROSS JOIN (VALUES (true), (false), (NULL::boolean)) AS y(b)
ORDER BY a DESC NULLS LAST, b DESC NULLS LAST;

-- @example kurulum
CREATE TABLE hasta (
    ad      text PRIMARY KEY,
    kuduz   boolean,
    karma   boolean
);
INSERT INTO hasta VALUES
    ('Pamuk',   true,  true),
    ('Karabaş', true,  false),
    ('Limon',   true,  NULL),
    ('Duman',   NULL,  false);

-- @example eksik-not
SELECT ad FROM hasta
WHERE NOT (kuduz AND karma)
ORDER BY ad;

-- @example eksik-is-not-true
SELECT ad, kuduz AND karma AS ikisi_tam
FROM hasta
WHERE (kuduz AND karma) IS NOT TRUE
ORDER BY ad;
