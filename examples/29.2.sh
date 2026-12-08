# 29.2 Subscription: a replication role with SELECT and a scram pg_hba line,
# schema copied with pg_dump --schema-only, CREATE SUBSCRIPTION and the initial
# sync (pg_subscription_rel), the logical slot and walsender on the publisher,
# the password visible in subconninfo, a column added only on the publisher
# stopping replication, REFRESH PUBLICATION for a new table, a disabled
# subscription holding WAL, and DROP SUBSCRIPTION removing the slot.

# @example kur
#? Yayıncı sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kargo/merkez > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kargo/merkez/postgresql.conf
#? sed ile pg_hba.conf'taki host satırlarının trust yöntemini scram-sha-256 yapar; TCP bağlantıları parola ister.
sed -i 's/^host\(.*\)trust$/host\1scram-sha-256/' /srv/kargo/merkez/pg_hba.conf
#? Yayıncı sunucuyu 5432 portunda başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/merkez -l /srv/kargo/merkez.log start > /dev/null
#? kargo veritabanını oluşturur.
psql -q -c "CREATE DATABASE kargo"
#? gonderiler tablosunu oluşturup 1.000 satır ekler; replikasyon yapabilen, parolalı aktarim rolünü oluşturur, ona tabloyu okuma hakkı verir ve rapor_yayini yayınını oluşturur.
psql -d kargo -q <<'SQL'
CREATE TABLE gonderiler (id int PRIMARY KEY, il text, durum text);
INSERT INTO gonderiler SELECT g, (ARRAY['İzmir','Ankara','Bursa'])[g % 3 + 1], 'yolda' FROM generate_series(1, 1000) g;
CREATE ROLE aktarim LOGIN REPLICATION PASSWORD 'deneme-aktarim';
GRANT SELECT ON gonderiler TO aktarim;
CREATE PUBLICATION rapor_yayini FOR TABLE gonderiler;
SQL
#? pg_hba.conf'taki kural satırlarını gösterir.
grep -E '^(local|host)' /srv/kargo/merkez/pg_hba.conf

# @example abone
#? Abone sunucu için ikinci bir küme oluşturur.
initdb -D /srv/kargo/rapor > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kargo/rapor/postgresql.conf
#? Abone sunucuyu 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/kargo/rapor -o "-p 5433" -l /srv/kargo/rapor.log start -w > /dev/null
#? Abonede rapor veritabanını oluşturur.
psql -p 5433 -q -c "CREATE DATABASE rapor"
#? pg_dump ile yayıncıdaki gonderiler tablosunun yalnızca yapısını alır ve abonede oluşturur; mantıksal replikasyon tablo yapısını kopyalamaz. --no-privileges yetki komutlarını dışarıda bırakır.
pg_dump -d kargo --schema-only --no-privileges -t gonderiler | psql -p 5433 -d rapor -q > /dev/null
#? rapor_abone aboneliğini oluşturur: yayıncıya bağlanır, rapor_yayini yayınına abone olur, yayıncıda bir replikasyon slotu açar ve tabloların mevcut verisini kopyalar. Bağlantı TCP üzerinden, aktarim rolü ve parolasıyla yapılır.
psql -p 5433 -d rapor -c "CREATE SUBSCRIPTION rapor_abone CONNECTION 'host=127.0.0.1 port=5432 dbname=kargo user=aktarim password=deneme-aktarim' PUBLICATION rapor_yayini"
#? Abonedeki her tablonun ilk kopyası bitip durumu r (ready) olana kadar bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
#? Abonelikteki tabloları ve durumlarını gösterir.
psql -p 5433 -d rapor -c "SELECT srrelid::regclass AS tablo, srsubstate FROM pg_subscription_rel"
#? Abonedeki satır sayısını gösterir.
psql -p 5433 -d rapor -c "SELECT count(*) FROM gonderiler"

# @example durum
#? Yayıncıda replikasyon slotunu gösterir: adı, eklentisi (pgoutput), türü (logical), veritabanı ve kullanımda olup olmadığı.
psql -c "SELECT slot_name, plugin, slot_type, database, active FROM pg_replication_slots"
#? Yayıncıda aboneliğin bağlantısını pg_stat_replication'da gösterir.
psql -c "SELECT usename, application_name, state FROM pg_stat_replication"
#? Abonede aboneliğin adını, açık olup olmadığını ve bağlantı bilgisini gösterir.
psql -p 5433 -d rapor -c "SELECT subname, subenabled, subconninfo FROM pg_subscription"

