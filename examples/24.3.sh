# 24.3 Log File Maintenance: logging_collector writing into log/ with a
# strftime file name, pg_current_logfile() and pg_ls_logdir(), rotating with
# pg_rotate_logfile() and pg_ctl logrotate, size-based rotation, and jsonlog
# read back with pg_read_file. Times in file names are masked in SQL.

# @example kur
initdb -D /srv/kuyum/veri > /dev/null 2>&1
cat >> /srv/kuyum/veri/postgresql.conf <<'AYAR'
logging_collector = on
log_directory = 'log'
log_filename = 'kuyum-%H%M%S.log'
AYAR
pg_ctl -D /srv/kuyum/veri -l /srv/kuyum/baslangic.log start > /dev/null
psql -c "SHOW log_destination" -c "SHOW log_line_prefix"
psql -c "SELECT regexp_replace(pg_current_logfile(), '[0-9]{6}', 'HHMMSS') AS dosya"
sed -E 's/^[^]]*] //' /srv/kuyum/baslangic.log

# @example dondur
sleep 1
psql -c "SELECT pg_rotate_logfile()"
sleep 1
pg_ctl -D /srv/kuyum/veri logrotate
sleep 1
psql -c "SELECT count(*) AS dosya_sayisi FROM pg_ls_logdir()"

# @example boyut
psql -q -c "ALTER SYSTEM SET log_rotation_size = '100kB'" -c "ALTER SYSTEM SET log_statement = 'all'" -c "SELECT pg_reload_conf()" > /dev/null
sleep 1
for i in $(seq 1 1500); do echo "SELECT 'Altın Kuyumculuk satış raporu $i';"; done | psql -q > /dev/null
until [ "$(psql -Atc "SELECT count(*) > 3 FROM pg_ls_logdir()")" = t ]; do sleep 1; done
psql -c "SELECT count(*) > 3 AS yeni_dosya, max(size) < 200 * 1024 AS hepsi_kucuk FROM pg_ls_logdir()"

# @example json
psql -q -c "ALTER SYSTEM SET log_destination = 'stderr,jsonlog'" -c "ALTER SYSTEM RESET log_statement" -c "SELECT pg_reload_conf()" > /dev/null
sleep 1
psql -c "SELECT regexp_replace(pg_current_logfile('jsonlog'), '[0-9]{6}', 'HHMMSS') AS dosya"
psql -c "SELECT 1 / 0"
sleep 1
psql -c "SELECT j->>'error_severity' AS seviye, j->>'state_code' AS kod, j->>'message' AS mesaj, j->>'statement' AS komut FROM regexp_split_to_table(pg_read_file(pg_current_logfile('jsonlog')), E'\n') AS satir, LATERAL (SELECT satir::json) AS t(j) WHERE satir <> '' AND j->>'error_severity' = 'ERROR'"
