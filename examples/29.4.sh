# 29.4 Row Filters: a publication WHERE (sube = 'İzmir'), the initial copy
# respecting the filter, a mutable function refused in the filter, UPDATE
# refused because the filter column is not in the replica identity, a unique
# index used as replica identity, and UPDATEs that move rows into or out of
# the filter turning into INSERT or DELETE on the subscriber.

# @example kur
#? Yayıncı sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/otel/merkez > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/otel/merkez/postgresql.conf
#? Yayıncı sunucuyu 5432 portunda başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/otel/merkez -l /srv/otel/merkez.log start > /dev/null
#? otel veritabanını oluşturur.
psql -q -c "CREATE DATABASE otel"
#? rezervasyonlar tablosunu oluşturur ve iki şubeye ait dört rezervasyon ekler.
psql -d otel -q <<'SQL'
CREATE TABLE rezervasyonlar (id int PRIMARY KEY, sube text NOT NULL, misafir text, giris date);
INSERT INTO rezervasyonlar VALUES
  (1, 'İzmir', 'Elif Kaya', '2026-12-20'),
  (2, 'Bodrum', 'Can Demir', '2026-12-21'),
  (3, 'İzmir', 'Deniz Ak', '2026-12-22'),
  (4, 'Bodrum', 'Ozan Er', '2026-12-23');
SQL
#? Yalnızca İzmir şubesinin satırlarını gönderen, WHERE süzgeçli bir yayın oluşturur.
psql -d otel -c "CREATE PUBLICATION izmir_yayini FOR TABLE rezervasyonlar WHERE (sube = 'İzmir')"
#? psql'in \dRp+ meta-komutu yayının ayrıntılarını ve içindeki tabloları gösterir; sed yalnızca tablolar bölümünü alır.
psql -d otel -c "\dRp+ izmir_yayini" | sed -n '/^Tables/,$p'
#? Abone sunucu için ikinci bir küme oluşturur.
initdb -D /srv/otel/izmir > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/otel/izmir/postgresql.conf
#? Abone sunucuyu 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/otel/izmir -o "-p 5433" -l /srv/otel/izmir.log start -w > /dev/null
#? Abonede sube veritabanını oluşturur.
psql -p 5433 -q -c "CREATE DATABASE sube"
#? pg_dump ile yayıncıdaki rezervasyonlar tablosunun yalnızca yapısını alır ve abonede oluşturur; mantıksal replikasyon tablo yapısını kopyalamaz.
pg_dump -d otel --schema-only -t rezervasyonlar | psql -p 5433 -d sube -q > /dev/null
#? izmir_abone aboneliğini oluşturur: yayıncıya bağlanır, izmir_yayini yayınına abone olur, yayıncıda bir replikasyon slotu açar ve tabloların mevcut verisini kopyalar.
psql -p 5433 -d sube -c "CREATE SUBSCRIPTION izmir_abone CONNECTION 'port=5432 dbname=otel' PUBLICATION izmir_yayini"
#? Abonedeki her tablonun ilk kopyası bitip durumu r (ready) olana kadar bekler.
until [ "$(psql -p 5433 -d sube -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
#? Abonedeki rezervasyonları gösterir; yalnızca İzmir satırları gelmiştir.
psql -p 5433 -d sube -c "SELECT * FROM rezervasyonlar ORDER BY id"

# @example ifade error
#? now() kullanan bir süzgeçle yayın oluşturmayı dener; süzgeçte değeri değişebilen fonksiyonlara izin verilmez.
psql -d otel -c "CREATE PUBLICATION gelecek FOR TABLE rezervasyonlar WHERE (giris > now())"

# @example kimlik error
#? Yayıncıda bir rezervasyonu güncellemeyi dener; süzgeçteki sube kolonu replica identity'nin (birincil anahtar) parçası değildir.
psql -d otel -c "UPDATE rezervasyonlar SET misafir = 'Elif Kaya Demir' WHERE id = 1"

# @example indeks
#? id ve sube üzerinde benzersiz bir indeks oluşturur, onu replica identity yapar ve güncellemeyi yeniden dener.
psql -d otel <<'SQL'
CREATE UNIQUE INDEX rez_id_sube ON rezervasyonlar (id, sube);
ALTER TABLE rezervasyonlar REPLICA IDENTITY USING INDEX rez_id_sube;
UPDATE rezervasyonlar SET misafir = 'Elif Kaya Demir' WHERE id = 1;
SQL
#? Güncelleme abonede görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d sube -Atc "SELECT misafir FROM rezervasyonlar WHERE id = 1")" = "Elif Kaya Demir" ]; do sleep 0.2; done
#? Abonedeki rezervasyonları gösterir.
psql -p 5433 -d sube -c "SELECT * FROM rezervasyonlar ORDER BY id"

# @example tasima
#? Üç güncelleme yapar: 2 numarayı İzmir'e taşır, 3 numarayı İzmir'den çıkarır, 4 numaranın (Bodrum) misafirini değiştirir.
psql -d otel -c "UPDATE rezervasyonlar SET sube = 'İzmir' WHERE id = 2" -c "UPDATE rezervasyonlar SET sube = 'Bodrum' WHERE id = 3" -c "UPDATE rezervasyonlar SET misafir = 'Ozan Eren' WHERE id = 4"
#? Yayıncının şu anki WAL konumunu LSN değişkenine saklar.
LSN=$(psql -Atc "SELECT pg_current_wal_lsn()")
#? Abone, izmir_abone slotu üzerinden bu konuma kadar her şeyi onaylayana kadar bekler.
until [ "$(psql -Atc "SELECT confirmed_flush_lsn >= '$LSN' FROM pg_replication_slots WHERE slot_name = 'izmir_abone'")" = "t" ]; do sleep 0.2; done
#? Yayıncıdaki rezervasyonların şubelerini tek satırda listeler.
psql -d otel -Atc "SELECT 'merkez: ' || string_agg(id || ' ' || sube, ', ' ORDER BY id) FROM rezervasyonlar"
#? Abonedeki rezervasyonları gösterir; süzgece giren satır eklenmiş, süzgeçten çıkan satır silinmiştir.
psql -p 5433 -d sube -c "SELECT * FROM rezervasyonlar ORDER BY id"
