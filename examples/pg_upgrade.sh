# pg_upgrade: what 18.6 did not cover. An unsupported reg* column, link
# mode and what it does to the old cluster, the old cluster's way back,
# extension update and delete scripts.
# Muhasebe: an accounting office upgrades 18 to 19 on a small disk.

# @example kur
#? PostgreSQL 18 kümesi; bir tabloda regproc tipinde bir sütun var.
/usr/lib/postgresql/18/bin/initdb -D /srv/muhasebe/18 > /dev/null 2>&1
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/muhasebe/18 -l /srv/muhasebe/18.log -w start > /dev/null
psql -q <<'SQL'
CREATE TABLE fatura (id int PRIMARY KEY, tutar numeric);
INSERT INTO fatura SELECT g, g * 10 FROM generate_series(1, 10000) g;
CREATE TABLE kural (ad text, kontrol regproc);
INSERT INTO kural VALUES ('tutar pozitif', 'int4abs');
SQL
psql -Atc "SELECT pg_relation_filepath('fatura')" > /srv/muhasebe/fatura.yol
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/muhasebe/18 -w stop > /dev/null
#? Yeni küme 19 ile.
initdb -D /srv/muhasebe/19 > /dev/null 2>&1
echo hazır

# @example reg error
#? --check, desteklenmeyen reg* sütununu bulur.
cd /srv/muhasebe
pg_upgrade -b /usr/lib/postgresql/18/bin -d /srv/muhasebe/18 -D /srv/muhasebe/19 --check --link 2>&1 | sed -n '/reg\*/,$p' | sed -E 's|/srv/muhasebe/19/pg_upgrade_output.d/[0-9T.]+/|19/pg_upgrade_output.d/<zaman>/|'
KOD=${PIPESTATUS[0]}
#? Sorunlu sütunların listesi.
cat /srv/muhasebe/19/pg_upgrade_output.d/*/tables_using_reg.txt
exit $KOD

# @example duzelt
#? Sütunu text'e çevirir ve yeniden kontrol eder; --link ile kipe özgü kontroller de yapılır.
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/muhasebe/18 -l /srv/muhasebe/18.log -w start > /dev/null
psql -qc "ALTER TABLE kural ALTER COLUMN kontrol TYPE text"
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/muhasebe/18 -w stop > /dev/null
cd /srv/muhasebe
pg_upgrade -b /usr/lib/postgresql/18/bin -d /srv/muhasebe/18 -D /srv/muhasebe/19 --check --link | tail -2

# @example link
#? Asıl yükseltme, kopyalamadan: sert bağlarla (hard link).
cd /srv/muhasebe
pg_upgrade -b /usr/lib/postgresql/18/bin -d /srv/muhasebe/18 -D /srv/muhasebe/19 --link > /dev/null
echo "çıkış kodu: $?"
#? fatura tablosunun dosyası artık iki kümede ortak: bağ sayısı 2, inode aynı.
F=$(cat /srv/muhasebe/fatura.yol)
stat -c '%h bağ, inode %i: %n' /srv/muhasebe/18/$F /srv/muhasebe/19/$F | sed -E 's|/srv/muhasebe/||; s/inode [0-9]+/inode N/'
[ $(stat -c %i /srv/muhasebe/18/$F) = $(stat -c %i /srv/muhasebe/19/$F) ] && echo "aynı dosya"
#? Eski kümenin kontrol dosyasının sonuna .old eklendi.
ls /srv/muhasebe/18/global | grep pg_control
#? Eski kümeyi silmek için oluşturulan betik.
cat /srv/muhasebe/delete_old_cluster.sh

# @example geri-don
#? Yeni küme hiç başlatılmadıysa: .old'u kaldırınca eski küme yeniden açılır.
mv /srv/muhasebe/18/global/pg_control.old /srv/muhasebe/18/global/pg_control
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/muhasebe/18 -l /srv/muhasebe/18.log -w start > /dev/null
psql -Atc "SELECT current_setting('server_version_num') || ': ' || count(*) || ' fatura' FROM fatura"
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/muhasebe/18 -w stop > /dev/null
