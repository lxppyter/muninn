# 29.11 Monitoring: pg_stat_subscription on the subscriber, the walsender and
# the logical slot on the publisher, lag in bytes while the subscription is
# disabled, a large transaction spilled to disk (streaming = off) and then
# streamed (streaming = parallel) seen in pg_stat_replication_slots.

# @example kur
#? Yayıncı sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/lokanta/merkez > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/lokanta/merkez/postgresql.conf
#? postgresql.conf'un sonuna logical_decoding_work_mem = '64kB' ekler; büyük işlemler çabuk diske taşar.
echo "logical_decoding_work_mem = '64kB'" >> /srv/lokanta/merkez/postgresql.conf
#? Yayıncı sunucuyu 5432 portunda başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/lokanta/merkez -l /srv/lokanta/merkez.log start > /dev/null
#? lokanta veritabanını oluşturur.
psql -q -c "CREATE DATABASE lokanta"
#? siparisler tablosunu ve siparis_yayini yayınını oluşturur.
psql -d lokanta -q -c "CREATE TABLE siparisler (id int PRIMARY KEY, masa int, tutar numeric)" -c "CREATE PUBLICATION siparis_yayini FOR TABLE siparisler"
#? Abone sunucu için ikinci bir küme oluşturur.
initdb -D /srv/lokanta/rapor > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/lokanta/rapor/postgresql.conf
#? Abone sunucuyu 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/lokanta/rapor -o "-p 5433" -l /srv/lokanta/rapor.log start -w > /dev/null
#? Abonede rapor veritabanını oluşturur.
psql -p 5433 -q -c "CREATE DATABASE rapor"
#? Abonede siparisler tablosunu oluşturur.
psql -p 5433 -d rapor -q -c "CREATE TABLE siparisler (id int PRIMARY KEY, masa int, tutar numeric)"
#? siparis_abone aboneliğini oluşturur: yayıncıya bağlanır, siparis_yayini yayınına abone olur, yayıncıda bir replikasyon slotu açar ve tabloların mevcut verisini kopyalar. Bilgi mesajları gizlenir. streaming = off ile büyük işlemler bitmeden gönderilmez.
psql -p 5433 -d rapor -q -c "CREATE SUBSCRIPTION siparis_abone CONNECTION 'port=5432 dbname=lokanta' PUBLICATION siparis_yayini WITH (streaming = off)" 2> /dev/null
#? Abonedeki her tablonun ilk kopyası bitip durumu r (ready) olana kadar bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
#? pg_stat_subscription'dan abonelik işçisinin türünü ve çalışıp çalışmadığını gösterir.
psql -p 5433 -d rapor -c "SELECT subname, worker_type, pid IS NOT NULL AS calisiyor FROM pg_stat_subscription"
#? Yayıncıda aboneliğin bağlantısını gösterir.
psql -c "SELECT application_name, state FROM pg_stat_replication"

# @example gecikme
#? Aboneliği kapatır.
psql -p 5433 -d rapor -q -c "ALTER SUBSCRIPTION siparis_abone DISABLE"
#? Yayıncıdaki slot boşa çıkana (active = f) kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -Atc "SELECT active FROM pg_replication_slots")" = "f" ]; do sleep 0.2; done
#? Yayıncıya 2.000 sipariş ekler.
psql -d lokanta -q -c "INSERT INTO siparisler SELECT g, g % 30, 100 FROM generate_series(1, 2000) g"
#? Slotun abonenin onayladığı konumdan geride olup olmadığını gösterir.
psql -c "SELECT slot_name, active, pg_wal_lsn_diff(pg_current_wal_lsn(), confirmed_flush_lsn) > 0 AS geride FROM pg_replication_slots"
#? Abonede işçinin çalışmadığını gösterir.
psql -p 5433 -d rapor -c "SELECT subname, pid IS NOT NULL AS calisiyor FROM pg_stat_subscription"
#? Yayıncının şu anki WAL konumunu HEDEF değişkenine saklar.
HEDEF=$(psql -Atc "SELECT pg_current_wal_lsn()")
#? Aboneliği yeniden açar.
psql -p 5433 -d rapor -q -c "ALTER SUBSCRIPTION siparis_abone ENABLE"
#? Abone, replikasyon slotu üzerinden bu konuma kadar her şeyi onaylayana kadar bekler.
until [ "$(psql -Atc "SELECT confirmed_flush_lsn >= '$HEDEF' FROM pg_replication_slots")" = "t" ]; do sleep 0.2; done
#? Abonedeki sipariş sayısını gösterir.
psql -p 5433 -d rapor -Atc "SELECT 'abonedeki sipariş: ' || count(*) FROM siparisler"

# @example tasma
#? Tek bir işlemde 50.000 sipariş ekler; işlem logical_decoding_work_mem'e sığmaz.
psql -d lokanta -q -c "INSERT INTO siparisler SELECT g, g % 30, 100 FROM generate_series(2001, 52000) g"
#? Abonede 52.000 sipariş olana kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM siparisler")" = "52000" ]; do sleep 0.2; done
#? Yayıncının istatistiklerini hemen yazdırır.
psql -q -c "SELECT pg_stat_force_next_flush()" > /dev/null
#? pg_stat_replication_slots'ta diske taşan işlem görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -Atc "SELECT spill_txns > 0 FROM pg_stat_replication_slots")" = "t" ]; do sleep 0.2; done
#? Slotun diske taşan işlem ve bayt bilgilerini ve akışla gönderilen işlem sayısını gösterir.
psql -c "SELECT slot_name, spill_txns > 0 AS diske_tasti, spill_bytes > 1024 * 1024 AS bir_mb_ustu, stream_txns FROM pg_stat_replication_slots"

# @example akis
#? Aboneliği streaming = parallel yapar: büyük işlemler bitmeden parça parça gönderilir ve abonede paralel uygulanır.
psql -p 5433 -d rapor -q -c "ALTER SUBSCRIPTION siparis_abone SET (streaming = parallel)"
#? Abonelik yeniden bağlanana kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -Atc "SELECT count(*) FROM pg_stat_replication WHERE state = 'streaming'")" = "1" ]; do sleep 0.2; done
#? Tüm siparişleri tek bir işlemde günceller.
psql -d lokanta -q -c "UPDATE siparisler SET tutar = 120"
#? Güncelleme abonede bitene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM siparisler WHERE tutar = 120")" = "52000" ]; do sleep 0.2; done
#? pg_stat_replication_slots'ta akışla gönderilen işlem görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -Atc "SELECT stream_txns > 0 FROM pg_stat_replication_slots")" = "t" ]; do sleep 0.2; done
#? Slotun akışla gönderilen işlem ve bayt bilgilerini gösterir.
psql -c "SELECT slot_name, stream_txns > 0 AS akisla_gitti, stream_bytes > 1024 * 1024 AS bir_mb_ustu FROM pg_stat_replication_slots"
