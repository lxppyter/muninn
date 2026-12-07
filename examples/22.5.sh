# 22.5 Destroying a Database: open sessions block DROP DATABASE, the current
# database cannot be dropped, WITH (FORCE), IF EXISTS, dropdb, and closing the
# door with ALLOW_CONNECTIONS false first.

# @example kur
initdb -D /srv/pastane/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/pastane/data/postgresql.conf
pg_ctl -D /srv/pastane/data -l /srv/pastane/sunucu.log start > /dev/null
psql -q -c "CREATE DATABASE yilbasi_2025" -c "CREATE DATABASE bayram_2025" -c "CREATE DATABASE siparisler"
psql -Atc "SELECT string_agg(datname, ', ' ORDER BY datname) FROM pg_database WHERE NOT datistemplate"

# @example bagli error
psql -d yilbasi_2025 -c "SELECT pg_sleep(9)" > /dev/null &
sleep 1
psql -c "DROP DATABASE yilbasi_2025"
status=$?
wait
exit $status

# @example kendisi error
psql -d yilbasi_2025 -c "DROP DATABASE yilbasi_2025"

# @example force
psql -d yilbasi_2025 -c "SELECT pg_sleep(30)" > /dev/null 2> /srv/pastane/oturum.err &
sleep 1
psql -c "DROP DATABASE yilbasi_2025 WITH (FORCE)"
wait
cat /srv/pastane/oturum.err

# @example if-exists
psql -c "DROP DATABASE yilbasi_2025"
psql -c "DROP DATABASE IF EXISTS yilbasi_2025"

# @example dropdb
dropdb --echo bayram_2025

# @example kapi
psql -c "ALTER DATABASE siparisler ALLOW_CONNECTIONS false"
psql -d siparisler -c "SELECT 1"
psql -c "DROP DATABASE siparisler WITH (FORCE)"
psql -Atc "SELECT string_agg(datname, ', ' ORDER BY datname) FROM pg_database WHERE NOT datistemplate"
