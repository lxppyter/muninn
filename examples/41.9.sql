-- 41.9 Errors and Messages
-- Otel: reservations. RAISE levels and which reach the client, % and %%,
-- USING DETAIL/HINT/ERRCODE, the default P0001, custom SQLSTATE codes,
-- re-raising with a bare RAISE, a compile-time argument check, ASSERT.

-- @example kurulum
CREATE TABLE odalar (no int PRIMARY KEY, tip text NOT NULL, fiyat numeric(8,2) NOT NULL);
INSERT INTO odalar VALUES (101, 'tek', 1800), (102, 'çift', 2600), (201, 'suit', 5200);
CREATE TABLE rezervasyonlar (oda int REFERENCES odalar, gece date, misafir text, PRIMARY KEY (oda, gece));
INSERT INTO rezervasyonlar VALUES (102, '2026-12-24', 'Selin Aksoy');

-- @example seviyeler
DO $$
BEGIN
  RAISE DEBUG   'debug: ayrıntılı iz';
  RAISE LOG     'log: sunucu günlüğüne';
  RAISE INFO    'info: bilgi';
  RAISE NOTICE  'notice: not';
  RAISE WARNING 'warning: uyarı';
END
$$;

-- @example bicim
DO $$
DECLARE
  o odalar;
BEGIN
  SELECT * INTO o FROM odalar WHERE no = 201;
  RAISE NOTICE '% numaralı % oda: % TL, sezon dışı %% 20 indirimli', o.no, o.tip, o.fiyat;
END
$$;

-- @example arguman-sayisi error
CREATE FUNCTION eksik() RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE NOTICE 'oda % için % gece', 101;
END
$$;

-- @example using error
CREATE FUNCTION rezerve_et(p_oda int, p_gece date, p_misafir text) RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
  dolu text;
BEGIN
  SELECT misafir INTO dolu FROM rezervasyonlar WHERE oda = p_oda AND gece = p_gece;
  IF FOUND THEN
    RAISE EXCEPTION 'Oda % bu gece dolu', p_oda
      USING DETAIL = format('%s gecesi %s adına ayrılmış.', p_gece, dolu),
            HINT   = 'Başka bir oda ya da tarih seçin.',
            ERRCODE = 'unique_violation';
  END IF;
  INSERT INTO rezervasyonlar VALUES (p_oda, p_gece, p_misafir);
END
$$;

SELECT rezerve_et(102, '2026-12-24', 'Murat Şen');

-- @example sqlstate
CREATE FUNCTION fiyat_kontrol(p_oda int) RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
  f numeric;
BEGIN
  SELECT fiyat INTO f FROM odalar WHERE no = p_oda;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Oda % yok', p_oda;
  END IF;
  IF f > 5000 THEN
    RAISE EXCEPTION 'Oda % onay gerektirir', p_oda USING ERRCODE = 'OT001';
  END IF;
  RETURN f;
END
$$;

DO $$
DECLARE
  oda int;
BEGIN
  FOREACH oda IN ARRAY ARRAY[101, 999, 201] LOOP
    BEGIN
      RAISE NOTICE '% → % TL', oda, fiyat_kontrol(oda);
    EXCEPTION
      WHEN SQLSTATE 'OT001' THEN
        RAISE NOTICE '% → onaya gönderildi (%)', oda, SQLSTATE;
      WHEN OTHERS THEN
        RAISE NOTICE '% → hata %: %', oda, SQLSTATE, SQLERRM;
    END;
  END LOOP;
END
$$;

-- @example yeniden-firlat error
CREATE FUNCTION iptal_et(p_oda int, p_gece date) RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  DELETE FROM odalar WHERE no = p_oda;
EXCEPTION
  WHEN foreign_key_violation THEN
    RAISE NOTICE 'iptal_et(%, %) başarısız, kayda geçildi', p_oda, p_gece;
    RAISE;
END
$$;

SELECT iptal_et(102, '2026-12-24');

-- @example assert tek-tek error
CREATE FUNCTION gece_sayisi(p_giris date, p_cikis date) RETURNS int
LANGUAGE plpgsql
AS $$
BEGIN
  ASSERT p_cikis > p_giris, format('çıkış (%s) girişten (%s) sonra olmalı', p_cikis, p_giris);
  RETURN p_cikis - p_giris;
END
$$;

SELECT gece_sayisi('2026-12-24', '2026-12-27') AS dogru;
SELECT gece_sayisi('2026-12-27', '2026-12-24') AS ters;

-- @example assert-kapali
SET plpgsql.check_asserts = off;
SELECT gece_sayisi('2026-12-27', '2026-12-24') AS ters;
SELECT gece_sayisi('2026-12-24', NULL) AS bos;
