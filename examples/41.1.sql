-- 41.1 Overview
-- Hızlı Kargo: shipping price needs IF/ELSE logic; a client would need
-- several round trips; one PL/pgSQL function does it in the server.

-- @example kurulum
CREATE TABLE tarifeler (bolge text PRIMARY KEY, taban numeric(8,2) NOT NULL, kg_ucret numeric(8,2) NOT NULL);
INSERT INTO tarifeler VALUES ('yakın', 40, 5), ('uzak', 60, 9);
CREATE TABLE sehirler (sehir text PRIMARY KEY, bolge text NOT NULL REFERENCES tarifeler);
INSERT INTO sehirler VALUES ('İzmir', 'yakın'), ('Manisa', 'yakın'), ('Van', 'uzak'), ('Kars', 'uzak');

-- @example dil
SELECT lanname AS dil, lanpltrusted AS guvenilir
FROM pg_language WHERE lanname = 'plpgsql';

SELECT extname AS eklenti, extversion AS surum FROM pg_extension WHERE extname = 'plpgsql';

-- @example fiyat
CREATE FUNCTION kargo_ucreti(p_sehir text, p_kg numeric) RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
  t tarifeler%ROWTYPE;
  ucret numeric;
BEGIN
  SELECT tf.* INTO t
  FROM sehirler s JOIN tarifeler tf ON tf.bolge = s.bolge
  WHERE s.sehir = p_sehir;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Bilinmeyen şehir: %', p_sehir;
  END IF;

  ucret := t.taban + t.kg_ucret * p_kg;
  IF p_kg > 30 THEN
    ucret := ucret * 1.5;          -- heavy parcel surcharge
  END IF;
  RETURN round(ucret, 2);
END
$$;

SELECT kargo_ucreti('İzmir', 2) AS izmir_2kg,
       kargo_ucreti('Van', 2)   AS van_2kg,
       kargo_ucreti('Van', 40)  AS van_40kg;

-- @example bilinmeyen error
SELECT kargo_ucreti('Atlantis', 1);

-- @example kume
CREATE FUNCTION bolge_sehirleri(p_bolge text)
RETURNS TABLE (sehir text, ornek_ucret numeric)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY
    SELECT s.sehir, kargo_ucreti(s.sehir, 1)
    FROM sehirler s WHERE s.bolge = p_bolge ORDER BY s.sehir;
END
$$;

SELECT * FROM bolge_sehirleri('uzak');
