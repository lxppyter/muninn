-- 8.2 Monetary Types
-- Cüzdan: why the wallet does not use money. The currency symbol and the
-- number of decimals come from a server setting, not from the data.

-- @example gosterim
SELECT 1234.5::money AS tutar;

-- @example lc-monetary
SHOW lc_monetary;

-- @example bolme
SELECT '10'::money / 3            AS ucte_bir,
       ('10'::money / 3) * 3      AS geri_carp,
       '10'::money / '3'::money   AS oran;

-- @example donusum
SELECT '1234.50'::money::numeric(12,2) AS numeric_tutar,
       pg_typeof('1234.50'::money::numeric(12,2));
