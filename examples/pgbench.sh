# pgbench: a load test. Kargo: before changing a setting, measure.
# Timings change on every run, so sed hides the numbers in tps and latency lines;
# transaction counts (-t) and table sizes stay as they are.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/yuk/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/yuk/data -l /srv/yuk/sunucu.log -w start > /dev/null
#? Test için ayrı bir veritabanı oluşturur.
createdb yuktest

# @example init
#? Ölçek 5 ile dört tabloyu oluşturur ve doldurur; -q ilerleme mesajlarını azaltır, sed süreleri gizler.
pgbench -i -s 5 -q yuktest 2>&1 | sed -E 's/[0-9]+\.[0-9]+ s/N s/g'
#? Tabloların satır sayıları.
psql -d yuktest -c "SELECT 'branches' AS tablo, count(*) FROM pgbench_branches UNION ALL SELECT 'tellers', count(*) FROM pgbench_tellers UNION ALL SELECT 'accounts', count(*) FROM pgbench_accounts UNION ALL SELECT 'history', count(*) FROM pgbench_history"

# @example calistir
#? 4 istemci, 2 iş parçacığı, her istemci 200 işlem; sed değişen sayıları N ile gizler.
pgbench -c 4 -j 2 -t 200 yuktest 2>&1 | sed -E '/^(latency|initial|tps)/s/[0-9]+\.[0-9]+/N/g; /pgbench \(/d'

# @example script
#? Kendi senaryomuz: en çok gönderi alan şubeyi soran bir okuma; :scale pgbench'in ölçek değişkeni.
cat > /srv/yuk/okuma.sql <<'S'
\set bid random(1, :scale)
SELECT count(*) FROM pgbench_accounts WHERE bid = :bid AND abalance > 0;
S
#? Senaryoyu -f ile, komut başına gecikmeyi -r ile çalıştırır.
pgbench -n -c 2 -t 20 -f /srv/yuk/okuma.sql -r yuktest 2>&1 | sed -E '/^(latency|initial|tps)/s/[0-9]+\.[0-9]+/N/g; /^ +[0-9]+\.[0-9]+ +[0-9]+ /s/^ +[0-9]+\.[0-9]+/  N/; /pgbench \(/d'

# @example karisik
#? İki yerleşik senaryoyu ağırlıklarla karıştırır: işlemlerin yaklaşık %80'i yalnızca okuma.
pgbench -n -c 2 -t 100 -b select-only@8 -b tpcb-like@2 yuktest 2>&1 | grep -E '^(transaction type|SQL script|number of trans|number of failed| - weight)' | sed -E 's/[0-9]+ transactions \([0-9.]+% of total\)/X transactions/; s/[0-9]+\/200 transactions/X/'

# @example script-olcek
#? Aynı senaryo -s 5 ile: ölçek artık doğru.
pgbench -n -s 5 -c 2 -t 20 -f /srv/yuk/okuma.sql yuktest 2>&1 | grep -E '^(transaction type|scaling factor|number of transactions actually)'
