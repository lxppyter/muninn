# 66.6 Database Page Layout: inside one 8 kB page.
# Kütüphane üyelik: a small table of members, read with pageinspect.

# @example kur
initdb -D /srv/uye > /dev/null 2>&1
cat >> /srv/uye/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
CONF
pg_ctl -D /srv/uye -l /srv/uye.log -w start > /dev/null
psql -qc "CREATE EXTENSION pageinspect" -c "CREATE TABLE uye (id int, ad text, telefon text)" -c "INSERT INTO uye VALUES (1, 'Elif', '555 0101'), (2, 'Can', NULL), (3, 'Deniz', '555 0303')"
psql -Atc "SHOW block_size"

# @example baslik
#? Sayfa başlığı (24 bayt). lower: satır işaretçilerinin sonu, upper: satırların başı. Aradaki boş alan.
psql -c "SELECT lower, upper, special, pagesize, version, upper - lower AS bos FROM page_header(get_raw_page('uye', 0))"

# @example isaretci
#? Satır işaretçileri (4'er bayt): her satırın sayfadaki yeri ve uzunluğu. Satırlar sayfanın sonundan geriye doğru yazılır.
psql -c "SELECT lp, lp_off, lp_len, t_xmin::text::int > 0 AS xmin_var, t_xmax, t_ctid, t_hoff, t_bits FROM heap_page_items(get_raw_page('uye', 0))"

# @example yeni-satir
#? Bir satır daha: lower 4 bayt arttı, upper satırın boyu kadar azaldı.
psql -qc "INSERT INTO uye VALUES (4, 'Ayşe', '555 0404')"
psql -c "SELECT lower, upper, upper - lower AS bos FROM page_header(get_raw_page('uye', 0))"
