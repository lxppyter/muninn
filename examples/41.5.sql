-- 41.5 Basic Statements
-- Terzi: orders. SELECT needs INTO or PERFORM; INTO with and without
-- STRICT; FOUND and ROW_COUNT; dynamic SQL with format() and USING, and the
-- injection that string concatenation allows.

-- @example kurulum
CREATE TABLE siparisler (
  id      int PRIMARY KEY,
  musteri text NOT NULL,
  urun    text NOT NULL,
  durum   text NOT NULL,
  fiyat   numeric(8,2) NOT NULL
);
INSERT INTO siparisler VALUES
  (1, 'Ayşe',   'paça kısaltma',   'hazır',  150),
  (2, 'Mehmet', 'takım elbise',    'provada', 9000),
  (3, 'Ayşe',   'gömlek daraltma', 'provada', 400),
  (4, 'Zeynep', 'fermuar değişimi', 'teslim', 250);

-- @example select-hedefsiz error
CREATE FUNCTION hedefsiz() RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  SELECT count(*) FROM siparisler;
END
$$;

SELECT hedefsiz();

-- @example perform
CREATE FUNCTION provada_var_mi(p_musteri text) RETURNS text
LANGUAGE plpgsql
AS $$
BEGIN
  PERFORM 1 FROM siparisler WHERE musteri = p_musteri AND durum = 'provada';
  IF FOUND THEN
    RETURN p_musteri || ': provada siparişi var';
  END IF;
  RETURN p_musteri || ': provada siparişi yok';
END
$$;

SELECT provada_var_mi('Ayşe'), provada_var_mi('Zeynep');

-- @example into
CREATE FUNCTION siparis_fiyati(p_id int) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  f numeric;
BEGIN
  SELECT fiyat INTO f FROM siparisler WHERE id = p_id;
  RETURN format('fiyat=%s, found=%s', f, FOUND);
END
$$;

SELECT siparis_fiyati(2) AS var_olan, siparis_fiyati(99) AS olmayan;

-- @example strict-yok error
CREATE FUNCTION siparis_fiyati_strict(p_id int) RETURNS numeric
LANGUAGE plpgsql
AS $$
#print_strict_params on
DECLARE
  f numeric;
BEGIN
  SELECT fiyat INTO STRICT f FROM siparisler WHERE id = p_id;
  RETURN f;
END
$$;

SELECT siparis_fiyati_strict(99);

-- @example strict-cok error
CREATE FUNCTION musteri_fiyati(p_musteri text) RETURNS numeric
LANGUAGE plpgsql
AS $$
#print_strict_params on
DECLARE
  f numeric;
BEGIN
  SELECT fiyat INTO STRICT f FROM siparisler WHERE musteri = p_musteri;
  RETURN f;
END
$$;

SELECT musteri_fiyati('Ayşe');

-- @example returning-satir
CREATE FUNCTION hazirla(p_musteri text) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  adet bigint;
BEGIN
  UPDATE siparisler SET durum = 'hazır'
  WHERE musteri = p_musteri AND durum = 'provada';
  GET DIAGNOSTICS adet = ROW_COUNT;
  RETURN format('%s sipariş hazır yapıldı', adet);
END
$$;

SELECT hazirla('Ayşe') AS ayse, hazirla('Kimse') AS kimse;

-- @example dinamik
CREATE FUNCTION durum_say(p_tablo text, p_durum text) RETURNS bigint
LANGUAGE plpgsql
AS $$
DECLARE
  adet bigint;
BEGIN
  EXECUTE format('SELECT count(*) FROM %I WHERE durum = $1', p_tablo)
    INTO adet
    USING p_durum;
  RETURN adet;
END
$$;

SELECT durum_say('siparisler', 'hazır') AS hazir,
       durum_say('siparisler', 'x'' OR ''1''=''1') AS saldiri;

-- @example enjeksiyon
CREATE FUNCTION durum_say_kotu(p_durum text) RETURNS bigint
LANGUAGE plpgsql
AS $$
DECLARE
  adet bigint;
BEGIN
  EXECUTE 'SELECT count(*) FROM siparisler WHERE durum = ''' || p_durum || ''''
    INTO adet;
  RETURN adet;
END
$$;

SELECT durum_say_kotu('hazır') AS normal,
       durum_say_kotu('x'' OR ''1''=''1') AS saldiri;

-- @example quote-literal-null error
CREATE FUNCTION null_ile(p_durum text) RETURNS bigint
LANGUAGE plpgsql
AS $$
DECLARE
  adet bigint;
BEGIN
  EXECUTE 'SELECT count(*) FROM siparisler WHERE durum = ' || quote_literal(p_durum)
    INTO adet;
  RETURN adet;
END
$$;

SELECT null_ile(NULL);
