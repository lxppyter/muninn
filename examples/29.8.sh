# 29.8 Conflicts: a row inserted locally on the subscriber makes the
# publisher's INSERT fail (insert_exists, apply worker retries forever),
# pg_stat_subscription_stats, fixing by deleting the local row, ALTER
# SUBSCRIPTION ... SKIP with the LSN from the log, disable_on_error, and
# conflicts that are only logged (update_missing, delete_missing).

# @example kur
#? Yayıncı sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/vet/merkez > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/vet/merkez/postgresql.conf
#? Yayıncı sunucuyu 5432 portunda başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/vet/merkez -l /srv/vet/merkez.log start > /dev/null
#? klinik veritabanını oluşturur.
psql -q -c "CREATE DATABASE klinik"
#? randevular tablosunu oluşturur, iki randevu ekler ve randevu_yayini yayınını oluşturur.
psql -d klinik -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta text, saat text)" -c "INSERT INTO randevular VALUES (1, 'Pamuk', '09:00'), (2, 'Karabaş', '09:30')" -c "CREATE PUBLICATION randevu_yayini FOR TABLE randevular"
#? Abone sunucu için ikinci bir küme oluşturur.
initdb -D /srv/vet/sube > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/vet/sube/postgresql.conf
#? Abone sunucuyu 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/vet/sube -o "-p 5433" -l /srv/vet/sube.log start -w > /dev/null
#? Abonede klinik veritabanını oluşturur.
psql -p 5433 -q -c "CREATE DATABASE klinik"
#? Abonede randevular tablosunu oluşturur.
psql -p 5433 -d klinik -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta text, saat text)"
#? randevu_abone aboneliğini oluşturur: yayıncıya bağlanır, randevu_yayini yayınına abone olur, yayıncıda bir replikasyon slotu açar ve tabloların mevcut verisini kopyalar. Bilgi mesajları gizlenir.
psql -p 5433 -d klinik -q -c "CREATE SUBSCRIPTION randevu_abone CONNECTION 'port=5432 dbname=klinik' PUBLICATION randevu_yayini" 2> /dev/null
#? Abonede iki randevu görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d klinik -Atc "SELECT count(*) FROM randevular")" = "2" ]; do sleep 0.2; done
#? Abonedeki randevuları gösterir.
psql -p 5433 -d klinik -c "SELECT * FROM randevular ORDER BY id"

# @example cakisma error
# Abonede elle yazılan satır, yayıncıdan gelen satırla çakışır.
#? Abonede doğrudan 3 numaralı randevuyu ekler.
psql -p 5433 -d klinik -c "INSERT INTO randevular VALUES (3, 'Boncuk', '10:00')"
#? Yayıncıda da 3 numaralı (farklı) bir randevu ve 4 numaralı bir randevu ekler.
psql -d klinik -c "INSERT INTO randevular VALUES (3, 'Zeytin', '10:00')" -c "INSERT INTO randevular VALUES (4, 'Duman', '10:30')"
#? Abone logunda insert_exists çakışması en az iki kez görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(grep -c 'conflict=insert_exists' /srv/vet/sube.log)" -ge 2 ]; do sleep 0.2; done
#? Logdaki ilk çakışma mesajını ve ayrıntılarını gösterir; sed değişen numaraları sadeleştirir.
grep -m 1 -A 3 'conflict detected' /srv/vet/sube.log | sed -E 's|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g; s/transaction [0-9]+/transaction N/g; s/"pg_[0-9]+"/"pg_N"/'
#? Abonedeki randevuları listeler; abonelik çakışmada takılır, 4 numara da gelmez.
psql -p 5433 -d klinik -Atc "SELECT 'abonedeki randevular: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example istatistik
#? pg_stat_subscription_stats'tan aboneliğin uygulama hatası ve insert_exists çakışması olup olmadığını gösterir.
psql -p 5433 -d klinik -c "SELECT subname, apply_error_count > 0 AS hata_var, confl_insert_exists > 0 AS insert_exists FROM pg_stat_subscription_stats"

# @example coz
#? Çakışmayı çözmek için abonedeki 3 numaralı satırı siler.
psql -p 5433 -d klinik -c "DELETE FROM randevular WHERE id = 3"
#? Abonede dört randevu olana kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d klinik -Atc "SELECT count(*) FROM randevular")" = "4" ]; do sleep 0.2; done
#? Abonedeki randevuları gösterir; yayıncıdaki 3 ve 4 numara gelmiştir.
psql -p 5433 -d klinik -c "SELECT * FROM randevular ORDER BY id"

