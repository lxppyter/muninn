# F.25 pg_buffercache: what is in shared_buffers right now.
# Eczane deposu: the DBA checks which tables live in memory.

# @example kur
initdb -D /srv/ecza > /dev/null 2>&1
cat >> /srv/ecza/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
CONF
pg_ctl -D /srv/ecza -l /srv/ecza.log -w start > /dev/null
psql -qc "CREATE EXTENSION pg_buffercache" -c "CREATE TABLE ilac (id int PRIMARY KEY, ad text, stok int)" -c "INSERT INTO ilac SELECT g, 'ilaç ' || g, g % 500 FROM generate_series(1, 100000) g" -c "CREATE TABLE recete (id int, ilac_id int, tarih date)" -c "INSERT INTO recete SELECT g, g % 100000, date '2026-01-01' + g % 300 FROM generate_series(1, 50000) g" -c "VACUUM ANALYZE"
psql -Atc "SELECT 'shared_buffers: ' || current_setting('shared_buffers') || ' = ' || count(*) || ' tampon' FROM pg_buffercache"

# @example tablolar
#? Yeniden başlatıp yalnızca ilac'ı okuyoruz. Hangi tablo kaç tampon kaplıyor? (Dokümandaki örnek sorgu.)
pg_ctl -D /srv/ecza -l /srv/ecza.log -w restart > /dev/null
psql -qc "SELECT count(*) FROM ilac" > /dev/null
psql -c "SELECT c.relname, count(*) AS tampon, pg_relation_size(c.oid) / 8192 AS tablo_sayfasi FROM pg_buffercache b JOIN pg_class c ON b.relfilenode = pg_relation_filenode(c.oid) AND b.reldatabase IN (0, (SELECT oid FROM pg_database WHERE datname = current_database())) WHERE c.relname IN ('ilac', 'recete', 'ilac_pkey') GROUP BY c.oid, c.relname ORDER BY 1"

# @example kirli
#? Güncellenen sayfalar kirli: diske henüz yazılmadı. CHECKPOINT yazınca temizlenir.
psql -qc "UPDATE ilac SET stok = stok - 1 WHERE id <= 2000"
psql -Atc "SELECT 'kirli ilac tamponu: ' || count(*) FROM pg_buffercache b WHERE b.relfilenode = pg_relation_filenode('ilac') AND isdirty"
psql -qc "CHECKPOINT"
psql -Atc "SELECT 'CHECKPOINT sonrası: ' || count(*) FROM pg_buffercache b WHERE b.relfilenode = pg_relation_filenode('ilac') AND isdirty"

# @example ozet
#? Bütün önbelleğin özeti. Kullanılan tampon sayısı katalog erişimine göre değişir: maskeli.
psql -Atc "SELECT 'kullanılan > 0: ' || (buffers_used > 0) || ', kullanılmayan > 0: ' || (buffers_unused > 0) || ', toplam: ' || (buffers_used + buffers_unused) FROM pg_buffercache_summary()"

# @example tahliye
#? pg_buffercache_evict_relation: bir tablonun tamponlarını boşaltmak (yalnızca süper kullanıcı, test için).
psql -c "SELECT buffers_evicted > 0 AS bosaltildi FROM pg_buffercache_evict_relation('ilac')"
psql -Atc "SELECT 'ilac tamponu: ' || count(*) FROM pg_buffercache WHERE relfilenode = pg_relation_filenode('ilac')"
