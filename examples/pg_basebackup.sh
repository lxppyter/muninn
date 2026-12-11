# pg_basebackup: options beyond chapters 25.3 and 26.2. Hastane: a cluster with
# a tablespace. Tar to stdout and its limit, server-side compression,
# --target=server and its -X rule, tablespace mapping, label and manifest
# checksums, and a -X none backup that cannot start without a WAL archive.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/sifa/data > /dev/null
echo "log_line_prefix = ''" >> /srv/sifa/data/postgresql.conf
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/sifa/data -l /srv/sifa/sunucu.log -w start > /dev/null
#? hasta veritabanını ve bir tablo oluşturur.
createdb hasta
psql -q -d hasta -c "CREATE TABLE kayitlar AS SELECT i AS id, 'hasta ' || i AS ad FROM generate_series(1, 10000) i"

# @example stdout
#? Tar biçimindeki yedeği dosyaya değil standart çıktıya yazar ve içindeki birkaç dosyayı listeler.
pg_basebackup -D - -Ft -X fetch -c fast | tar -t | grep -E '^(backup_label|backup_manifest|PG_VERSION|postgresql.conf)$'

# @example tablespace-stdout error
#? Bir tablespace ekler.
mkdir /srv/sifa/ts
psql -q -d hasta -c "CREATE TABLESPACE arsiv LOCATION '/srv/sifa/ts'" -c "CREATE TABLE eski_kayitlar (id int) TABLESPACE arsiv"
#? Aynı komut artık çalışmaz.
pg_basebackup -D - -Ft -X fetch -c fast > /dev/null

# @example sunucu-sikistirma
#? Tar biçimi, sıkıştırma sunucuda zstd ile.
pg_basebackup -D /srv/sifa/zstd -Ft --compress=server-zstd -c fast
ls /srv/sifa/zstd

# @example hedef-sunucu error
#? Yedeği istemciye değil sunucunun kendi diskine yazmak; varsayılan -X stream ile birlikte olmaz.
pg_basebackup --target=server:/srv/sifa/sunucuda -c fast

# @example hedef-sunucu-fetch
#? -X fetch ile aynı komut.
pg_basebackup --target=server:/srv/sifa/sunucuda -X fetch -c fast
ls /srv/sifa/sunucuda

# @example ayni-makine error
#? Aynı makinede düz biçimde, tablespace eşlemesi olmadan.
pg_basebackup -D /srv/sifa/kopya -c fast

# @example esleme
#? Düz biçimde yedek alırken tablespace'i başka bir dizine taşır.
pg_basebackup -D /srv/sifa/kopya -T /srv/sifa/ts=/srv/sifa/ts-kopya -c fast
#? Yedekteki tablespace bağlantısı nereyi gösteriyor?
readlink /srv/sifa/kopya/pg_tblspc/*

# @example etiket
#? Etiket ve manifest checksum algoritması verir; tablespace yine başka bir dizine eşlenir.
pg_basebackup -D /srv/sifa/etiketli -T /srv/sifa/ts=/srv/sifa/ts-etiketli -l "salı gecesi" --manifest-checksums=SHA256 -c fast
grep '^LABEL' /srv/sifa/etiketli/backup_label
grep -o '"Checksum-Algorithm": "[A-Z0-9]*"' /srv/sifa/etiketli/backup_manifest | sort -u

# @example walsiz
#? WAL'sız yedek: -X none.
pg_basebackup -D /srv/sifa/walsiz -T /srv/sifa/ts=/srv/sifa/ts-walsiz -X none -c fast
ls /srv/sifa/walsiz/pg_wal
#? Bu yedeği başka bir portta açmayı dener; WAL arşivi yok.
pg_ctl -D /srv/sifa/walsiz -o "-p 5499" -l /srv/sifa/walsiz.log -w start > /dev/null
grep -E 'FATAL|PANIC|LOG:  (could not|invalid)' /srv/sifa/walsiz.log
