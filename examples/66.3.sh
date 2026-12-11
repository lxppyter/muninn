# 66.3 Free Space Map: where PostgreSQL looks for room for a new row.
# Depo: a warehouse deletes old stock records and inserts new ones.

# @example kur
initdb -D /srv/depo > /dev/null 2>&1
cat >> /srv/depo/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
CONF
pg_ctl -D /srv/depo -l /srv/depo.log -w start > /dev/null
psql -qc "CREATE EXTENSION pg_freespacemap" -c "CREATE TABLE stok (id int PRIMARY KEY, raf text, adet int)" -c "INSERT INTO stok SELECT g, 'R' || g % 40, g % 100 FROM generate_series(1, 2000) g" -c "VACUUM stok"
psql -Atc "SELECT 'stok: ' || pg_relation_size('stok') / 8192 || ' sayfa'"

# @example dolu
#? pg_freespace: her sayfa için haritada kayıtlı boş alan. Dolu sayfalar.
psql -c "SELECT blkno, avail FROM pg_freespace('stok') ORDER BY blkno LIMIT 4"

# @example sil
#? İlk 600 kaydı siliyoruz. Harita henüz bilmiyor: ölü satırlar hâlâ yer kaplıyor.
psql -qc "DELETE FROM stok WHERE id <= 600"
psql -c "SELECT blkno, avail FROM pg_freespace('stok') ORDER BY blkno LIMIT 4"
#? VACUUM ölü satırları temizledi ve haritayı güncelledi.
psql -qc "VACUUM stok"
psql -c "SELECT blkno, avail FROM pg_freespace('stok') ORDER BY blkno LIMIT 4"

# @example yeniden
#? Yeni kayıtlar boş yeri haritadan buldu: tablo büyümedi, ilk sayfalar doldu.
psql -qc "INSERT INTO stok SELECT g, 'R1', 1 FROM generate_series(3001, 3500) g"
psql -Atc "SELECT 'stok: ' || pg_relation_size('stok') / 8192 || ' sayfa'"
psql -Atc "SELECT 'yeni kayıtların sayfaları: ' || string_agg(DISTINCT (ctid::text::point)[0]::int::text, ', ') FROM stok WHERE id > 3000"

# @example hash
#? Tablonun ve B-tree indeksinin _fsm dosyası var; hash indeksin yok. Haritayı VACUUM oluşturur.
psql -qc "CREATE INDEX stok_id_hash ON stok USING hash (id)" -c "DELETE FROM stok WHERE id BETWEEN 601 AND 1800" -c "VACUUM stok" -c "VACUUM stok"
for i in stok stok_pkey stok_id_hash; do
  y=$(psql -Atc "SELECT pg_relation_filepath('$i')")
  [ -e /srv/depo/${y}_fsm ] && echo "$i: _fsm var" || echo "$i: _fsm yok"
done
