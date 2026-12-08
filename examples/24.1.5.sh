# 24.1.5 Preventing Transaction ID Wraparound Failures: datfrozenxid ages and
# the freeze settings, a forgotten prepared transaction holding the oldest
# xmin, pg_resetwal -x fast-forwarding the XID counter in a lab (with a zeroed
# pg_xact segment), the "must be vacuumed within" warning, VACUUM unable to
# freeze (cutoff far in the past) and entering failsafe, the stop limit error,
# and recovery with ROLLBACK PREPARED + VACUUM while autovacuum (even off)
# runs anti-wraparound vacuums. Database names and remaining counts in the
# warnings depend on autovacuum timing, so they are masked.

# @example kur
initdb -D /srv/defter/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/defter/veri/postgresql.conf
echo "autovacuum = off" >> /srv/defter/veri/postgresql.conf
echo "max_prepared_transactions = 5" >> /srv/defter/veri/postgresql.conf
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
psql -q -c "CREATE DATABASE defter"
psql -d defter -q -c "CREATE TABLE fisler (id int, tutar numeric)" -c "INSERT INTO fisler VALUES (1, 100)"
psql -c "SELECT name, setting FROM pg_settings WHERE name IN ('vacuum_freeze_min_age', 'vacuum_freeze_table_age', 'autovacuum_freeze_max_age', 'vacuum_failsafe_age') ORDER BY setting::bigint"
psql -c "SELECT datname, age(datfrozenxid) < 1000 AS genc FROM pg_database ORDER BY datname"

# @example yetim
psql -d defter -c "BEGIN" -c "INSERT INTO fisler VALUES (2, 250)" -c "PREPARE TRANSACTION 'ay_sonu'"
psql -c "SELECT gid, database FROM pg_prepared_xacts"

# @example ileri
pg_ctl -D /srv/defter/veri stop > /dev/null
pg_resetwal -x 2137000000 /srv/defter/veri
dd if=/dev/zero of=/srv/defter/veri/pg_xact/07F6 bs=8192 count=32 status=none
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
psql -d defter -c "SELECT datname, age(datfrozenxid) > 2000000000 AS cok_yasli FROM pg_database WHERE datname = 'defter'"

# @example uyari
psql -d defter -c "INSERT INTO fisler VALUES (3, 75)" 2>&1 | sed -E 's/database "[a-z0-9]+"/database "…"/; s/within [0-9]+/within …/'

# @example vacuum
psql -d defter -c "VACUUM fisler" 2>&1 | grep -v 'You might' | sed -E 's/database "[a-z0-9]+"/database "…"/; s/within [0-9]+/within …/'
psql -c "SELECT gid, age(transaction) > 2000000000 AS cok_yasli FROM pg_prepared_xacts"

# @example dur error
pg_ctl -D /srv/defter/veri stop > /dev/null
pg_resetwal -x 2145000000 /srv/defter/veri > /dev/null
dd if=/dev/zero of=/srv/defter/veri/pg_xact/07FD bs=8192 count=32 status=none
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
psql -d defter -c "SELECT count(*) FROM fisler"
psql -d defter -c "INSERT INTO fisler VALUES (3, 75)" 2>&1 | sed -E 's/database "[a-z0-9]+"/database "…"/'
exit 1

# @example kurtar
psql -d defter -c "ROLLBACK PREPARED 'ay_sonu'"
psql -d defter -q -c "VACUUM" 2> /dev/null
until [ "$(psql -Atc "SELECT bool_and(age(datfrozenxid) < 200000000) FROM pg_database")" = t ]; do sleep 1; done
psql -c "SELECT datname, age(datfrozenxid) < 200000000 AS guvenli FROM pg_database ORDER BY datname"
psql -d defter -c "INSERT INTO fisler VALUES (3, 75)"
