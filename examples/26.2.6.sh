# 26.2.6 Replication Slots: a standby created with its own slot, the slot in
# pg_replication_slots, the slot holding WAL while the standby is down,
# max_slot_wal_keep_size invalidating the slot, the standby unable to resume,
# and dropping a slot.

# @example kur
initdb -D /srv/lokanta/birincil > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/lokanta/birincil/postgresql.conf
pg_ctl -D /srv/lokanta/birincil -l /srv/lokanta/birincil.log start > /dev/null
psql -q -c "CREATE DATABASE lokanta"
psql -d lokanta -q -c "CREATE TABLE siparisler (id serial PRIMARY KEY, masa int, tutar numeric)"
pg_basebackup -D /srv/lokanta/replika -R -C -S sube_replika -c fast
grep -o "primary_slot_name = '[a-z_]*'" /srv/lokanta/replika/postgresql.auto.conf
pg_ctl -D /srv/lokanta/replika -o "-p 5433" -l /srv/lokanta/replika.log start -w > /dev/null
until [ "$(psql -Atc "SELECT active FROM pg_replication_slots")" = "t" ]; do sleep 0.2; done
psql -c "SELECT slot_name, slot_type, active, wal_status FROM pg_replication_slots"

# @example tutma
pg_ctl -D /srv/lokanta/replika stop > /dev/null
for i in $(seq 1 6); do
  psql -d lokanta -q -c "INSERT INTO siparisler (masa, tutar) SELECT g % 20, 100 FROM generate_series(1, 1000) g"
  psql -q -c "SELECT pg_switch_wal()" > /dev/null
done
psql -q -c "CHECKPOINT"
psql -c "SELECT slot_name, active, wal_status, pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS tutulan_wal FROM pg_replication_slots"

# @example sinir
psql -q -c "ALTER SYSTEM SET max_slot_wal_keep_size = '64MB'" -c "SELECT pg_reload_conf()"
for i in $(seq 1 4); do
  psql -d lokanta -q -c "INSERT INTO siparisler (masa, tutar) SELECT g % 20, 100 FROM generate_series(1, 1000) g"
  psql -q -c "SELECT pg_switch_wal()" > /dev/null
done
psql -q -c "CHECKPOINT"
grep -A 1 'invalidating obsolete replication slot' /srv/lokanta/birincil.log
psql -c "SELECT slot_name, active, wal_status, restart_lsn FROM pg_replication_slots"

# @example kopuk error
pg_ctl -D /srv/lokanta/replika -o "-p 5433" -l /srv/lokanta/replika2.log start -w > /dev/null
until grep -q 'FATAL' /srv/lokanta/replika2.log; do sleep 0.2; done
grep -m 1 'FATAL' /srv/lokanta/replika2.log
pg_ctl -D /srv/lokanta/replika stop > /dev/null
exit 1

# @example sil
psql -c "SELECT pg_drop_replication_slot('sube_replika')"
psql -c "SELECT count(*) AS slot FROM pg_replication_slots"
