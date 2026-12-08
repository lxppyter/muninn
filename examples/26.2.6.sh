# 26.2.6 Replication Slots: a standby created with its own slot, the slot in
# pg_replication_slots, the slot holding WAL while the standby is down,
# max_slot_wal_keep_size invalidating the slot, the standby unable to resume,
# and dropping a slot.

# @example kur
#? Birincil sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/lokanta/birincil > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/lokanta/birincil/postgresql.conf
#? Birincil sunucuyu başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/lokanta/birincil -l /srv/lokanta/birincil.log start > /dev/null
#? lokanta veritabanını oluşturur.
psql -q -c "CREATE DATABASE lokanta"
#? siparisler tablosunu oluşturur.
psql -d lokanta -q -c "CREATE TABLE siparisler (id serial PRIMARY KEY, masa int, tutar numeric)"
#? Birincilin fiziksel yedeğini alarak replikayı oluşturur. -R, replikanın birincile bağlanması için standby.signal dosyasını ve primary_conninfo ayarını yazar; -c fast hemen bir checkpoint ister. -C -S sube_replika, birincilde bu adla bir replikasyon slotu oluşturur ve replikayı ona bağlar.
pg_basebackup -D /srv/lokanta/replika -R -C -S sube_replika -c fast
#? Replikanın kullanacağı slotun adını (primary_slot_name) gösterir.
grep -o "primary_slot_name = '[a-z_]*'" /srv/lokanta/replika/postgresql.auto.conf
#? Replikayı 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/lokanta/replika -o "-p 5433" -l /srv/lokanta/replika.log start -w > /dev/null
#? Slot kullanılmaya başlanana kadar bekler.
until [ "$(psql -Atc "SELECT active FROM pg_replication_slots")" = "t" ]; do sleep 0.2; done
#? pg_replication_slots'tan slotun adını, türünü, kullanımda olup olmadığını ve WAL durumunu (wal_status) gösterir.
psql -c "SELECT slot_name, slot_type, active, wal_status FROM pg_replication_slots"

# @example tutma
#? Replikayı durdurur.
pg_ctl -D /srv/lokanta/replika stop > /dev/null
# Replika kapalıyken slot, replikanın ihtiyaç duyacağı WAL'ı birincilde tutar.
#? 6 kez 1.000 sipariş ekleyip pg_switch_wal() ile yeni WAL dosyasına geçer; WAL birikir.
for i in $(seq 1 6); do
  psql -d lokanta -q -c "INSERT INTO siparisler (masa, tutar) SELECT g % 20, 100 FROM generate_series(1, 1000) g"
  psql -q -c "SELECT pg_switch_wal()" > /dev/null
done
#? CHECKPOINT çalıştırır; artık gerekmeyen WAL dosyaları normalde bu sırada silinir.
psql -q -c "CHECKPOINT"
#? Slotun durumunu ve replika için birincilde tutulan WAL miktarını gösterir.
psql -c "SELECT slot_name, active, wal_status, pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS tutulan_wal FROM pg_replication_slots"

# @example sinir
#? max_slot_wal_keep_size'ı 64MB yapar: bir slotun tutabileceği WAL'a üst sınır koyar ve ayarları yeniden yükletir.
psql -q -c "ALTER SYSTEM SET max_slot_wal_keep_size = '64MB'" -c "SELECT pg_reload_conf()"
#? 4 kez 1.000 sipariş ekleyip pg_switch_wal() ile yeni WAL dosyasına geçer; WAL birikir.
for i in $(seq 1 4); do
  psql -d lokanta -q -c "INSERT INTO siparisler (masa, tutar) SELECT g % 20, 100 FROM generate_series(1, 1000) g"
  psql -q -c "SELECT pg_switch_wal()" > /dev/null
done
#? CHECKPOINT çalıştırır; sınırı aşan slot bu sırada geçersiz kılınır.
psql -q -c "CHECKPOINT"
#? Birincil logunda slotun geçersiz kılındığını söyleyen satırı ve ayrıntısını gösterir.
grep -A 1 'invalidating obsolete replication slot' /srv/lokanta/birincil.log
#? Slotun durumunu gösterir; wal_status lost olur.
psql -c "SELECT slot_name, active, wal_status, restart_lsn FROM pg_replication_slots"

# @example kopuk error
#? Replikayı yeni bir log dosyasıyla başlatır.
pg_ctl -D /srv/lokanta/replika -o "-p 5433" -l /srv/lokanta/replika2.log start -w > /dev/null
#? Replika logunda FATAL satırı görünene kadar bekler.
until grep -q 'FATAL' /srv/lokanta/replika2.log; do sleep 0.2; done
#? İlk FATAL satırını gösterir; replika slottan WAL alamaz.
grep -m 1 'FATAL' /srv/lokanta/replika2.log
#? Replikayı durdurur.
pg_ctl -D /srv/lokanta/replika stop > /dev/null
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example sil
#? Kullanılamayan slotu siler; silinmeyen slot sunucuda kalır.
psql -c "SELECT pg_drop_replication_slot('sube_replika')"
#? Kalan slot sayısını gösterir.
psql -c "SELECT count(*) AS slot FROM pg_replication_slots"
