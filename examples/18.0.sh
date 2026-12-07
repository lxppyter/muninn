# 18.0 Reading the command-line examples: psql options, heredocs,
# ON_ERROR_STOP and exit codes, and the shell pieces used in Part III.

# @example kur
initdb -D /srv/sayfa/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/sayfa/data/postgresql.conf
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log start > /dev/null
psql -q -c "CREATE DATABASE magaza"
psql -q -d magaza -c "CREATE TABLE kitaplar (id int PRIMARY KEY, baslik text, stok int)" \
  -c "INSERT INTO kitaplar VALUES (1, 'Kuyucaklı Yusuf', 12), (2, 'Tutunamayanlar', 4)"
echo "sunucu hazır"

# @example c
psql -d magaza -c "SELECT * FROM kitaplar ORDER BY id"

# @example at
psql -d magaza -Atc "SELECT baslik, stok FROM kitaplar ORDER BY id"

# @example heredoc
psql -d magaza <<'SQL'
UPDATE kitaplar SET stok = stok - 1 WHERE id = 1;
SELECT baslik, stok FROM kitaplar WHERE id = 1;
SQL

# @example devam
psql -d magaza <<'SQL'
INSERT INTO kitaplar VALUES (1, 'Çift kayıt', 1);
SELECT count(*) AS kitap FROM kitaplar;
SQL
echo "çıkış kodu: $?"

# @example dur
psql -v ON_ERROR_STOP=1 -d magaza <<'SQL'
INSERT INTO kitaplar VALUES (1, 'Çift kayıt', 1);
SELECT count(*) AS kitap FROM kitaplar;
SQL
echo "çıkış kodu: $?"

# @example meta
psql -d magaza -c '\dt'

# @example kabuk
for db in postgres magaza; do
  psql -d $db -Atc "SELECT current_database()"
done
psql -d magaza -c "SELECT pg_sleep(2)" > /dev/null &
sleep 1
psql -Atc "SELECT count(*) || ' oturum uyuyor' FROM pg_stat_activity WHERE wait_event = 'PgSleep'"
wait
grep -c "database system is ready" /srv/sayfa/sunucu.log
