-- 36.17 Packaging Related Objects into an Extension
-- Market: case-insensitive product codes with citext. What an extension
-- installs, which objects belong to it, why a member cannot be dropped alone,
-- update paths, and trusted extensions for a non-superuser.

-- @setup
DROP ROLE IF EXISTS market_gelistirici;

-- @example mevcut
SELECT name AS eklenti, default_version AS surum, installed_version AS kurulu
FROM pg_available_extensions
WHERE name IN ('citext', 'pg_trgm', 'pgcrypto', 'postgres_fdw', 'plpgsql')
ORDER BY name;

-- @example kur
CREATE EXTENSION citext;

CREATE TABLE urunler (kod citext PRIMARY KEY, ad text NOT NULL);
INSERT INTO urunler VALUES ('CAY-01', 'Siyah çay');

SELECT * FROM urunler WHERE kod = 'cay-01';

-- @example uyeler
SELECT e.extname AS eklenti, e.extversion AS surum, n.nspname AS sema
FROM pg_extension e JOIN pg_namespace n ON n.oid = e.extnamespace
ORDER BY e.extname;

SELECT classid::regclass AS katalog, count(*) AS nesne
FROM pg_depend
WHERE refclassid = 'pg_extension'::regclass
  AND refobjid = (SELECT oid FROM pg_extension WHERE extname = 'citext')
  AND deptype = 'e'
GROUP BY classid
ORDER BY count(*) DESC;

-- @example uye-silme error
DROP FUNCTION citext_eq(citext, citext);

-- @example eklenti-silme error
DROP EXTENSION citext;

-- @example yollar
SELECT source AS kaynak, target AS hedef, path AS yol
FROM pg_extension_update_paths('citext')
WHERE target = '1.8' AND source IN ('1.4', '1.7', '1.8')
ORDER BY source;

-- @example guvenilir
SELECT DISTINCT name AS eklenti, superuser AS superuser_ister, trusted AS guvenilir
FROM pg_available_extension_versions
WHERE name IN ('citext', 'pg_trgm', 'pgcrypto', 'postgres_fdw', 'file_fdw')
ORDER BY name;

-- @example guvenilir-kur
CREATE ROLE market_gelistirici;
DO $$ BEGIN
  EXECUTE format('GRANT CREATE ON DATABASE %I TO market_gelistirici', current_database());
END $$;

SET ROLE market_gelistirici;
CREATE EXTENSION pg_trgm;
SELECT extname AS eklenti, extowner::regrole AS sahibi
FROM pg_extension WHERE extname = 'pg_trgm';
RESET ROLE;

-- @example guvenilmez error
SET ROLE market_gelistirici;
CREATE EXTENSION postgres_fdw;
