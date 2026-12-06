-- 9.17 JSON Functions and Operators
-- Hızlı Kargo: shipment details arrive from partner APIs as JSON; the
-- tracking screen needs a JSON response built from tables.

-- @example kurulum
CREATE TABLE gonderiler (
  takip  text PRIMARY KEY,
  detay  jsonb NOT NULL
);
INSERT INTO gonderiler VALUES
  ('HK-1001', '{"alici": {"ad": "Deniz", "il": "İzmir"},
                "paketler": [{"kg": 2.5, "desi": 4}, {"kg": 12, "desi": 30}],
                "sigorta": true}'),
  ('HK-1002', '{"alici": {"ad": "Selin", "il": "Ankara"},
                "paketler": [{"kg": 0.8, "desi": 1}]}'),
  ('HK-1003', '{"alici": {"ad": "Murat", "il": "İzmir"},
                "paketler": [{"kg": 18, "desi": 45}, {"kg": 1, "desi": 2}, {"kg": 3.2, "desi": 6}],
                "sigorta": false}');
SELECT takip, detay FROM gonderiler ORDER BY takip;

-- @example yol
SELECT takip,
       detay #>> '{alici,il}'                AS il,
       detay -> 'paketler' -> 0 ->> 'kg'     AS ilk_paket_kg,
       jsonb_array_length(detay -> 'paketler') AS paket_sayisi,
       detay ? 'sigorta'                     AS sigorta_alani_var
FROM gonderiler
ORDER BY takip;

-- @example dizi-ac
SELECT g.takip, p.kg, p.desi
FROM gonderiler AS g,
     jsonb_to_recordset(g.detay -> 'paketler') AS p(kg numeric, desi int)
ORDER BY g.takip, p.kg;

-- @example json-table
SELECT g.takip, jt.*
FROM gonderiler AS g,
     JSON_TABLE(g.detay, '$.paketler[*]'
       COLUMNS (sira FOR ORDINALITY,
                kg   numeric PATH '$.kg',
                desi int     PATH '$.desi')) AS jt
WHERE g.takip = 'HK-1003';

-- @example jsonpath
SELECT takip,
       JSON_VALUE(detay, '$.alici.ad')                     AS alici,
       detay @? '$.paketler[*] ? (@.kg > 10)'               AS agir_paket_var,
       jsonb_path_query_array(detay, '$.paketler[*].desi')  AS desiler
FROM gonderiler
ORDER BY takip;

-- @example toplam
SELECT g.takip,
       sum((p ->> 'kg')::numeric) AS toplam_kg,
       max((p ->> 'desi')::int)   AS en_buyuk_desi
FROM gonderiler AS g
CROSS JOIN LATERAL jsonb_array_elements(g.detay -> 'paketler') AS p
GROUP BY g.takip
ORDER BY g.takip;

-- @example degistir
SELECT jsonb_set(detay, '{alici,il}', '"Manisa"') -> 'alici' AS il_degisti,
       (detay || '{"sigorta": true, "kapida_odeme": 150}') - 'paketler' AS eklendi,
       detay - 'sigorta' ? 'sigorta'                       AS sigorta_kaldi_mi
FROM gonderiler
WHERE takip = 'HK-1002';

-- @example null-tuzak
CREATE TEMP TABLE deneme AS SELECT * FROM gonderiler;
UPDATE deneme
SET detay = jsonb_set(detay, '{not}', to_jsonb(NULL::text))
WHERE takip = 'HK-1001';
SELECT takip, detay IS NULL AS detay_silindi FROM deneme ORDER BY takip;

-- @example null-cozum
SELECT jsonb_set_lax(detay, '{not}', to_jsonb(NULL::text)) -> 'not'      AS lax,
       jsonb_set(detay, '{not}', coalesce(to_jsonb(NULL::text), 'null')) -> 'not' AS coalesce_ile
FROM gonderiler
WHERE takip = 'HK-1001';

-- @example olustur
SELECT detay #>> '{alici,il}' AS il,
       jsonb_build_object(
         'gonderi_sayisi', count(*),
         'gonderiler', jsonb_agg(
           jsonb_build_object('takip', takip,
                              'alici', detay #>> '{alici,ad}',
                              'paket', jsonb_array_length(detay -> 'paketler'))
           ORDER BY takip)
       ) AS yanit
FROM gonderiler
GROUP BY 1
ORDER BY 1;
