# F.31 pg_prewarm: loading a table into the cache before users ask for it.
# Kargo takip: after a restart the first queries are slow; the DBA warms the cache.

# @example kur
initdb -D /srv/takip > /dev/null 2>&1
cat >> /srv/takip/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
shared_preload_libraries = 'pg_prewarm'
pg_prewarm.autoprewarm_interval = 0
CONF
pg_ctl -D /srv/takip -l /srv/takip.log -w start > /dev/null
psql -qc "CREATE EXTENSION pg_prewarm" -c "CREATE EXTENSION pg_buffercache" -c "CREATE TABLE gonderi (id int PRIMARY KEY, durum text, sube int)" -c "INSERT INTO gonderi SELECT g, 'yolda', g % 80 FROM generate_series(1, 100000) g" -c "VACUUM ANALYZE gonderi"
psql -Atc "SELECT 'gonderi: ' || pg_relation_size('gonderi') / 8192 || ' sayfa'"

# @example soguk
#? Yeniden başlatma sonrası soğuk önbellek: ilk sorgu bloklarını diskten okuyor (read).
pg_ctl -D /srv/takip -m fast -w stop > /dev/null
rm -f /srv/takip/autoprewarm.blocks
pg_ctl -D /srv/takip -l /srv/takip.log -w start > /dev/null
psql -At -c "EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, SUMMARY OFF) SELECT count(*) FROM gonderi WHERE sube = 7" | grep -m1 Buffers

# @example isit
#? pg_prewarm: tabloyu tampon önbelleğine yükler, okunan blok sayısını döndürür. Sonra aynı sorgu yalnızca hit.
pg_ctl -D /srv/takip -m fast -w stop > /dev/null
rm -f /srv/takip/autoprewarm.blocks
pg_ctl -D /srv/takip -l /srv/takip.log -w start > /dev/null
psql -Atc "SELECT 'ısıtılan blok: ' || pg_prewarm('gonderi')"
psql -At -c "EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, SUMMARY OFF) SELECT count(*) FROM gonderi WHERE sube = 7" | grep -m1 Buffers

# @example otomatik
#? autoprewarm: kapanırken önbelleğin listesini autoprewarm.blocks'a yazar, açılışta aynı blokları yükler.
psql -qc "SELECT count(*) FROM gonderi" > /dev/null
pg_ctl -D /srv/takip -m fast -w stop > /dev/null
ls /srv/takip | grep autoprewarm
pg_ctl -D /srv/takip -l /srv/takip.log -w start > /dev/null
for i in $(seq 1 20); do grep -q "autoprewarm successfully prewarmed" /srv/takip.log && break; sleep 0.5; done
grep -oE "autoprewarm successfully prewarmed [0-9]+ of [0-9]+ previously-loaded blocks" /srv/takip.log | tail -1 | sed -E 's/[0-9]+ of [0-9]+/N of N/'
psql -Atc "SELECT 'gonderi tamponu, hiç sorgu yokken: ' || count(*) FROM pg_buffercache WHERE relfilenode = pg_relation_filenode('gonderi')"
