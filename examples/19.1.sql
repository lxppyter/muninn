-- 19.1 Setting Parameters
-- Sayfa kitapçısı: where a setting's value comes from, units, SET LOCAL,
-- and per-role / per-database defaults.

-- @setup
DROP ROLE IF EXISTS rapor;

-- @example baglam
SELECT name, setting, unit, context
FROM pg_settings
WHERE name IN ('shared_buffers', 'max_connections', 'log_min_duration_statement', 'work_mem', 'statement_timeout')
ORDER BY context, name;

-- @example birim
SET work_mem = '64MB';
SELECT current_setting('work_mem') AS gosterilen, setting, unit FROM pg_settings WHERE name = 'work_mem';

-- @example birimsiz
SET work_mem = 64;
SHOW work_mem;

-- @example kucuk-harf error
SET work_mem = '64mb';

-- @example set-local
BEGIN;
SET LOCAL statement_timeout = '5s';
SHOW statement_timeout;
COMMIT;
SHOW statement_timeout;

-- @example rol-db
CREATE ROLE rapor LOGIN;
ALTER ROLE rapor SET statement_timeout = '30s';
ALTER DATABASE ex_19_1 SET work_mem = '32MB';
SELECT coalesce(r.rolname, '(herkes)') AS rol, coalesce(d.datname, '(her yer)') AS veritabani, s.setconfig
FROM pg_db_role_setting s
LEFT JOIN pg_roles r ON r.oid = s.setrole
LEFT JOIN pg_database d ON d.oid = s.setdatabase
WHERE r.rolname = 'rapor' OR d.datname = 'ex_19_1'
ORDER BY 1, 2;

-- @example rol-oturum
CREATE EXTENSION dblink;
SELECT * FROM dblink(format('dbname=%s user=rapor', current_database()),
  $$SELECT name, setting, source FROM pg_settings WHERE name IN ('statement_timeout', 'work_mem') ORDER BY name$$)
  AS t(name text, setting text, source text);

-- @example temizle
ALTER DATABASE ex_19_1 RESET work_mem;
DROP ROLE rapor;
