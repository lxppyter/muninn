-- 36.5 Query Language (SQL) Functions
-- Cüzdan: functions over hesaplar and transferler. The last statement's
-- result is returned; only its first row unless SETOF; argument names lose
-- to column names; OUT parameters, VARIADIC, DEFAULT, SETOF, RETURNS TABLE,
-- LATERAL, polymorphic types.

-- @example kurulum
CREATE TABLE hesaplar (id int PRIMARY KEY, sahip text NOT NULL, bakiye numeric(12,2) NOT NULL);
INSERT INTO hesaplar VALUES (1, 'Ayşe', 1250.00), (2, 'Mehmet', 80.50), (3, 'Zeynep', 0.00);
CREATE TABLE transferler (
  id       int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  gonderen int NOT NULL REFERENCES hesaplar,
  alici    int NOT NULL REFERENCES hesaplar,
  tutar    numeric(12,2) NOT NULL
);
INSERT INTO transferler (gonderen, alici, tutar)
VALUES (1, 2, 100), (1, 3, 40), (2, 3, 15.50), (1, 3, 60);

-- @example son-komut
CREATE FUNCTION toplam_para() RETURNS numeric
LANGUAGE sql
AS $$
  SELECT count(*) FROM hesaplar;      -- runs, but its result is thrown away
  SELECT sum(bakiye) FROM hesaplar;   -- the last query is the result
$$;

SELECT toplam_para();

-- @example ilk-satir
CREATE FUNCTION bir_alici(p_gonderen int) RETURNS int
LANGUAGE sql
AS $$ SELECT alici FROM transferler WHERE gonderen = p_gonderen $$;

CREATE FUNCTION son_alici(p_gonderen int) RETURNS int
LANGUAGE sql
AS $$ SELECT alici FROM transferler WHERE gonderen = p_gonderen ORDER BY id DESC $$;

SELECT bir_alici(1) AS sirasiz, son_alici(1) AS sirali, son_alici(3) AS transferi_yok;

-- @example isim-cakismasi
CREATE FUNCTION bakiyesi(sahip text) RETURNS numeric
LANGUAGE sql
AS $$ SELECT bakiye FROM hesaplar WHERE sahip = sahip ORDER BY id $$;

CREATE FUNCTION bakiyesi_dogru(sahip text) RETURNS numeric
LANGUAGE sql
AS $$ SELECT bakiye FROM hesaplar WHERE hesaplar.sahip = bakiyesi_dogru.sahip $$;

SELECT bakiyesi('Zeynep') AS yanlis, bakiyesi_dogru('Zeynep') AS dogru;

-- @example numara
CREATE FUNCTION topla(int, int) RETURNS int
LANGUAGE sql
AS $$ SELECT $1 + $2 $$;

SELECT topla(2, 3);

-- @example tablo-adi error
CREATE FUNCTION satir_say(tablo text) RETURNS bigint
LANGUAGE sql
AS $$ SELECT count(*) FROM tablo $$;

-- @example donusum
CREATE FUNCTION yarisi(x int) RETURNS numeric
LANGUAGE sql
AS $$ SELECT x / 2 $$;

SELECT yarisi(5);

-- @example bilesik
CREATE FUNCTION en_zengin() RETURNS hesaplar
LANGUAGE sql
AS $$ SELECT * FROM hesaplar ORDER BY bakiye DESC LIMIT 1 $$;

SELECT en_zengin() AS tek_deger;
SELECT * FROM en_zengin();
SELECT (en_zengin()).sahip;

-- @example bilesik-sira error
CREATE FUNCTION bozuk() RETURNS hesaplar
LANGUAGE sql
AS $$ SELECT sahip, id, bakiye FROM hesaplar LIMIT 1 $$;

-- @example out
CREATE FUNCTION hesap_ozeti(p_id int, OUT giden numeric, OUT gelen numeric)
LANGUAGE sql
AS $$
  SELECT coalesce(sum(tutar) FILTER (WHERE gonderen = p_id), 0),
         coalesce(sum(tutar) FILTER (WHERE alici = p_id), 0)
  FROM transferler
$$;

SELECT * FROM hesap_ozeti(1);

-- @example variadic
CREATE FUNCTION en_kucuk(VARIADIC sayilar numeric[]) RETURNS numeric
LANGUAGE sql
AS $$ SELECT min(s) FROM unnest(sayilar) AS s $$;

SELECT en_kucuk(40, 15.50, 100) AS liste,
       en_kucuk(VARIADIC ARRAY[40, 15.50, 100]) AS dizi;

-- @example variadic-bos error
SELECT en_kucuk();

-- @example default
CREATE FUNCTION komisyon(tutar numeric, oran numeric DEFAULT 0.01, en_az numeric DEFAULT 1)
RETURNS numeric
LANGUAGE sql
AS $$ SELECT greatest(round(tutar * oran, 2), en_az) $$;

SELECT komisyon(500) AS iki_varsayilan,
       komisyon(500, 0.02) AS bir_varsayilan,
       komisyon(500, en_az => 10) AS isimle;

-- @example default-sira error
CREATE FUNCTION hatali(oran numeric DEFAULT 0.01, tutar numeric) RETURNS numeric
LANGUAGE sql
AS $$ SELECT tutar * oran $$;

-- @example setof
CREATE FUNCTION gonderdikleri(p_id int) RETURNS SETOF transferler
LANGUAGE sql
AS $$ SELECT * FROM transferler WHERE gonderen = p_id ORDER BY id $$;

SELECT * FROM gonderdikleri(1);

-- @example returns-table
CREATE FUNCTION hareketler(p_id int)
RETURNS TABLE (karsi_taraf text, yon text, tutar numeric)
LANGUAGE sql
AS $$
  SELECT h.sahip, CASE WHEN t.gonderen = p_id THEN 'giden' ELSE 'gelen' END, t.tutar
  FROM transferler t
  JOIN hesaplar h ON h.id = CASE WHEN t.gonderen = p_id THEN t.alici ELSE t.gonderen END
  WHERE p_id IN (t.gonderen, t.alici)
  ORDER BY t.id
$$;

SELECT * FROM hareketler(2);

-- @example lateral
SELECT h.sahip, x.karsi_taraf, x.yon, x.tutar
FROM hesaplar h, LATERAL hareketler(h.id) AS x
WHERE h.id IN (2, 3)
ORDER BY h.id, x.yon, x.tutar;

-- @example returning
CREATE FUNCTION hepsine_bonus() RETURNS numeric
LANGUAGE sql
AS $$ UPDATE hesaplar SET bakiye = bakiye + 10 RETURNING bakiye $$;

SELECT hepsine_bonus() AS donen;
SELECT id, bakiye FROM hesaplar ORDER BY id;

-- @example polimorfik
CREATE FUNCTION ilk_dolu(a anyelement, b anyelement) RETURNS anyelement
LANGUAGE sql
AS $$ SELECT coalesce(a, b) $$;

SELECT ilk_dolu(NULL::int, 7) AS sayi, ilk_dolu(NULL::text, 'yok') AS metin;

-- @example polimorfik-hata error
SELECT ilk_dolu(1, 2.5);
