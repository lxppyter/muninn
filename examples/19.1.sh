# 19.1 Setting Parameters: ALTER SYSTEM, reload, restart, which file wins, and
# a typo in postgresql.conf, on a real server.

# @example kur
initdb -D /srv/sayfa/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
echo "log_line_prefix = ''" >> /srv/sayfa/data/postgresql.conf
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log start > /dev/null
echo ok

# @example alter-system
psql -c "ALTER SYSTEM SET log_min_duration_statement = '250ms'"
cat /srv/sayfa/data/postgresql.auto.conf
psql -Atc "SHOW log_min_duration_statement"

# @example reload
psql -Atc "SELECT pg_reload_conf()"
sleep 1
psql -Atc "SHOW log_min_duration_statement"
grep -E "SIGHUP|changed to" /srv/sayfa/sunucu.log

# @example restart-gerekli
psql -c "ALTER SYSTEM SET shared_buffers = '256MB'"
psql -Atc "SELECT pg_reload_conf()"
sleep 1
psql -c "SELECT name, setting, unit, pending_restart FROM pg_settings WHERE name = 'shared_buffers'"
grep "cannot be changed" /srv/sayfa/sunucu.log

# @example restart
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log restart
psql -Atc "SHOW shared_buffers"

# @example oncelik
echo "work_mem = '8MB'" >> /srv/sayfa/data/postgresql.conf
psql -c "ALTER SYSTEM SET work_mem = '16MB'"
psql -Atc "SELECT pg_reload_conf()" > /dev/null
sleep 1
psql -c "SELECT sourcefile, sourceline, setting, applied FROM pg_file_settings WHERE name = 'work_mem'"
psql -Atc "SHOW work_mem"

# @example pgoptions
PGOPTIONS="-c statement_timeout=2s" psql -Atc "SHOW statement_timeout"

# @example yazim-hatasi
echo "shared_bufers = '1GB'" >> /srv/sayfa/data/postgresql.conf
psql -Atc "SELECT pg_reload_conf()"
sleep 1
tail -n 3 /srv/sayfa/sunucu.log
psql -c "SELECT sourceline, name, error FROM pg_file_settings WHERE error IS NOT NULL"

# @example restart-hata error
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log restart

# @example restart-hata-log
grep -oE "(LOG|FATAL):.*" /srv/sayfa/sunucu.log | tail -n 2
