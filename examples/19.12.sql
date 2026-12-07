-- 19.12 Lock Management: the defaults.

-- @example ayarlar
SELECT name, setting, unit, context
FROM pg_settings
WHERE name IN ('deadlock_timeout', 'max_locks_per_transaction', 'max_pred_locks_per_transaction',
               'max_pred_locks_per_relation', 'max_pred_locks_per_page')
ORDER BY name;
