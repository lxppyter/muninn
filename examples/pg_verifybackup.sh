# pg_verifybackup and pg_combinebackup: options beyond 25.3.2 and 25.3.3.
# Okul: a school records cluster. Compressed tar verification, which files are
# ignored, -i, -s missing same-size damage, missing WAL and -n, -e; combining
# with the wrong order, --dry-run and --link.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; artımlı yedek için WAL özetlemesi açılır.
initdb -D /srv/okul/data > /dev/null
echo "summarize_wal = on" >> /srv/okul/data/postgresql.conf
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/okul/data -l /srv/okul/sunucu.log -w start > /dev/null
#? notlar veritabanını oluşturur ve tam bir yedek alır.
createdb notlar
psql -q -d notlar -c "CREATE TABLE karne AS SELECT i AS ogrenci, i % 100 AS puan FROM generate_series(1, 20000) i"
pg_basebackup -D /srv/okul/tam -c fast

# @example tar
#? Sunucu tarafında zstd ile sıkıştırılmış tar biçiminde bir yedek alır ve doğrular.
pg_basebackup -D /srv/okul/tar -Ft --compress=server-zstd -c fast
ls /srv/okul/tar
pg_verifybackup /srv/okul/tar

# @example yok-sayilan
#? Yedeğin bir kopyasında postgresql.auto.conf'u değiştirir, standby.signal ekler ve fazladan bir not dosyası bırakır.
cp -a /srv/okul/tam /srv/okul/kopya
echo "work_mem = '64MB'" >> /srv/okul/kopya/postgresql.auto.conf
touch /srv/okul/kopya/standby.signal
echo "bu yedek salı alındı" > /srv/okul/kopya/NOT.txt
pg_verifybackup /srv/okul/kopya
#? -i ile not dosyası yok sayılır.
pg_verifybackup -i NOT.txt /srv/okul/kopya

# @example ayni-boyut error
#? Bir veri dosyasının içinde 8 baytı değiştirir; dosyanın boyutu aynı kalır.
DOSYA=$(psql -At -d notlar -c "SELECT pg_relation_filepath('karne')")
printf 'BOZUKKKK' | dd of=/srv/okul/kopya/$DOSYA bs=1 seek=100000 conv=notrunc 2> /dev/null
#? -s checksum'ları atlar: yalnızca dosyaların varlığına ve boyutuna bakar.
pg_verifybackup -s -i NOT.txt /srv/okul/kopya
echo "çıkış kodu: $?"
#? Checksum'larla.
pg_verifybackup -i NOT.txt /srv/okul/kopya

# @example wal-yok
#? Yedeğin başka bir kopyasından gerekli WAL dosyasını siler.
cp -a /srv/okul/tam /srv/okul/walsiz
rm /srv/okul/walsiz/pg_wal/0000*
#? -n WAL kontrolünü atlar.
pg_verifybackup -n /srv/okul/walsiz
echo "çıkış kodu: $?"
pg_verifybackup /srv/okul/walsiz
echo "çıkış kodu: $?"

# @example sira
#? Değişiklik yapar ve iki artımlı yedek alır.
psql -q -d notlar -c "UPDATE karne SET puan = puan + 1 WHERE ogrenci <= 100"
pg_basebackup -D /srv/okul/art1 -c fast --incremental=/srv/okul/tam/backup_manifest
psql -q -d notlar -c "UPDATE karne SET puan = puan + 1 WHERE ogrenci <= 200"
pg_basebackup -D /srv/okul/art2 -c fast --incremental=/srv/okul/art1/backup_manifest
#? Yedekleri yanlış sırayla verir.
pg_combinebackup /srv/okul/tam /srv/okul/art2 /srv/okul/art1 -o /srv/okul/birlesik
echo "çıkış kodu: $?"

# @example kuru
#? --dry-run hiçbir şey yazmadan zinciri kontrol eder.
pg_combinebackup --dry-run /srv/okul/tam /srv/okul/art1 /srv/okul/art2 -o /srv/okul/birlesik
echo "çıkış kodu: $?"
test -d /srv/okul/birlesik || echo "birlesik dizini oluşturulmadı"

# @example link
#? --link kopyalamak yerine sabit bağlantı (hard link) oluşturur.
pg_combinebackup --link /srv/okul/tam /srv/okul/art1 /srv/okul/art2 -o /srv/okul/birlesik
pg_verifybackup -q /srv/okul/birlesik && echo "birleşik yedek doğrulandı"
#? PG_VERSION dosyasının bağlantı sayısı: birleşik yedekteki dosya, zincirdeki bir yedeğin dosyasıyla aynı.
stat -c '%h %n' /srv/okul/tam/PG_VERSION /srv/okul/art2/PG_VERSION /srv/okul/birlesik/PG_VERSION
