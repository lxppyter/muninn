# 29.5 Column Lists: publishing only some columns of a patient table (no
# national ID, no phone), a subscriber table with just those columns, a column
# list that leaves out the replica identity refused at UPDATE time, and
# generated columns: not published by default, published with
# publish_generated_columns = stored.

# @example kur
#? Yayıncı sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/asm/merkez > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/asm/merkez/postgresql.conf
#? Yayıncı sunucuyu 5432 portunda başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/asm/merkez -l /srv/asm/merkez.log start > /dev/null
#? asm veritabanını oluşturur.
psql -q -c "CREATE DATABASE asm"
#? Kişisel bilgiler içeren hastalar tablosunu oluşturur ve iki hasta ekler.
psql -d asm -q <<'SQL'
CREATE TABLE hastalar (id int PRIMARY KEY, ad text, tc_kimlik text, telefon text, kan_grubu text, il text);
INSERT INTO hastalar VALUES
  (1, 'Ahmet Yılmaz', '10000000146', '0532 000 00 01', 'A Rh+', 'Ankara'),
  (2, 'Zehra Şahin', '10000000220', '0532 000 00 02', '0 Rh-', 'Konya');
SQL
#? Yalnızca id, kan_grubu ve il kolonlarını gönderen, kolon listeli bir yayın oluşturur.
psql -d asm -c "CREATE PUBLICATION istatistik FOR TABLE hastalar (id, kan_grubu, il)"
#? psql'in \dRp+ meta-komutu yayının ayrıntılarını ve içindeki tabloları gösterir; sed yalnızca tablolar bölümünü alır.
psql -d asm -c "\dRp+ istatistik" | sed -n '/^Tables/,$p'
#? Abone sunucu için ikinci bir küme oluşturur.
initdb -D /srv/asm/bakanlik > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/asm/bakanlik/postgresql.conf
#? Abone sunucuyu 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/asm/bakanlik -o "-p 5433" -l /srv/asm/bakanlik.log start -w > /dev/null
#? Abonede rapor veritabanını oluşturur.
psql -p 5433 -q -c "CREATE DATABASE rapor"
#? Abonede yalnızca yayınlanan kolonlarla hastalar tablosunu oluşturur.
psql -p 5433 -d rapor -q -c "CREATE TABLE hastalar (id int PRIMARY KEY, kan_grubu text, il text)"
#? istatistik_abone aboneliğini oluşturur: yayıncıya bağlanır, istatistik yayınına abone olur, yayıncıda bir replikasyon slotu açar ve tabloların mevcut verisini kopyalar.
psql -p 5433 -d rapor -c "CREATE SUBSCRIPTION istatistik_abone CONNECTION 'port=5432 dbname=asm' PUBLICATION istatistik"
#? Abonedeki her tablonun ilk kopyası bitip durumu r (ready) olana kadar bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
#? Abonedeki hastaları gösterir.
psql -p 5433 -d rapor -c "SELECT * FROM hastalar ORDER BY id"

# @example degisiklik
#? Yayıncıda bir hasta ekler ve bir hastanın telefonunu ve ilini günceller.
psql -d asm -c "INSERT INTO hastalar VALUES (3, 'Murat Can', '10000000394', '0532 000 00 03', 'B Rh+', 'İzmir')" -c "UPDATE hastalar SET telefon = '0532 000 00 11', il = 'Eskişehir' WHERE id = 1"
#? Güncelleme abonede görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT il FROM hastalar WHERE id = 1")" = "Eskişehir" ]; do sleep 0.2; done
#? Abonedeki hastaları gösterir; yalnızca yayınlanan kolonlar gelir.
psql -p 5433 -d rapor -c "SELECT * FROM hastalar ORDER BY id"

# @example kimlik error
#? id'yi dışarıda bırakan bir kolon listesiyle ikinci bir yayın oluşturur.
psql -d asm -c "CREATE PUBLICATION anonim FOR TABLE hastalar (kan_grubu, il)"
#? Güncelleme yapmayı dener; yayının kolon listesi replica identity'yi (id) kapsamadığı için reddedilir.
psql -d asm -c "UPDATE hastalar SET kan_grubu = '0 Rh+' WHERE id = 2"

# @example uretilmis
#? Hatalı yayını siler.
psql -d asm -q -c "DROP PUBLICATION anonim"
#? Üretilmiş (GENERATED ... STORED) vki kolonu olan olcumler tablosunu oluşturur ve bir ölçüm ekler.
psql -d asm -q <<'SQL'
CREATE TABLE olcumler (id int PRIMARY KEY, boy_cm int, kilo numeric,
  vki numeric GENERATED ALWAYS AS (round(kilo / (boy_cm / 100.0) ^ 2, 1)) STORED);
INSERT INTO olcumler (id, boy_cm, kilo) VALUES (1, 175, 82);
SQL
#? olcumler için yayın oluşturur.
psql -d asm -c "CREATE PUBLICATION olcum_yayini FOR TABLE olcumler"
#? Abonede vki'nin sıradan bir kolon olduğu olcumler tablosunu oluşturur.
psql -p 5433 -d rapor -q -c "CREATE TABLE olcumler (id int PRIMARY KEY, boy_cm int, kilo numeric, vki numeric)"
#? olcum_abone aboneliğini oluşturur: yayıncıya bağlanır, olcum_yayini yayınına abone olur, yayıncıda bir replikasyon slotu açar ve tabloların mevcut verisini kopyalar. Bilgi mesajları gizlenir.
psql -p 5433 -d rapor -q -c "CREATE SUBSCRIPTION olcum_abone CONNECTION 'port=5432 dbname=asm' PUBLICATION olcum_yayini" 2> /dev/null
#? İlk ölçüm abonede görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM olcumler")" = "1" ]; do sleep 0.2; done
#? Yayının üretilmiş kolonları da göndermesini sağlar (publish_generated_columns = stored).
psql -d asm -c "ALTER PUBLICATION olcum_yayini SET (publish_generated_columns = stored)"
#? Yayıncıda ikinci bir ölçüm ekler.
psql -d asm -c "INSERT INTO olcumler (id, boy_cm, kilo) VALUES (2, 162, 58)"
#? İkinci ölçüm abonede görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM olcumler")" = "2" ]; do sleep 0.2; done
#? Yayıncıdaki ölçümleri gösterir.
psql -d asm -c "SELECT * FROM olcumler ORDER BY id"
#? Abonedeki ölçümleri gösterir; ayardan önce kopyalanan satırda vki boştur.
psql -p 5433 -d rapor -c "SELECT * FROM olcumler ORDER BY id"
