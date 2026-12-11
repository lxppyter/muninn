# pg_checksums: what 28.2 did not cover. Disabling, checking one relation,
# the clean-shutdown and same-version rules, and a primary and standby
# that no longer agree.
# Kırtasiye: a stationery chain's DBA turns checksums on and off on a test server.

# @example kur
#? Checksum'lı bir birincil ve ondan kurulan bekleme sunucusu.
initdb -D /srv/kirtasiye/birincil > /dev/null 2>&1
sed -i "1i host replication all 127.0.0.1/32 trust" /srv/kirtasiye/birincil/pg_hba.conf
pg_ctl -D /srv/kirtasiye/birincil -l /srv/kirtasiye/birincil.log -o "-p 5433" -w start > /dev/null
psql -p 5433 -qc "CREATE TABLE urun (id int PRIMARY KEY, ad text)" -c "INSERT INTO urun SELECT g, 'kalem ' || g FROM generate_series(1, 20000) g"
psql -p 5433 -Atc "SELECT 'urun: ' || pg_relation_filenode('urun')"
pg_basebackup -h 127.0.0.1 -p 5433 -D /srv/kirtasiye/yedek -R
pg_ctl -D /srv/kirtasiye/birincil -w stop > /dev/null

# @example tek-iliski
#? -f: yalnızca bir ilişkinin dosyalarını kontrol eder.
pg_checksums -c -f 16384 -D /srv/kirtasiye/birincil

# @example kapat
#? Kapatmak yalnızca pg_control'ü günceller: hiçbir dosya yeniden yazılmaz.
pg_checksums -d -D /srv/kirtasiye/birincil
pg_controldata /srv/kirtasiye/birincil | grep "Data page checksum version"

# @example replika
#? Bekleme sunucusu hâlâ checksum'lı: iki düğüm artık aynı değil.
pg_controldata /srv/kirtasiye/yedek | grep "Data page checksum version"

# @example kirli error
#? Temiz kapanmamış bir kümede çalışmaz.
pg_ctl -D /srv/kirtasiye/birincil -l /srv/kirtasiye/birincil.log -o "-p 5433" -w start > /dev/null
pg_ctl -D /srv/kirtasiye/birincil -m immediate -w stop > /dev/null
pg_checksums -e -D /srv/kirtasiye/birincil

# @example surum error
#? Farklı ana sürümün kümesinde çalışmaz.
/usr/lib/postgresql/18/bin/initdb -D /srv/kirtasiye/eski > /dev/null 2>&1
pg_checksums -c -D /srv/kirtasiye/eski
