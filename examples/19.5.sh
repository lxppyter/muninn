# 19.5 Write Ahead Log: a server with a tiny max_wal_size under a bulk load.

# @example kur
initdb -D /srv/otel/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null 2>&1
cat >> /srv/otel/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
max_wal_size = 32MB
min_wal_size = 32MB
AYAR
pg_ctl -D /srv/otel/data -l /srv/otel/sunucu.log start > /dev/null
echo ok

# @example yukle
psql -q -c "CREATE TABLE rezervasyonlar AS SELECT g AS id, md5(g::text) AS not_ FROM generate_series(1, 1000000) AS g"
psql -q -c "CREATE INDEX ON rezervasyonlar (not_)"
grep -m1 -oE "checkpoint starting: [a-z]+" /srv/otel/sunucu.log
grep -m1 -oE "LOG:  checkpoints are occurring too frequently" /srv/otel/sunucu.log
grep -m1 -oE "HINT:  Consider increasing.*" /srv/otel/sunucu.log

# @example sayac
psql -c "SELECT num_timed > 0 AS zamanli_var, num_requested > 0 AS istenen_var FROM pg_stat_checkpointer"
