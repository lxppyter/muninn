# 19.4 Resource Consumption: huge_pages = on on a machine without huge pages.

# @example huge-pages error
initdb -D /srv/kargo/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null 2>&1
cat >> /srv/kargo/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
huge_pages = on
AYAR
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start

# @example huge-pages-log
grep -oE "(LOG|FATAL|HINT|DETAIL):.*" /srv/kargo/sunucu.log | grep -v "starting PostgreSQL"
