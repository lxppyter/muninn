-- 8.14 JSON Types
-- Patili Veteriner: every patient has a name and a species, but the other
-- details depend on the species. They go into one jsonb column.

-- @example kurulum
CREATE TABLE hasta (
    hasta_no  integer PRIMARY KEY,
    ad        text NOT NULL,
    tur       text NOT NULL,
    ozellik   jsonb NOT NULL DEFAULT '{}'
);
INSERT INTO hasta VALUES
    (1, 'Pamuk',  'kedi',  '{"kisir": true, "kilo": 4.5}'),
    (2, 'Karabaş', 'köpek', '{"irk": "kangal", "kilo": 52, "asilar": ["kuduz", "karma"]}'),
    (3, 'Limon',  'kuş',   '{"kanat_kirpik": false, "kilo": 0.04}'),
    (4, 'Duman',  'kedi',  '{"kisir": false, "kilo": 6}');

-- @example okuma
SELECT ad,
       ozellik -> 'asilar'      AS asilar_json,
       ozellik ->> 'irk'        AS irk_metin,
       ozellik -> 'asilar' ->> 0 AS ilk_asi
FROM hasta WHERE hasta_no = 2;

-- @example icerme
SELECT ad FROM hasta
WHERE ozellik @> '{"kisir": true}'
ORDER BY hasta_no;

-- @example metin-karsilastirma
SELECT ad, ozellik ->> 'kilo' AS kilo
FROM hasta
WHERE ozellik ->> 'kilo' > '10'
ORDER BY hasta_no;

-- @example sayi-karsilastirma
SELECT ad, (ozellik ->> 'kilo')::numeric AS kilo
FROM hasta
WHERE (ozellik ->> 'kilo')::numeric > 10
ORDER BY hasta_no;

-- @example json-jsonb
SELECT '{"kilo": 4.5,  "ad": "Pamuk", "kilo": 5}'::json  AS json_hali,
       '{"kilo": 4.5,  "ad": "Pamuk", "kilo": 5}'::jsonb AS jsonb_hali;

-- @example indeks
CREATE INDEX hasta_ozellik_gin ON hasta USING gin (ozellik);
SET enable_seqscan = off;
EXPLAIN (COSTS OFF)
SELECT ad FROM hasta WHERE ozellik @> '{"kisir": true}';
RESET enable_seqscan;

-- @example boyut
CREATE TABLE hasta_json AS SELECT ozellik::json AS ozellik FROM hasta;
SELECT (SELECT pg_column_size(ozellik) FROM hasta WHERE hasta_no = 2) AS jsonb_bayt,
       (SELECT pg_column_size(ozellik) FROM hasta_json
        WHERE ozellik ->> 'irk' = 'kangal')                           AS json_bayt;
