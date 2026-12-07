-- 19.8 Error Reporting and Logging: the defaults of the most used settings.

-- @example ayarlar
SELECT name, setting, unit
FROM pg_settings
WHERE name IN ('logging_collector', 'log_destination', 'log_line_prefix', 'log_min_duration_statement',
               'log_statement', 'log_min_error_statement', 'log_lock_waits', 'log_temp_files',
               'log_autovacuum_min_duration', 'log_autoanalyze_min_duration', 'log_connections',
               'log_checkpoints', 'log_rotation_age', 'log_rotation_size')
ORDER BY name;
