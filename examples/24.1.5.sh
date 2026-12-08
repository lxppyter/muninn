# 24.1.5 Preventing Transaction ID Wraparound Failures: datfrozenxid ages and
# the freeze settings, a forgotten prepared transaction holding the oldest
# xmin, pg_resetwal -x fast-forwarding the XID counter in a lab (with a zeroed
# pg_xact segment), the "must be vacuumed within" warning, VACUUM unable to
# freeze (cutoff far in the past) and entering failsafe, the stop limit error,
# and recovery with ROLLBACK PREPARED + VACUUM while autovacuum (even off)
# runs anti-wraparound vacuums. Database names and remaining counts in the
# warnings depend on autovacuum timing, so they are masked.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/defter/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/defter/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz, her adımı elle yaparız.
echo "autovacuum = off" >> /srv/defter/veri/postgresql.conf
#? postgresql.conf'un sonuna max_prepared_transactions = 5 ekler; hazırlanmış işlemler (PREPARE TRANSACTION) bu ayar olmadan kullanılamaz.
echo "max_prepared_transactions = 5" >> /srv/defter/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
#? defter veritabanını oluşturur.
psql -q -c "CREATE DATABASE defter"
#? fisler tablosunu oluşturur ve bir satır ekler.
psql -d defter -q -c "CREATE TABLE fisler (id int, tutar numeric)" -c "INSERT INTO fisler VALUES (1, 100)"
#? Dondurma ve wraparound ile ilgili dört yaş ayarını gösterir.
psql -c "SELECT name, setting FROM pg_settings WHERE name IN ('vacuum_freeze_min_age', 'vacuum_freeze_table_age', 'autovacuum_freeze_max_age', 'vacuum_failsafe_age') ORDER BY setting::bigint"
#? Her veritabanının yaşının (age(datfrozenxid)) 1.000'den küçük olup olmadığını gösterir.
psql -c "SELECT datname, age(datfrozenxid) < 1000 AS genc FROM pg_database ORDER BY datname"

# @example yetim
#? Bir işlem açar, satır ekler ve PREPARE TRANSACTION ile işlemi hazırlanmış olarak bırakır; işlem ne commit ne rollback edilmiştir.
psql -d defter -c "BEGIN" -c "INSERT INTO fisler VALUES (2, 250)" -c "PREPARE TRANSACTION 'ay_sonu'"
#? pg_prepared_xacts'tan bekleyen hazırlanmış işlemleri gösterir.
psql -c "SELECT gid, database FROM pg_prepared_xacts"

# @example ileri
#? Sunucuyu durdurur.
pg_ctl -D /srv/defter/veri stop > /dev/null
#? Sunucu kapalıyken sıradaki işlem numarasını (XID) pg_resetwal -x ile ileri sarar. Yalnızca deneme kümesinde yapılacak bir hiledir; gerçek sunucuda veri kaybettirebilir.
pg_resetwal -x 2137000000 /srv/defter/veri
#? Yeni XID aralığının commit durumlarının yazılacağı pg_xact dosyasını sıfırlarla oluşturur.
dd if=/dev/zero of=/srv/defter/veri/pg_xact/07F6 bs=8192 count=32 status=none
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
#? defter veritabanının yaşının 2 milyarı geçip geçmediğini gösterir.
psql -d defter -c "SELECT datname, age(datfrozenxid) > 2000000000 AS cok_yasli FROM pg_database WHERE datname = 'defter'"

# @example uyari
#? Bir satır eklemeyi dener; işlem numarası verilir ama sunucu başa dönmeye az kaldığı için uyarı yazar. sed, her çalıştırmada değişen veritabanı adını ve sayıyı … ile değiştirir.
psql -d defter -c "INSERT INTO fisler VALUES (3, 75)" 2>&1 | sed -E 's/database "[a-z0-9]+"/database "…"/; s/within [0-9]+/within …/'

# @example vacuum
#? fisler'e VACUUM çalıştırır; unutulan hazırlanmış işlem eski satırları tuttuğu için veritabanının yaşı düşmez ve uyarı sürer. sed, her çalıştırmada değişen veritabanı adını ve sayıyı … ile değiştirir.
psql -d defter -c "VACUUM fisler" 2>&1 | grep -v 'You might' | sed -E 's/database "[a-z0-9]+"/database "…"/; s/within [0-9]+/within …/'
#? Hazırlanmış işlemin yaşının 2 milyarı geçip geçmediğini gösterir.
psql -c "SELECT gid, age(transaction) > 2000000000 AS cok_yasli FROM pg_prepared_xacts"

# @example dur error
#? Sunucuyu durdurur.
pg_ctl -D /srv/defter/veri stop > /dev/null
#? Sunucu kapalıyken sıradaki işlem numarasını (XID) pg_resetwal -x ile ileri sarar. Yalnızca deneme kümesinde yapılacak bir hiledir; gerçek sunucuda veri kaybettirebilir. Bu kez başa dönmeye 3 milyondan az işlem kalır.
pg_resetwal -x 2145000000 /srv/defter/veri > /dev/null
#? Yeni XID aralığının commit durumlarının yazılacağı pg_xact dosyasını sıfırlarla oluşturur.
dd if=/dev/zero of=/srv/defter/veri/pg_xact/07FD bs=8192 count=32 status=none
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/defter/veri -l /srv/defter/veri.log start > /dev/null
#? Satırları sayar; okuma sorguları yeni işlem numarası istemediği için çalışır.
psql -d defter -c "SELECT count(*) FROM fisler"
#? Bir satır eklemeyi dener; sunucu yeni işlem numarası vermeyi reddeder. sed, her çalıştırmada değişen veritabanı adını ve sayıyı … ile değiştirir.
psql -d defter -c "INSERT INTO fisler VALUES (3, 75)" 2>&1 | sed -E 's/database "[a-z0-9]+"/database "…"/'
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example kurtar
#? Unutulan hazırlanmış işlemi geri alır.
psql -d defter -c "ROLLBACK PREPARED 'ay_sonu'"
#? defter veritabanının tamamına VACUUM çalıştırır; uyarılar gizlenir.
psql -d defter -q -c "VACUUM" 2> /dev/null
#? Tüm veritabanlarının yaşı 200 milyonun altına inene kadar saniyede bir kontrol ederek bekler; diğer veritabanları için autovacuum çalışır.
until [ "$(psql -Atc "SELECT bool_and(age(datfrozenxid) < 200000000) FROM pg_database")" = t ]; do sleep 1; done
#? Her veritabanının yaşının güvenli olup olmadığını gösterir.
psql -c "SELECT datname, age(datfrozenxid) < 200000000 AS guvenli FROM pg_database ORDER BY datname"
#? Satır eklemeyi yeniden dener; artık yeni işlem numarası verilir.
psql -d defter -c "INSERT INTO fisler VALUES (3, 75)"
