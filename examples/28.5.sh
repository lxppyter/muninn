# 28.5 WAL Configuration: segment files, max_wal_size as a soft limit, restartpoints.
# Lojistik: a logistics firm loads a large daily import and watches pg_wal.

# @example kur
#? max_wal_size bilerek küçük: 64 MB. min_wal_size 32 MB.
initdb -D /srv/lojistik > /dev/null 2>&1
sed -i "1i host replication all 127.0.0.1/32 trust" /srv/lojistik/pg_hba.conf
cat >> /srv/lojistik/postgresql.conf <<'CONF'
log_line_prefix = ''
max_wal_size = 64MB
min_wal_size = 32MB
autovacuum = off
CONF
pg_ctl -D /srv/lojistik -l /srv/lojistik.log -o "-p 5433" -w start > /dev/null
psql -p 5433 -qc "CREATE TABLE sevkiyat (id int, rota text, agirlik numeric)" -c "CHECKPOINT"
echo "pg_wal'daki segment dosyası: $(ls /srv/lojistik/pg_wal | grep -c '^[0-9A-F]\{24\}$')"

# @example asim
#? Tek bir büyük COPY: yük sırasında pg_wal, max_wal_size'ı aşar. Bitince checkpoint fazlayı siler.
psql -p 5433 -qc "INSERT INTO sevkiyat SELECT g, 'rota-' || g % 50, g % 900 FROM generate_series(1, 3000000) g" &
enbuyuk=0
while kill -0 $! 2>/dev/null; do
  n=$(du -sm /srv/lojistik/pg_wal | cut -f1); [ "$n" -gt "$enbuyuk" ] && enbuyuk=$n; sleep 0.2
done
[ "$enbuyuk" -gt 64 ] && echo "yük sırasında pg_wal 64 MB'ı aştı"
psql -p 5433 -qc "CHECKPOINT" -c "CHECKPOINT"
n=$(du -sm /srv/lojistik/pg_wal | cut -f1)
[ "$n" -le 80 ] && echo "iki checkpoint'ten sonra pg_wal yeniden sınırın altında"
grep -m1 -A1 "checkpoints are occurring too frequently" /srv/lojistik.log | sed -E 's/\([0-9]+ seconds? apart\)/(N seconds apart)/'

# @example restartpoint
#? Bekleme sunucusu checkpoint yapmaz, restartpoint yapar; yalnızca birincilin checkpoint kayıtlarında.
pg_basebackup -h 127.0.0.1 -p 5433 -D /srv/lojistik-yedek -R
pg_ctl -D /srv/lojistik-yedek -l /srv/lojistik-yedek.log -o "-p 5434" -w start > /dev/null
sleep 1
psql -p 5434 -Atc "SELECT pg_stat_reset_shared('checkpointer')" > /dev/null
psql -p 5434 -qc "CHECKPOINT"
psql -p 5434 -Atc "SELECT 'birincilde yeni checkpoint yokken: done=' || restartpoints_done FROM pg_stat_checkpointer"
psql -p 5433 -qc "INSERT INTO sevkiyat VALUES (0, 'x', 1)" -c "CHECKPOINT"
sleep 2
psql -p 5434 -qc "CHECKPOINT"
psql -p 5434 -Atc "SELECT 'birincilde checkpoint''ten sonra: done=' || restartpoints_done FROM pg_stat_checkpointer"
