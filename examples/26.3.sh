# 26.3 Failover: the primary crashes, the standby is promoted with pg_promote()
# and moves to timeline 2, the old primary comes back and accepts writes too
# (split brain), it cannot simply follow the new primary, and pg_rewind turns it
# into a standby of the new primary.

# @example kur
#? A sunucusu için yeni bir veritabanı kümesi oluşturur. Çıktısı ve hataları gizlenir.
initdb -D /srv/vet/a > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/vet/a/postgresql.conf
#? postgresql.conf'un sonuna wal_keep_size = '128MB' ekler; A, replikaların ihtiyaç duyabileceği WAL'ı bu kadar tutar.
echo "wal_keep_size = '128MB'" >> /srv/vet/a/postgresql.conf
#? A sunucusunu 5432 portunda başlatır.
pg_ctl -D /srv/vet/a -l /srv/vet/a.log start > /dev/null
#? klinik veritabanını oluşturur.
psql -q -c "CREATE DATABASE klinik"
#? randevular tablosunu oluşturur ve iki satır ekler.
psql -d klinik -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta text, saat text)" -c "INSERT INTO randevular VALUES (1, 'Pamuk', '09:00'), (2, 'Karabaş', '09:30')"
#? A'nın fiziksel yedeğini alarak B replikasını oluşturur; -R, B'nin A'ya bağlanması için gereken ayarları yazar.
pg_basebackup -D /srv/vet/b -R -c fast
#? B'yi 5433 portunda başlatır.
pg_ctl -D /srv/vet/b -o "-p 5433" -l /srv/vet/b.log start -w > /dev/null
#? Replika WAL akışına (streaming) başlayana kadar bekler.
until [ "$(psql -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
#? A'nın replika olup olmadığını gösterir.
psql -Atc "SELECT 'A (5432) replika mı: ' || pg_is_in_recovery()"
#? B'nin replika olup olmadığını gösterir.
psql -p 5433 -Atc "SELECT 'B (5433) replika mı: ' || pg_is_in_recovery()"

# @example cokme error
# A çöker.
#? A'yı immediate modda durdurur: çökmüş gibi.
pg_ctl -D /srv/vet/a -m immediate stop > /dev/null
#? A'ya bağlanmayı dener ve hata mesajının yalnızca sebebini gösterir.
psql -d klinik -c "SELECT 1" 2>&1 | grep -o 'Connection refused\|No such file or directory' | head -1
#? B'ye yazmayı dener; B hâlâ replika ve salt okunurdur.
psql -p 5433 -d klinik -c "INSERT INTO randevular VALUES (3, 'Boncuk', '10:00')"

# @example terfi
#? pg_promote() ile B'yi birincil yapar.
psql -p 5433 -c "SELECT pg_promote()"
#? B'nin artık kurtarma modunda olmadığını ve zaman çizgisini (timeline) gösterir.
psql -p 5433 -c "SELECT pg_is_in_recovery(), timeline_id FROM pg_control_checkpoint()"
#? B'nin logunda yeni zaman çizgisinin seçildiğini ve bağlantı kabul etmeye hazır olduğunu gösteren satırları bulur.
grep -E 'selected new timeline|archive recovery complete|ready to accept' /srv/vet/b.log | tail -3
#? B'ye yazar; artık yazılabilir.
psql -p 5433 -d klinik -c "INSERT INTO randevular VALUES (3, 'Boncuk', '10:00')"

# @example iki-birincil
# Eski birincil A yeniden açılırsa ne olur?
#? A'yı yeniden başlatır; A kendini hâlâ birincil sanır.
pg_ctl -D /srv/vet/a -l /srv/vet/a.log start -w > /dev/null
#? A'ya aynı id ile farklı bir randevu yazar.
psql -d klinik -c "INSERT INTO randevular VALUES (3, 'Zeytin', '10:00')"
#? A'daki randevuları tek satırda listeler.
psql -d klinik -Atc "SELECT 'A: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular"
#? B'deki randevuları tek satırda listeler.
psql -p 5433 -d klinik -Atc "SELECT 'B: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular"

# @example takip error
#? A'yı durdurur.
pg_ctl -D /srv/vet/a stop > /dev/null
#? A'nın veri dizinine standby.signal koyar; A replika olarak açılacaktır.
touch /srv/vet/a/standby.signal
#? A'ya, B'ye (5433) bağlanması için primary_conninfo ekler.
echo "primary_conninfo = 'port=5433'" >> /srv/vet/a/postgresql.auto.conf
#? A'yı replika olarak başlatır.
pg_ctl -D /srv/vet/a -l /srv/vet/a2.log start > /dev/null
#? A'nın logunda zaman çizgilerinin ayrıştığını söyleyen satır görünene kadar bekler.
until grep -q 'is not a child\|forked off' /srv/vet/a2.log; do sleep 0.2; done
#? Bu satırı gösterir; A, B'nin zaman çizgisini takip edemez. sed değişen WAL konumlarını X/XXXXXXXX yapar.
grep -m 1 'forked off' /srv/vet/a2.log | sed -E 's|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g'
#? A'yı durdurur.
pg_ctl -D /srv/vet/a stop > /dev/null 2>&1
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example rewind
#? pg_rewind, A'nın veri dizinini B'ninkiyle ayrıştıkları noktaya geri sarar ve B'den farkları kopyalar; -R, A'yı B'nin replikası olarak ayarlar.
pg_rewind --target-pgdata=/srv/vet/a --source-server="port=5433 dbname=postgres" -R 2>&1 | sed -E "s|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g"
#? A'yı başlatır.
pg_ctl -D /srv/vet/a -l /srv/vet/a3.log start -w > /dev/null
#? B'de A'nın replika olarak bağlanmasını bekler.
until [ "$(psql -p 5433 -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
#? A'nın logunda salt okunur bağlantı kabul ettiğini ve WAL akışına başladığını gösteren satırları bulur.
grep -E "read-only connections|started streaming" /srv/vet/a3.log | sed -E "s|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g"
#? A'nın artık replika olduğunu gösterir.
psql -Atc "SELECT 'A replika mı: ' || pg_is_in_recovery()"
#? A'daki randevuları tek satırda listeler. A'ya yazılan çakışan satır gitmiş, B'nin verisi gelmiştir.
psql -d klinik -Atc "SELECT 'A: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular"
