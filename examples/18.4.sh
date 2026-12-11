# 18.4 Managing Kernel Resources: shared memory, huge pages, limits, OOM.
# Banka: a bank branch's DBA prepares a new Linux server for PostgreSQL.

# @example kur
initdb -D /srv/banka > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/banka/postgresql.conf
echo "kuruldu"

# @example hesap
#? Çalışma zamanında hesaplanan parametreler: sunucuyu başlatmadan, -C ile okunur.
echo "shared_memory_size (MB): $(postgres -D /srv/banka -C shared_memory_size)"
echo "shared_memory_size_in_huge_pages: $(postgres -D /srv/banka -C shared_memory_size_in_huge_pages)"
echo "num_os_semaphores: $(postgres -D /srv/banka -C num_os_semaphores)"
#? shared_buffers büyüyünce gereken bellek ve huge page sayısı da büyür.
echo "shared_buffers=1GB ile shared_memory_size (MB): $(postgres -D /srv/banka -C shared_memory_size -c shared_buffers=1GB)"
echo "shared_buffers=1GB ile huge page: $(postgres -D /srv/banka -C shared_memory_size_in_huge_pages -c shared_buffers=1GB)"
#? Bu makinenin huge page boyutu ve ayrılmış huge page sayısı.
grep -E '^(Hugepagesize|HugePages_Total)' /proc/meminfo

# @example bellek-turu
#? Varsayılanlar, bu sunucunun kendi değerleri.
pg_ctl -D /srv/banka -l /srv/banka.log -w start > /dev/null
psql -Atc "SELECT name || ' = ' || setting FROM pg_settings WHERE name IN ('shared_memory_type', 'dynamic_shared_memory_type', 'huge_pages', 'huge_pages_status', 'max_files_per_process', 'restart_after_crash') ORDER BY name"

# @example huge-on error
#? huge_pages = on: yeterli huge page yoksa sunucu başlamaz.
pg_ctl -D /srv/banka -w stop > /dev/null
echo "huge_pages = on" >> /srv/banka/postgresql.conf
: > /srv/banka.log
pg_ctl -D /srv/banka -l /srv/banka.log -w start > /dev/null 2>&1
st=$?
grep -E '^(FATAL|HINT)' /srv/banka.log | sed -E 's/[0-9]+ bytes/N bytes/'
sed -i '/^huge_pages = on/d' /srv/banka/postgresql.conf
exit $st

# @example limit
#? Süreç başına açık dosya sınırı ve çekirdeğin toplam sınırı.
echo "ulimit -n: $(ulimit -n)"
[ -r /proc/sys/fs/file-max ] && echo "fs.file-max okunabiliyor"

# @example oom
#? OOM killer'ın bir backend'i öldürdüğünü taklit ediyoruz: kill -9.
pg_ctl -D /srv/banka -l /srv/banka.log -w start > /dev/null
psql -Atc "SELECT pg_sleep(60)" > /dev/null 2>&1 &
sleep 1
kurban=$(psql -Atc "SELECT pid FROM pg_stat_activity WHERE query LIKE 'SELECT pg_sleep%' AND pid <> pg_backend_pid()")
: > /srv/banka.log
kill -9 $kurban
sleep 3
grep -oE '^(LOG|WARNING|DETAIL):  (client backend|terminating any other|all server processes terminated|database system is ready).*' /srv/banka.log | sed -E 's/PID [0-9]+/PID N/'
psql -Atc "SELECT 'sunucu yeniden hazır'"
#? Postmaster'ın OOM skoru ayarı ve çocuk süreçlerinki.
pm=$(head -1 /srv/banka/postmaster.pid)
echo "postmaster oom_score_adj: $(cat /proc/$pm/oom_score_adj)"
