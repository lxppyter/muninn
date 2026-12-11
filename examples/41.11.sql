-- 41.11 PL/pgSQL under the Hood
-- Kitapçı: stock. Variable vs column name conflicts, qualifying names,
-- #variable_conflict use_column, variables carry only data values,
-- and the 'now' literal frozen by plan caching.

-- @example kurulum
CREATE TABLE kitaplar (id int PRIMARY KEY, baslik text NOT NULL, stok int NOT NULL);
INSERT INTO kitaplar VALUES (1, 'Tutunamayanlar', 2), (2, 'Kürk Mantolu Madonna', 14), (3, 'İnce Memed', 4);

-- @example belirsiz error
CREATE FUNCTION azalanlar(stok int) RETURNS SETOF text
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY SELECT baslik FROM kitaplar WHERE stok < stok ORDER BY id;
END
$$;

SELECT * FROM azalanlar(5);

-- @example nitelikli
CREATE FUNCTION azalanlar(stok int) RETURNS SETOF text
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY SELECT k.baslik FROM kitaplar k WHERE k.stok < azalanlar.stok ORDER BY k.id;
END
$$;

SELECT * FROM azalanlar(5);

-- @example use-column
CREATE FUNCTION azalanlar_sessiz(stok int) RETURNS SETOF text
LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
  RETURN QUERY SELECT baslik FROM kitaplar WHERE stok < stok ORDER BY id;
END
$$;

SELECT count(*) AS satir FROM azalanlar_sessiz(5);

-- @example tablo-degisken error
CREATE FUNCTION say(tablo text) RETURNS bigint
LANGUAGE plpgsql
AS $$
DECLARE
  n bigint;
BEGIN
  SELECT count(*) INTO n FROM tablo;
  RETURN n;
END
$$;

SELECT say('kitaplar');

-- @example now tek-tek
CREATE TABLE satis_kaydi (fonksiyon text, zaman timestamptz);

CREATE FUNCTION kaydet_sabit() RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO satis_kaydi VALUES ('sabit', 'now');
END
$$;

CREATE FUNCTION kaydet_now() RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO satis_kaydi VALUES ('now()', now());
END
$$;

SELECT kaydet_sabit(), kaydet_now();
SELECT pg_sleep(0.05);
SELECT kaydet_sabit(), kaydet_now();
SELECT pg_sleep(0.05);
SELECT kaydet_sabit(), kaydet_now();
SELECT fonksiyon, count(*) AS satir, count(DISTINCT zaman) AS farkli_zaman
FROM satis_kaydi GROUP BY fonksiyon ORDER BY fonksiyon;
