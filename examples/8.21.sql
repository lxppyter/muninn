-- 8.21 Pseudo-Types
-- Sayfa kitapçısı: one helper function should work for prices, titles and
-- dates alike. Pseudo-types describe what a function takes or returns;
-- they cannot be column types.

-- @example cok-bicimli
CREATE FUNCTION varsayilanla(deger anyelement, varsayilan anyelement)
RETURNS anyelement
LANGUAGE sql
AS $$ SELECT coalesce(deger, varsayilan) $$;
SELECT varsayilanla(NULL::numeric, 0.00)              AS fiyat,
       varsayilanla(NULL::text, 'adsız kitap')        AS baslik,
       pg_typeof(varsayilanla(NULL::date, current_date)) AS tarih_tipi;

-- @example tip-uyusmazligi error
SELECT varsayilanla(NULL::numeric, 0);

-- @example kolon-hata error
CREATE TABLE kitap (bilgi anyelement);

-- @example katalog
SELECT p.proname AS fonksiyon,
       pg_get_function_arguments(p.oid) AS aldigi,
       pg_get_function_result(p.oid) AS dondurdugu
FROM pg_proc p
WHERE p.proname IN ('varsayilanla', 'array_length', 'pg_sleep')
ORDER BY p.proname;
