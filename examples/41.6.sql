-- 41.6 Control Structures
-- Berber: appointments. RETURN and a missing RETURN, RETURN NEXT/QUERY,
-- IF/ELSIF, CASE without ELSE, loops (FOR range, FOR query, FOREACH,
-- EXIT/CONTINUE), CALL with INOUT, and trapping errors.

-- @example kurulum
CREATE TABLE randevular (
  id      int PRIMARY KEY,
  musteri text NOT NULL,
  hizmet  text NOT NULL,
  dakika  int  NOT NULL
);
INSERT INTO randevular VALUES
  (1, 'Can', 'saç', 30), (2, 'Ali', 'sakal', 15),
  (3, 'Can', 'saç + sakal', 45), (4, 'Efe', 'saç', 30);

-- @example return-yok error
CREATE FUNCTION indirim(dakika int) RETURNS numeric
LANGUAGE plpgsql
AS $$
BEGIN
  IF dakika > 40 THEN
    RETURN 0.10;
  END IF;
END
$$;

SELECT indirim(45) AS uzun, indirim(15) AS kisa;

-- @example if
CREATE FUNCTION sure_etiketi(p_dakika int) RETURNS text
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_dakika < 20 THEN
    RETURN 'kısa';
  ELSIF p_dakika < 40 THEN
    RETURN 'normal';
  ELSE
    RETURN 'uzun';            -- also when p_dakika is NULL
  END IF;
END
$$;

SELECT sure_etiketi(15), sure_etiketi(30), sure_etiketi(45), sure_etiketi(NULL);

-- @example case-else-yok error
CREATE FUNCTION hizmet_kodu(p_hizmet text) RETURNS text
LANGUAGE plpgsql
AS $$
BEGIN
  CASE p_hizmet
    WHEN 'saç'   THEN RETURN 'S';
    WHEN 'sakal' THEN RETURN 'K';
  END CASE;
END
$$;

SELECT hizmet_kodu('saç + sakal');

-- @example for-aralik
CREATE FUNCTION aralik_ornegi() RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  sonuc text := '';
BEGIN
  FOR i IN REVERSE 10..1 BY 2 LOOP
    sonuc := sonuc || i || ' ';
  END LOOP;
  FOR i IN 5..1 LOOP                -- lower bound > upper bound: no error, no iteration
    sonuc := sonuc || 'çalışmaz';
  END LOOP;
  RETURN sonuc;
END
$$;

SELECT aralik_ornegi();

-- @example for-sorgu
CREATE FUNCTION gun_plani() RETURNS SETOF text
LANGUAGE plpgsql
AS $$
DECLARE
  r record;
  saat time := '09:00';
BEGIN
  FOR r IN SELECT musteri, hizmet, dakika FROM randevular ORDER BY id LOOP
    CONTINUE WHEN r.hizmet = 'sakal';         -- sakal is done by the apprentice
    RETURN NEXT to_char(saat, 'HH24:MI') || ' ' || r.musteri || ' (' || r.hizmet || ')';
    saat := saat + make_interval(mins => r.dakika);
    EXIT WHEN saat >= '10:30';
  END LOOP;
  RETURN;
END
$$;

SELECT * FROM gun_plani();

-- @example foreach
CREATE FUNCTION toplam_sure(p_dakikalar int[]) RETURNS int
LANGUAGE plpgsql
AS $$
DECLARE
  d int;
  toplam int := 0;
BEGIN
  FOREACH d IN ARRAY p_dakikalar LOOP
    toplam := toplam + d;
  END LOOP;
  RETURN toplam;
END
$$;

SELECT toplam_sure(ARRAY[30, 15, 45]);

-- @example return-query
CREATE FUNCTION musteri_randevulari(p_musteri text)
RETURNS TABLE (hizmet text, dakika int)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY SELECT r.hizmet, r.dakika FROM randevular r WHERE r.musteri = p_musteri ORDER BY r.id;
  IF NOT FOUND THEN
    RAISE NOTICE '% için randevu yok', p_musteri;
  END IF;
END
$$;

SELECT * FROM musteri_randevulari('Can');
SELECT * FROM musteri_randevulari('Deniz');

-- @example call-inout
CREATE PROCEDURE sureyi_uzat(INOUT dakika int, ek int DEFAULT 15)
LANGUAGE plpgsql
AS $$
BEGIN
  dakika := dakika + ek;
END
$$;

DO $$
DECLARE
  d int := 30;
BEGIN
  CALL sureyi_uzat(d);
  RAISE NOTICE 'yeni süre: %', d;
END
$$;

-- @example exception
CREATE TABLE kasa (id int PRIMARY KEY, tutar numeric NOT NULL);

CREATE FUNCTION bol_ve_kaydet(p_toplam numeric, p_kisi int) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  adim text := 'başladı';
BEGIN
  BEGIN
    INSERT INTO kasa VALUES (1, p_toplam);
    adim := 'kayıt eklendi';
    RETURN 'kişi başı ' || round(p_toplam / p_kisi, 2);
  EXCEPTION
    WHEN division_by_zero THEN
      RETURN format('hata yakalandı (%s): %s, son adım: %s', SQLSTATE, SQLERRM, adim);
  END;
END
$$;

SELECT bol_ve_kaydet(300, 0);
SELECT count(*) AS kasadaki_kayit FROM kasa;

-- @example stacked
CREATE FUNCTION kasaya_ekle(p_id int, p_tutar numeric) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  kod text; kisit text; tablo text; mesaj text;
BEGIN
  INSERT INTO kasa VALUES (p_id, p_tutar);
  RETURN 'eklendi';
EXCEPTION
  WHEN unique_violation THEN
    GET STACKED DIAGNOSTICS kod = RETURNED_SQLSTATE, kisit = CONSTRAINT_NAME,
                            tablo = TABLE_NAME, mesaj = MESSAGE_TEXT;
    RETURN format('%s | %s | %s | %s', kod, tablo, kisit, mesaj);
END
$$;

SELECT kasaya_ekle(7, 100) AS ilk, kasaya_ekle(7, 200) AS ikinci;
