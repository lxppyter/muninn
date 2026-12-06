-- 18.3 Starting the Database Server
-- Cüzdan: the app team says "we cannot connect". Where are the server's
-- files, which processes did it start, and what do connection errors mean?

-- @example dosyalar
SELECT name, setting FROM pg_settings
WHERE name IN ('data_directory', 'config_file', 'hba_file')
ORDER BY name;

-- @example surecler
SELECT DISTINCT backend_type FROM pg_stat_activity ORDER BY backend_type;

-- @example dinleme
SELECT name, setting, boot_val, source FROM pg_settings
WHERE name IN ('listen_addresses', 'port', 'unix_socket_directories')
ORDER BY name;

