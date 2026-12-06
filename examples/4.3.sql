-- 4.3 Calling Functions
-- The docs' own function (concat_lower_or_upper) plus the Sayfa bookshop's
-- shelf-label function (etiket), which has many optional parameters.
-- scripts/build-visual-data.mjs runs this "kurulum" block too, so the
-- visual and the page use the very same function.

-- @example kurulum
CREATE FUNCTION concat_lower_or_upper(a text, b text, uppercase boolean DEFAULT false)
RETURNS text
AS
$$
 SELECT CASE
        WHEN $3 THEN UPPER($1 || ' ' || $2)
        ELSE LOWER($1 || ' ' || $2)
        END;
$$
LANGUAGE SQL IMMUTABLE STRICT;

CREATE FUNCTION etiket(kitap   text,
                       fiyat   numeric,
                       indirim int     DEFAULT 0,
                       para    text    DEFAULT 'TL',
                       buyuk   boolean DEFAULT false)
RETURNS text
AS
$$
  SELECT CASE WHEN buyuk THEN upper(kitap) ELSE kitap END
         || ' · ' || round(fiyat * (100 - indirim) / 100, 2) || ' ' || para
         || CASE WHEN indirim > 0 THEN ' (%' || indirim || ' indirim)' ELSE '' END;
$$
LANGUAGE SQL IMMUTABLE;

CREATE TABLE raf (kitap text, fiyat numeric(8,2));
INSERT INTO raf VALUES ('Dune', 250), ('Sefiller', 180), ('Simyacı', 120);

CREATE AGGREGATE toplam(deger numeric) (sfunc = numeric_add, stype = numeric);

SELECT pg_get_function_arguments('etiket'::regproc) AS parametreler;

-- ===== 4.3.1 Positional notation =====

-- @example dok-konumsal
SELECT concat_lower_or_upper('Hello', 'World', true);

-- @example dok-konumsal-varsayilan
SELECT concat_lower_or_upper('Hello', 'World');

-- @example eksik-zorunlu error
SELECT concat_lower_or_upper('Hello');

-- @example etiket-konumsal
SELECT etiket('Dune', 250)                   AS sade,
       etiket('Dune', 250, 10)               AS indirimli,
       etiket('Dune', 250, 0, 'TL', true)    AS sadece_buyuk;

-- @example konumsal-atlama error
SELECT etiket('Dune', 250, , , true);

-- @example default-kelimesi error
SELECT etiket('Dune', 250, DEFAULT, DEFAULT, true);

-- ===== 4.3.2 Named notation =====

-- @example dok-adli
SELECT concat_lower_or_upper(a => 'Hello', b => 'World');

-- @example dok-adli-sira
SELECT concat_lower_or_upper(a => 'Hello', b => 'World', uppercase => true) AS sira_1,
       concat_lower_or_upper(a => 'Hello', uppercase => true, b => 'World') AS sira_2,
       concat_lower_or_upper(a := 'Hello', uppercase := true, b := 'World') AS eski_yazilis;

-- @example etiket-adli
SELECT etiket(kitap => 'Dune', fiyat => 250, buyuk => true)  AS sadece_buyuk,
       etiket(fiyat => 250, para => 'EUR', kitap => 'Dune')  AS euro;

-- @example yanlis-ad error
SELECT concat_lower_or_upper(a => 'Hello', b => 'World', upper => true);

-- @example iki-kez error
SELECT concat_lower_or_upper(a => 'Hello', a => 'Hi', b => 'World');

-- @example adli-ve-konum-ayni error
SELECT concat_lower_or_upper('Hello', 'World', a => 'Hi');

-- ===== 4.3.3 Mixed notation =====

-- @example dok-karisik
SELECT concat_lower_or_upper('Hello', 'World', uppercase => true);

-- @example karisik-ters error
SELECT concat_lower_or_upper(a => 'Hello', 'World');

-- @example raf-etiketleri
SELECT kitap, etiket(kitap, fiyat, indirim => 10) AS kampanya_etiketi
FROM raf
ORDER BY kitap;

-- ===== Defaults and NULL =====

-- @example null-varsayilan-degil
SELECT concat_lower_or_upper('Hello', 'World')       AS atlandi,
       concat_lower_or_upper('Hello', 'World', NULL) AS null_verildi;

-- @example strict-null
SELECT concat_lower_or_upper('Hello', NULL) AS strict_sonuc,
       etiket('Dune', 250, buyuk => NULL)   AS strict_degil;

-- ===== Built-in functions with parameter names =====

-- @example make-interval
SELECT make_interval(0, 0, 0, 10, 3)        AS konumsal,
       make_interval(days => 10, hours => 3) AS adli;

-- @example parametre-adlari
SELECT pg_get_function_arguments('make_interval'::regproc) AS make_interval;

-- @example yerlesik-adsiz error
SELECT upper(text => 'dune');

-- ===== Aggregates =====

-- @example toplama-adli error
SELECT toplam(deger => fiyat) FROM raf;

-- @example toplama-konumsal
SELECT toplam(fiyat) FROM raf;

-- @example toplama-pencere
SELECT kitap, fiyat, toplam(deger => fiyat) OVER () AS raf_toplami
FROM raf
ORDER BY kitap;

-- ===== Parameter names are part of the interface =====

-- @example ad-degistirme error
CREATE OR REPLACE FUNCTION concat_lower_or_upper(metin1 text, b text, uppercase boolean DEFAULT false)
RETURNS text
AS $$ SELECT CASE WHEN $3 THEN UPPER($1 || ' ' || $2) ELSE LOWER($1 || ' ' || $2) END; $$
LANGUAGE SQL IMMUTABLE STRICT;
