# vacuumdb and reindexdb: VACUUM, ANALYZE and REINDEX from the shell.
# Otel: two databases. -e shows the SQL each tool sends.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/otel/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/otel/data -l /srv/otel/sunucu.log -w start > /dev/null
#? İki veritabanı oluşturur ve içlerine tablo koyar; örnekler değişmesin diye bu tablolarda autovacuum kapalı.
createdb rezervasyon
createdb muhasebe
psql -q -d rezervasyon -c "CREATE SCHEMA arsiv" -c "CREATE TABLE odalar (no int PRIMARY KEY, tip text) WITH (autovacuum_enabled = false)" -c "CREATE TABLE konuklar (id int PRIMARY KEY, ad text, oda int) WITH (autovacuum_enabled = false)" -c "CREATE TABLE arsiv.eski_konuklar (id int, ad text)" -c "INSERT INTO odalar SELECT i, 'standart' FROM generate_series(1,100) i" -c "INSERT INTO konuklar SELECT i, 'konuk '||i, i % 100 + 1 FROM generate_series(1,5000) i"
psql -q -d muhasebe -c "CREATE TABLE faturalar (id int PRIMARY KEY, tutar numeric)"

# @example echo
#? Bir tabloyu vacuum ve analyze eder, sonra yalnızca iki sütununu analyze eder; -e gönderilen SQL'i gösterir. vacuumdb önce katalog sorguları da gönderir; grep yalnızca asıl komutları bırakır.
vacuumdb -e -z -d rezervasyon -t konuklar | grep -E '^(VACUUM|ANALYZE)'
vacuumdb -e -Z -d rezervasyon -t 'konuklar(ad, oda)' | grep -E '^(VACUUM|ANALYZE)'

# @example sema
#? Yalnızca public şeması; --dry-run komutları çalıştırmadan yazdırır.
vacuumdb --dry-run -d rezervasyon -n public
#? Şema verilmezse sistem katalogları da işlenir: kaç komut gönderilecekti?
vacuumdb --dry-run -d rezervasyon | grep -c '^VACUUM'

# @example eksik
#? public ve arsiv şemalarında istatistiği eksik olan tabloları analyze eder.
vacuumdb -e -d rezervasyon -n public -n arsiv --analyze-only --missing-stats-only | grep '^ANALYZE'

# @example asamali
#? Bütün veritabanlarını üç aşamada analyze eder.
vacuumdb -a --analyze-in-stages

# @example yas
#? Yalnızca işlem ID yaşı en az 1 milyon olan tablolar: hiçbiri o kadar yaşlı değil, komut yok.
vacuumdb --dry-run -d rezervasyon -n public --min-xid-age 1000000
#? Tabloların yaşı 1 milyonun altında mı?
psql -d rezervasyon -c "SELECT relname, age(relfrozenxid) < 1000000 AS genc FROM pg_class WHERE relname IN ('odalar','konuklar') ORDER BY 1"

# @example kilitli
#? Bir oturum odalar tablosunu 3 saniye kilitler; vacuumdb --skip-locked onu atlayıp diğerlerine geçer.
psql -q -d rezervasyon -c "BEGIN; LOCK odalar IN ACCESS EXCLUSIVE MODE; SELECT pg_sleep(3); COMMIT;" > /dev/null &
sleep 1
vacuumdb -d rezervasyon --skip-locked -t odalar -t konuklar
echo "çıkış kodu: $?"
wait

# @example reindex
#? Bir tablonun indekslerini, okuma ve yazmayı engellemeden yeniden oluşturur.
reindexdb -e --concurrently -d rezervasyon -t konuklar | grep '^REINDEX'
#? İki işle bütün şemayı yeniden indeksler.
reindexdb -j 2 -d rezervasyon -S public

# @example reindex-sistem error
#? -j ile sistem katalogları birlikte kullanılamaz.
reindexdb -j 2 -s -d rezervasyon
