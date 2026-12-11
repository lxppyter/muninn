# psql 7: making psql your own. Mimar: a project database.
# A startup file (pointed to with PSQLRC so the container's home stays clean),
# -X to skip it, a version-specific file, a query kept in a variable, and the
# prompt seen in a real terminal session (script gives psql a terminal).

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/mimar/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/mimar/data -l /srv/mimar/sunucu.log -w start > /dev/null
#? proje veritabanını oluşturur ve içine küçük bir tablo koyar.
createdb proje
psql -q -d proje -c "CREATE TABLE paftalar (no text PRIMARY KEY, proje text, onay date)" -c "INSERT INTO paftalar VALUES ('A-101', 'Kule', '2026-11-02'), ('A-102', 'Kule', NULL)"

# @example psqlrc
#? Bir başlangıç dosyası yazar: QUIET açılışta bilgi mesajlarını susturur, sonra kapatılır.
cat > /srv/mimar/psqlrc <<'RC'
\set QUIET on
\pset null '(yok)'
\set ON_ERROR_ROLLBACK interactive
\set HISTCONTROL ignoreboth
\set onaysizlar 'SELECT no, proje FROM paftalar WHERE onay IS NULL ORDER BY no;'
\set QUIET off
RC
#? psql'e bu dosyayı PSQLRC ile gösterir ve bir sorgu çalıştırır.
PSQLRC=/srv/mimar/psqlrc psql -d proje -c "SELECT no, onay FROM paftalar ORDER BY no"
#? Aynı komut -X ile: başlangıç dosyası okunmaz.
PSQLRC=/srv/mimar/psqlrc psql -X -d proje -c "SELECT no, onay FROM paftalar ORDER BY no"

# @example makro
#? Başlangıç dosyasındaki :onaysizlar değişkenini bir kısayol gibi kullanır.
PSQLRC=/srv/mimar/psqlrc psql -d proje <<'P'
:onaysizlar
P

# @example surume-ozel
#? Aynı adın sonuna -19 eklenmiş, sürüme özel bir başlangıç dosyası yazar.
cat > /srv/mimar/psqlrc-19 <<'RC'
\echo sürüme özel dosya okundu
RC
#? psql hangi dosyayı okuyor?
PSQLRC=/srv/mimar/psqlrc psql -d proje -c "SELECT 1 AS bir"

# @example sysconf
#? Sistem geneli psqlrc dosyasının arandığı dizini gösterir.
pg_config --sysconfdir

# @example prompt
#? psql'i script ile gerçek bir terminalde açar, böylece prompt görünür; PAGER boş olduğu için sayfalayıcı kullanılmaz. sed, terminalin geri yansıttığı girdiyi ve kontrol karakterlerini siler.
PAGER= script -qec "psql -X -d proje" /dev/null <<'P' | sed -e 's/\r//g' -e 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | sed -n '/^psql (/,$p'
BEGIN;
SELECT 1/0;
ROLLBACK;
\set PROMPT1 '%n@%/%R%x%# '
BEGIN;
SELECT
count(*) FROM paftalar;
COMMIT;
\q
P