# @example atla
#? Abonede 5 numaralı randevuyu ekler.
psql -p 5433 -d klinik -q -c "INSERT INTO randevular VALUES (5, 'Tarçın', '11:00')"
#? Yayıncıda bir işlem içinde 5 ve 6 numaralı randevuları ekler; 5 numara çakışacaktır.
psql -d klinik -q <<'SQL'
BEGIN;
INSERT INTO randevular VALUES (5, 'Fındık', '11:00');
INSERT INTO randevular VALUES (6, 'Mia', '11:30');
COMMIT;
SQL
#? Abone logunda 5 numaralı satırın çakışması görünene kadar saniyenin beşte biri aralıklarla bekler.
until grep -q 'remote row (5' /srv/vet/sube.log; do sleep 0.2; done
#? Logdan, çakışan işlemin bittiği WAL konumunu LSN değişkenine alır.
LSN=$(grep -o 'finished at [0-9A-F]*/[0-9A-F]*' /srv/vet/sube.log | tail -1 | cut -d' ' -f3)
#? SKIP ile aboneliğe bu işlemi tamamen atlamasını söyler.
psql -p 5433 -d klinik -c "ALTER SUBSCRIPTION randevu_abone SKIP (lsn = '$LSN')"
#? Logda atlamanın tamamlandığı yazana kadar saniyenin beşte biri aralıklarla bekler.
until grep -q 'completed skipping' /srv/vet/sube.log; do sleep 0.2; done
#? Atlamanın tamamlandığını söyleyen log satırını gösterir.
grep -m 1 'completed skipping' /srv/vet/sube.log | sed -E 's|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g'
#? Yayıncıda 7 numaralı randevuyu ekler.
psql -d klinik -q -c "INSERT INTO randevular VALUES (7, 'Limon', '12:00')"
#? 7 numara abonede görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d klinik -Atc "SELECT count(*) FROM randevular WHERE id = 7")" = "1" ]; do sleep 0.2; done
#? Yayıncıdaki 5 ve sonrası randevuları listeler.
psql -d klinik -Atc "SELECT 'merkez: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular WHERE id >= 5"
#? Abonedekileri listeler; atlanan işlemin tamamı (6 numara dahil) gelmemiştir.
psql -p 5433 -d klinik -Atc "SELECT 'şube:   ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular WHERE id >= 5"

# @example kapat
#? Aboneliğe disable_on_error = true verir: uygulama hatasında abonelik kendini kapatır.
psql -p 5433 -d klinik -c "ALTER SUBSCRIPTION randevu_abone SET (disable_on_error = true)"
#? Abonede 8 numaralı randevuyu ekler.
psql -p 5433 -d klinik -q -c "INSERT INTO randevular VALUES (8, 'Paşa', '13:00')"
#? Yayıncıda da 8 numaralı bir randevu ekler; çakışacaktır.
psql -d klinik -q -c "INSERT INTO randevular VALUES (8, 'Kömür', '13:00')"
#? Abonelik kapanana kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d klinik -Atc "SELECT subenabled FROM pg_subscription")" = "f" ]; do sleep 0.2; done
#? Logda aboneliğin kapatıldığını söyleyen satırı gösterir.
grep -m 1 'has been disabled' /srv/vet/sube.log
#? Aboneliğin açık olup olmadığını gösterir.
psql -p 5433 -d klinik -c "SELECT subname, subenabled FROM pg_subscription"

# @example sadece-log
#? Abonedeki çakışan satırı siler ve aboneliği yeniden açar.
psql -p 5433 -d klinik -q -c "DELETE FROM randevular WHERE id = 8" -c "ALTER SUBSCRIPTION randevu_abone ENABLE"
#? Yayıncıdaki 8 numara abonede görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d klinik -Atc "SELECT hasta FROM randevular WHERE id = 8")" = "Kömür" ]; do sleep 0.2; done
#? Abonede 1 ve 2 numaralı randevuları siler.
psql -p 5433 -d klinik -q -c "DELETE FROM randevular WHERE id IN (1, 2)"
#? Yayıncıda 1 numarayı günceller ve 2 numarayı siler; abonede bu satırlar yoktur.
psql -d klinik -c "UPDATE randevular SET saat = '09:15' WHERE id = 1" -c "DELETE FROM randevular WHERE id = 2"
#? Logda delete_missing çakışması görünene kadar saniyenin beşte biri aralıklarla bekler.
until grep -q 'conflict=delete_missing' /srv/vet/sube.log; do sleep 0.2; done
#? Logdaki update_missing ve delete_missing satırlarını gösterir; bu çakışmalar yalnızca loglanır ve değişiklik atlanır.
grep -E 'conflict=(update|delete)_missing' /srv/vet/sube.log
#? Aboneliğin hâlâ açık olduğunu gösterir.
psql -p 5433 -d klinik -c "SELECT subenabled FROM pg_subscription"
