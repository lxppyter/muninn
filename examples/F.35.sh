# F.35 pgstattuple: exact numbers for bloat.
# Kafeterya: a staff canteen's order table is updated all day; how bloated is it?

# @example kur
initdb -D /srv/kafeterya > /dev/null 2>&1
cat >> /srv/kafeterya/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
CONF
pg_ctl -D /srv/kafeterya -l /srv/kafeterya.log -w start > /dev/null
psql -qc "CREATE EXTENSION pgstattuple" -c "CREATE TABLE siparis (id int PRIMARY KEY, menu text, durum text)" -c "INSERT INTO siparis SELECT g, 'menü ' || g % 12, 'hazır' FROM generate_series(1, 100000) g" -c "VACUUM siparis"
echo kuruldu

# @example temiz
#? Yeni tablo: ölü satır yok, az boş alan.
psql -c "SELECT table_len / 8192 AS sayfa, tuple_count, dead_tuple_count, round(tuple_percent) AS canli_yuzde, round(free_percent) AS bos_yuzde FROM pgstattuple('siparis')"
#? Birincil anahtar indeksi: yeni bir B-tree'de yaprak yoğunluğu.
psql -c "SELECT leaf_pages, round(avg_leaf_density) AS yogunluk FROM pgstatindex('siparis_pkey')"

# @example sisme
#? Tablonun yarısı güncellendi, VACUUM yok: ölü satırlar.
psql -qc "UPDATE siparis SET durum = 'teslim' WHERE id % 2 = 0"
psql -c "SELECT table_len / 8192 AS sayfa, tuple_count, dead_tuple_count, round(dead_tuple_percent) AS olu_yuzde, round(free_percent) AS bos_yuzde FROM pgstattuple('siparis')"
#? VACUUM ölüleri boş alana çevirir; dosya küçülmez.
psql -qc "VACUUM siparis"
psql -c "SELECT table_len / 8192 AS sayfa, dead_tuple_count, round(free_percent) AS bos_yuzde FROM pgstattuple('siparis')"

# @example yaklasik
#? pgstattuple_approx: görünürlük haritasında all-visible olan sayfaları atlar. VACUUM'dan sonra hiç sayfa taranmadı.
psql -c "SELECT table_len / 8192 AS sayfa, round(scanned_percent) AS taranan_yuzde, dead_tuple_count, round(approx_free_percent) AS bos_yuzde FROM pgstattuple_approx('siparis')"

# @example indeks
#? Güncellemeden sonra indeks: yaprak sayfaları arttı, yoğunluk düştü. Sonra satırların çoğunu silip VACUUM.
psql -c "SELECT leaf_pages, round(avg_leaf_density) AS yogunluk FROM pgstatindex('siparis_pkey')"
psql -qc "DELETE FROM siparis WHERE id % 4 <> 0" -c "VACUUM siparis"
psql -c "SELECT leaf_pages, round(avg_leaf_density) AS yogunluk FROM pgstatindex('siparis_pkey')"
