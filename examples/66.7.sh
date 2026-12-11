# 66.7 Heap-Only Tuples (HOT): an update without touching the indexes.
# Otopark sensörü: a parking sensor table updates free-space counts all day.

# @example kur
initdb -D /srv/sensor > /dev/null 2>&1
cat >> /srv/sensor/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
CONF
pg_ctl -D /srv/sensor -l /srv/sensor.log -w start > /dev/null
psql -qc "CREATE EXTENSION pageinspect" -c "CREATE TABLE kat (id int PRIMARY KEY, ad text, bos_yer int, guncelleme timestamptz, notlar text) WITH (fillfactor = 70)" -c "ALTER TABLE kat ALTER COLUMN notlar SET STORAGE PLAIN" -c "INSERT INTO kat SELECT g, 'kat ' || g, 50, '2026-12-11 08:00', repeat('n', 600) FROM generate_series(1, 5) g" -c "CREATE INDEX kat_guncelleme_brin ON kat USING brin (guncelleme)"
echo kuruldu

# @example hot
#? bos_yer hiçbir indekste yok: HOT. Yeni sürüm aynı sayfada; t_ctid eskiden yeniye işaret ediyor.
psql -qc "UPDATE kat SET bos_yer = 49 WHERE id = 1"
psql -c "SELECT lp, lp_flags, t_ctid, (t_infomask2 & 16384) > 0 AS hot_guncellendi, (t_infomask2 & 32768) > 0 AS yalniz_heap FROM heap_page_items(get_raw_page('kat', 0)) ORDER BY lp"
#? İndekste yalnızca bir girdi var: yeni sürüm için indekse yazılmadı.
psql -Atc "SELECT 'indeks girdisi: ' || count(*) FROM bt_page_items('kat_pkey', 1)"

# @example indeksli
#? id indekste: bu güncelleme HOT olamaz, indekse yeni girdi eklenir.
psql -qc "UPDATE kat SET id = 10 WHERE id = 2"
psql -Atc "SELECT 'indeks girdisi: ' || count(*) FROM bt_page_items('kat_pkey', 1)"

# @example brin
#? BRIN özetleyen bir indekstir: indeksli sütunu değiştirmek HOT'u engellemez.
psql -qc "UPDATE kat SET guncelleme = '2026-12-11 09:00' WHERE id = 3"
psql -Atc "SELECT 'id=3 yeni sürümü yalnız heap: ' || ((t_infomask2 & 32768) > 0) FROM heap_page_items(get_raw_page('kat', 0)) WHERE t_ctid = (SELECT ctid FROM kat WHERE id = 3) AND t_xmax = 0"

# @example budama
#? Aynı satırı birkaç kez daha güncelleyip bir SELECT çalıştırıyoruz: VACUUM olmadan eski sürümler temizlenir, ilk işaretçi yönlendirmeye döner.
for i in 48 47 46 45 44 43 42 41 40 39 38 37 36 35 34 33 32 31 30 29; do psql -qc "UPDATE kat SET bos_yer = $i WHERE id = 1"; done
psql -qc "SELECT * FROM kat" > /dev/null
psql -c "SELECT lp, CASE lp_flags WHEN 0 THEN 'kullanılmıyor' WHEN 1 THEN 'normal' WHEN 2 THEN 'yönlendirme' WHEN 3 THEN 'ölü' END AS durum, CASE WHEN lp_flags = 2 THEN lp_off END AS hedef FROM heap_page_items(get_raw_page('kat', 0)) WHERE lp = 1"
psql -Atc "SELECT 'sayfadaki işaretçiler: ' || string_agg(d || ' ' || n, ', ' ORDER BY d) FROM (SELECT CASE lp_flags WHEN 0 THEN 'kullanılmıyor' WHEN 1 THEN 'normal' WHEN 2 THEN 'yönlendirme' WHEN 3 THEN 'ölü' END AS d, count(*) AS n FROM heap_page_items(get_raw_page('kat', 0)) GROUP BY 1) x"
psql -Atc "SELECT 'sayfa sayısı: ' || pg_relation_size('kat') / 8192"
