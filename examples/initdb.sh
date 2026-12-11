# initdb: what 18.2 did not cover. WAL directory, WAL segment size, settings
# and time zone written at creation, group access, failed runs.
# Fırın: a bakery chain sets up a new cluster for its orders.

# @example waldir
#? WAL'ı ayrı bir diske koyar: -X ile verilen dizin.
initdb -D /srv/firin/data -X /srv/firin/wal > /dev/null 2>&1
#? Veri dizinindeki pg_wal artık o dizine bir sembolik bağ.
ls -l /srv/firin/data | grep pg_wal | awk '{print $1, $9, $10, $11}'

# @example segsize
#? WAL segmentini 64 MB yapar; bu değer sonradan değiştirilemez.
initdb -D /srv/firin/buyuk --wal-segsize=64 > /dev/null 2>&1
pg_controldata /srv/firin/buyuk | grep "Bytes per WAL segment"
pg_controldata /srv/firin/data | grep "Bytes per WAL segment"

# @example segsize-hata error
#? Değer 1 ile 1024 arasında 2'nin bir kuvveti olmalı.
initdb -D /srv/firin/hatali --wal-segsize=48

# @example set
#? -c ile verilen ayarlar postgresql.conf'a yazılır; TZ küme saat dilimini belirler.
TZ=Europe/Istanbul initdb -D /srv/firin/ayarli -c max_connections=50 -c shared_buffers=256MB > /dev/null 2>&1
grep -E "^(max_connections|shared_buffers|timezone|log_timezone) " /srv/firin/ayarli/postgresql.conf

# @example kullanici
#? Kurucu süper kullanıcıya postgres dışında bir ad verir; parola dosyadan okunur.
echo 'firin-test-parola' > /srv/firin/parola.txt
initdb -D /srv/firin/kurucu -U firin_admin --pwfile=/srv/firin/parola.txt -A scram-sha-256 > /dev/null
rm /srv/firin/parola.txt
pg_ctl -D /srv/firin/kurucu -l /srv/firin/kurucu.log -w start > /dev/null
#? Parola sorulmadan bağlanmaya çalışır (-w: asla parola sorma).
psql -w -U firin_admin -d postgres -c 'SELECT current_user' 2>&1
#? postgres adlı bir rol hiç oluşturulmadı.
PGPASSWORD=firin-test-parola psql -U firin_admin -d postgres -Atc "SELECT rolname FROM pg_roles WHERE rolsuper"
pg_ctl -D /srv/firin/kurucu -w stop > /dev/null

# @example grup
#? Varsayılan: yalnızca küme sahibi okuyabilir. -g: aynı gruptakiler de okuyabilir.
initdb -D /srv/firin/grup -g > /dev/null 2>&1
stat -c '%A %n' /srv/firin/data /srv/firin/grup

# @example no-clean
#? Geçersiz bir ayar: initdb yarıda kalır ve oluşturduklarını siler.
initdb -D /srv/firin/yarim -c shared_buffers=cok > /dev/null 2> /srv/firin/hata.txt
echo "çıkış kodu: $?"
grep -oE 'invalid value for parameter.*|initdb: (removing|data directory).*' /srv/firin/hata.txt
ls /srv/firin/yarim 2>&1
#? -n ile aynı hata: dosyalar inceleme için yerinde kalır.
initdb -D /srv/firin/yarim -n -c shared_buffers=cok > /dev/null 2> /srv/firin/hata.txt
echo "çıkış kodu: $?"
grep -oE 'initdb: (removing|data directory).*' /srv/firin/hata.txt
ls /srv/firin/yarim | wc -l
