-- 19.3 Connections and Authentication
-- Cüzdan: how many connections the server allows and which settings guard
-- the last few slots.

-- @example ayarlar
SELECT name, setting, unit
FROM pg_settings
WHERE name IN ('max_connections', 'superuser_reserved_connections', 'reserved_connections',
               'password_encryption', 'client_connection_check_interval', 'tcp_keepalives_idle')
ORDER BY name;

-- @example kullanim
SELECT count(*) AS kullanilan,
       current_setting('max_connections')::int
         - current_setting('superuser_reserved_connections')::int
         - current_setting('reserved_connections')::int AS normal_sinir
FROM pg_stat_activity
WHERE backend_type = 'client backend';
