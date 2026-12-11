-- 41.7 Cursors
-- Mimar: drawings of projects. Bound cursors with arguments, FETCH and
-- FOUND, SCROLL vs NO SCROLL, UPDATE ... WHERE CURRENT OF, returning a
-- cursor to the caller, and cursors closing at transaction end.

-- @example kurulum
CREATE TABLE cizimler (
  id      int PRIMARY KEY,
  proje   text NOT NULL,
  pafta   text NOT NULL,
  revizyon int NOT NULL
);
INSERT INTO cizimler VALUES
  (1, 'Kule', 'A-101', 1), (2, 'Kule', 'A-102', 3), (3, 'Kule', 'S-201', 2),
  (4, 'Villa', 'A-101', 1), (5, 'Villa', 'M-301', 1), (6, 'Kule', 'M-301', 4);

-- @example bagli
CREATE FUNCTION pafta_listesi(p_proje text) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  c CURSOR (pr text) FOR SELECT pafta, revizyon FROM cizimler WHERE proje = pr ORDER BY pafta;
  r record;
  liste text := '';
BEGIN
  OPEN c(p_proje);
  LOOP
    FETCH c INTO r;
    EXIT WHEN NOT FOUND;
    liste := liste || r.pafta || '/r' || r.revizyon || ' ';
  END LOOP;
  CLOSE c;
  RETURN liste;
END
$$;

SELECT pafta_listesi('Kule') AS kule, pafta_listesi('Villa') AS villa;

-- @example scroll
CREATE FUNCTION ileri_geri() RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  c SCROLL CURSOR FOR SELECT id FROM cizimler ORDER BY id;
  x int;
  yol text := '';
BEGIN
  OPEN c;
  FETCH LAST FROM c INTO x;          yol := yol || 'LAST=' || x;
  FETCH PRIOR FROM c INTO x;         yol := yol || ' PRIOR=' || x;
  FETCH RELATIVE -2 FROM c INTO x;   yol := yol || ' RELATIVE -2=' || x;
  FETCH ABSOLUTE 1 FROM c INTO x;    yol := yol || ' ABSOLUTE 1=' || x;
  CLOSE c;
  RETURN yol;
END
$$;

SELECT ileri_geri();

-- @example no-scroll error
CREATE FUNCTION geri_gidemez() RETURNS int
LANGUAGE plpgsql
AS $$
DECLARE
  c NO SCROLL CURSOR FOR SELECT id FROM cizimler ORDER BY id;
  x int;
BEGIN
  OPEN c;
  FETCH c INTO x;
  FETCH PRIOR FROM c INTO x;
  RETURN x;
END
$$;

SELECT geri_gidemez();

-- @example current-of
CREATE FUNCTION revizyon_artir(p_proje text) RETURNS int
LANGUAGE plpgsql
AS $$
DECLARE
  c CURSOR FOR SELECT * FROM cizimler WHERE proje = p_proje FOR UPDATE;
  adet int := 0;
BEGIN
  FOR r IN c LOOP
    IF r.pafta LIKE 'A-%' THEN
      UPDATE cizimler SET revizyon = revizyon + 1 WHERE CURRENT OF c;
      adet := adet + 1;
    END IF;
  END LOOP;
  RETURN adet;
END
$$;

SELECT revizyon_artir('Kule') AS guncellenen;
SELECT pafta, revizyon FROM cizimler WHERE proje = 'Kule' ORDER BY pafta;

-- @example dondur
CREATE FUNCTION proje_imleci(c refcursor, p_proje text) RETURNS refcursor
LANGUAGE plpgsql
AS $$
BEGIN
  OPEN c FOR SELECT pafta, revizyon FROM cizimler WHERE proje = p_proje ORDER BY pafta;
  RETURN c;
END
$$;

CREATE FUNCTION adsiz_imlec() RETURNS refcursor
LANGUAGE plpgsql
AS $$
DECLARE
  c refcursor;
BEGIN
  OPEN c FOR SELECT count(*) FROM cizimler;
  RETURN c;
END
$$;

-- @example dondur-kullan tek-tek
BEGIN;
SELECT proje_imleci('kule_imleci', 'Kule');
FETCH 2 FROM kule_imleci;
FETCH ALL FROM kule_imleci;
SELECT adsiz_imlec();
COMMIT;

-- @example kapandi tek-tek error
BEGIN;
SELECT proje_imleci('villa_imleci', 'Villa');
COMMIT;
FETCH ALL FROM villa_imleci;
