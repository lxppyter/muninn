# 19.5 Write Ahead Log: a server with a tiny max_wal_size under a bulk load.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için peer, TCP/IP bağlantıları için scram-sha-256 yöntemini pg_hba.conf'a yazar. Çıktısı gizlenir.
initdb -D /srv/otel/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null 2>&1
#? AYAR satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır ve max_wal_size ile min_wal_size'ı 32MB gibi çok küçük bir değere indirir.
cat >> /srv/otel/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
max_wal_size = 32MB
min_wal_size = 32MB
AYAR
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/otel/data -l /srv/otel/sunucu.log start > /dev/null
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo ok

# @example yukle
#? 1 milyon satırlık rezervasyonlar tablosunu oluşturur; bu yükleme çok WAL üretir.
psql -q -c "CREATE TABLE rezervasyonlar AS SELECT g AS id, md5(g::text) AS not_ FROM generate_series(1, 1000000) AS g"
#? not_ kolonuna indeks oluşturur; bu da WAL üretir.
psql -q -c "CREATE INDEX ON rezervasyonlar (not_)"
#? Sunucu logunda ilk checkpoint başlangıç satırını ve checkpoint'in neden başladığını bulur.
grep -m1 -oE "checkpoint starting: [a-z]+" /srv/otel/sunucu.log
#? Sunucu logunda checkpoint'lerin çok sık olduğu uyarısını bulur.
grep -m1 -oE "LOG:  checkpoints are occurring too frequently" /srv/otel/sunucu.log
#? Uyarının yanındaki HINT satırını, yani önerilen çözümü gösterir.
grep -m1 -oE "HINT:  Consider increasing.*" /srv/otel/sunucu.log

# @example sayac
#? pg_stat_checkpointer'dan zamanlanmış (num_timed) ve istenen (num_requested) checkpoint olup olmadığını gösterir.
psql -c "SELECT num_timed > 0 AS zamanli_var, num_requested > 0 AS istenen_var FROM pg_stat_checkpointer"
