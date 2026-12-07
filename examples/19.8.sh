# 19.8 Error Reporting and Logging: a wallet server that logs slow queries,
# errors, DDL, temp files and lock waits, plus a JSON copy of the log.

# @example kur
initdb -D /srv/cuzdan/data --auth-local=trust --auth-host=scram-sha-256 > /dev/null 2>&1
cat >> /srv/cuzdan/data/postgresql.conf <<'AYAR'
logging_collector = on
log_destination = 'stderr,jsonlog'
log_line_prefix = '[%a] %u@%d '
log_min_duration_statement = 250ms
log_statement = 'ddl'
log_temp_files = 0
AYAR
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/baslangic.log start > /dev/null
cat > /srv/loga-bak <<'BETIK'
#!/bin/sh
# Log'da $1'i arar ($2 kadar sonraki satırla). Her çalıştırmada değişen
# süreleri, PID'leri ve işlem numaralarını N yapar.
grep -h -A "${2:-0}" -E "$1" /srv/cuzdan/data/log/*.log |
  sed -E 's/[0-9]+\.[0-9]+ ms/N ms/g; s/(process|lock:|queue:|transaction) [0-9]+/\1 N/g; s/pgsql_tmp[0-9]+/pgsql_tmpN/'
BETIK
chmod +x /srv/loga-bak
ls /srv/cuzdan/data/log | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}/TARİH/'

# @example ddl
psql -q -c "CREATE TABLE hesaplar (id int PRIMARY KEY, bakiye numeric(12,2) NOT NULL)"
psql -q -c "INSERT INTO hesaplar SELECT g, g % 5000 FROM generate_series(1, 200000) AS g"
psql -q -c "ANALYZE hesaplar"
/srv/loga-bak "LOG:  statement:"

# @example yavas
PGAPPNAME=odeme psql -q -c "SELECT pg_sleep(0.3)" > /dev/null
PGAPPNAME=odeme psql -q -c "SELECT pg_sleep(0.1)" > /dev/null
/srv/loga-bak "odeme.*duration:"

# @example hata
PGAPPNAME=odeme psql -q -c "UPDATE hesaplar SET bakiye = bakiye - 100 WHERE id = 7 AND bakiye / 0 > 1"
/srv/loga-bak "division by zero" 1

# @example gecici
PGAPPNAME=rapor psql -q -c "SET work_mem = '64kB'" -c "SELECT id FROM hesaplar ORDER BY bakiye DESC, id LIMIT 1 OFFSET 199999" > /dev/null
/srv/loga-bak "temporary file" 1

# @example kilit
PGAPPNAME=gece-isi psql -q -c "BEGIN" -c "UPDATE hesaplar SET bakiye = bakiye + 1 WHERE id = 1" -c "SELECT pg_sleep(3)" -c "COMMIT" > /dev/null 2>&1 &
sleep 1
PGAPPNAME=odeme psql -q -c "UPDATE hesaplar SET bakiye = bakiye - 50 WHERE id = 1"
wait
/srv/loga-bak "still waiting|acquired" 3

# @example plan
PGAPPNAME=rapor psql -q -c "LOAD 'auto_explain'" -c "SET auto_explain.log_min_duration = 0" -c "SELECT bakiye FROM hesaplar WHERE id = 42" > /dev/null
/srv/loga-bak "plan:" 3

# @example json
grep -h "division by zero" /srv/cuzdan/data/log/*.json |
  grep -oE '"(user|dbname|application_name|error_severity|state_code|message|statement)":"[^"]*"'

# @example sifre
psql -q -c "CREATE ROLE muhasebe LOGIN PASSWORD 'deneme-sifre-123'"
/srv/loga-bak "ROLE muhasebe"