# @example ddl error
# Yayıncıda tablo yapısı değişir; mantıksal replikasyon DDL'i taşımaz.
#? Yayıncıda tabloya yeni bir kolon ekler.
psql -d kargo -c "ALTER TABLE gonderiler ADD COLUMN teslim_alan text"
#? Yeni kolonu da kullanan bir güncelleme yapar.
psql -d kargo -c "UPDATE gonderiler SET durum = 'teslim', teslim_alan = 'Ayşe' WHERE id = 1"
#? Abone logunda eksik kolon hatası görünene kadar saniyenin beşte biri aralıklarla bekler.
until grep -q 'missing replicated column' /srv/kargo/rapor.log; do sleep 0.2; done
#? Abone logundaki ilk eksik kolon hatasını gösterir.
grep -m 1 'missing replicated column' /srv/kargo/rapor.log
#? Abonede 1 numaralı gönderinin durumunu gösterir; güncelleme uygulanamamıştır.
psql -p 5433 -d rapor -Atc "SELECT 'abonede 1 numara: ' || durum FROM gonderiler WHERE id = 1"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example ddl-duzelt
#? Abonede de aynı kolonu ekler.
psql -p 5433 -d rapor -c "ALTER TABLE gonderiler ADD COLUMN teslim_alan text"
#? Bekleyen güncelleme abonede uygulanana kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT durum FROM gonderiler WHERE id = 1")" = "teslim" ]; do sleep 0.2; done
#? Abonedeki 1 numaralı gönderiyi gösterir.
psql -p 5433 -d rapor -c "SELECT id, durum, teslim_alan FROM gonderiler WHERE id = 1"

# @example yeni-tablo
#? Yayıncıda subeler tablosunu oluşturur, iki şube ekler ve aktarim'e okuma hakkı verir.
psql -d kargo -q -c "CREATE TABLE subeler (id int PRIMARY KEY, ad text)" -c "INSERT INTO subeler VALUES (1, 'Alsancak'), (2, 'Kızılay')" -c "GRANT SELECT ON subeler TO aktarim"
#? subeler'i yayına ekler.
psql -d kargo -c "ALTER PUBLICATION rapor_yayini ADD TABLE subeler"
#? pg_dump ile yayıncıdaki subeler tablosunun yalnızca yapısını alır ve abonede oluşturur; mantıksal replikasyon tablo yapısını kopyalamaz.
pg_dump -d kargo --schema-only --no-privileges -t subeler | psql -p 5433 -d rapor -q > /dev/null
#? Kabuğu 2 saniye bekletir.
sleep 2
#? Abonedeki şube sayısını gösterir; abonelik yeni tabloyu henüz bilmez.
psql -p 5433 -d rapor -Atc "SELECT 'REFRESH öncesi: ' || count(*) FROM subeler"
#? REFRESH PUBLICATION ile abonelik yayındaki tablo listesini yeniden okur ve yeni tabloları kopyalamaya başlar.
psql -p 5433 -d rapor -c "ALTER SUBSCRIPTION rapor_abone REFRESH PUBLICATION"
#? Abonedeki her tablonun ilk kopyası bitip durumu r (ready) olana kadar bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
#? Abonedeki şube sayısını yeniden gösterir.
psql -p 5433 -d rapor -Atc "SELECT 'REFRESH sonrası: ' || count(*) FROM subeler"

# @example kapali
#? Aboneliği kapatır.
psql -p 5433 -d rapor -c "ALTER SUBSCRIPTION rapor_abone DISABLE"
#? Yayıncıdaki slot boşa çıkana (active = f) kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -Atc "SELECT active FROM pg_replication_slots")" = "f" ]; do sleep 0.2; done
#? Üç kez tüm gönderileri güncelleyip yeni WAL dosyasına geçer; WAL birikir.
for i in $(seq 1 3); do
  psql -d kargo -q -c "UPDATE gonderiler SET durum = 'dağıtımda'"
  psql -q -c "SELECT pg_switch_wal()" > /dev/null
done
#? CHECKPOINT çalıştırır.
psql -q -c "CHECKPOINT"
#? Slotun durumunu ve abone için 32 MB'tan fazla WAL tutulup tutulmadığını gösterir; kapalı abonelik WAL'ı yayıncıda biriktirir.
psql -c "SELECT slot_name, active, wal_status, pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) > 32 * 1024 * 1024 AS otuz_iki_mb_ustu FROM pg_replication_slots"
#? Aboneliği yeniden açar.
psql -p 5433 -d rapor -c "ALTER SUBSCRIPTION rapor_abone ENABLE"
#? Abonede tüm gönderiler güncellenene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM gonderiler WHERE durum = 'dağıtımda'")" = "1000" ]; do sleep 0.2; done
#? Abonedeki durumları sayar.
psql -p 5433 -d rapor -c "SELECT durum, count(*) FROM gonderiler GROUP BY durum"

# @example sil
#? Aboneliği siler; yayıncıdaki replikasyon slotu da silinir.
psql -p 5433 -d rapor -c "DROP SUBSCRIPTION rapor_abone"
#? Yayıncıdaki slot sayısını gösterir.
psql -Atc "SELECT 'yayıncıdaki slot sayısı: ' || count(*) FROM pg_replication_slots"
#? Abonedeki satır sayısını gösterir; veri yerinde kalır.
psql -p 5433 -d rapor -Atc "SELECT 'abonedeki satır: ' || count(*) FROM gonderiler"
