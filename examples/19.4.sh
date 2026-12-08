# 19.4 Resource Consumption: huge_pages = on on a machine without huge pages.

# @example huge-pages error
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için peer, TCP/IP bağlantıları için scram-sha-256 yöntemini pg_hba.conf'a yazar. Çıktısı gizlenir.
initdb -D /srv/kargo/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null 2>&1
#? AYAR satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır ve huge_pages = on ile sunucuyu huge page kullanmaya zorlar.
cat >> /srv/kargo/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
huge_pages = on
AYAR
#? Sunucuyu başlatmayı dener; makinede huge page olmadığı için sunucu açılamaz.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start

# @example huge-pages-log
#? Sunucu logundaki LOG, FATAL, HINT ve DETAIL mesajlarını gösterir; açılış satırını dışarıda bırakır.
grep -oE "(LOG|FATAL|HINT|DETAIL):.*" /srv/kargo/sunucu.log | grep -v "starting PostgreSQL"
