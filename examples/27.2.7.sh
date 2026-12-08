# 27.2.7 pg_stat_recovery (new in PostgreSQL 19): no row on the primary, one
# row on a streaming standby; last replayed LSN and timeline, the time of the
# last replayed commit, pausing replay (pause_state, receive LSN moving ahead
# of the replayed LSN), resuming, and the view becoming empty after promote.
# LSNs and times differ on every run, so only comparisons are printed.

# @example kur
#? Birincil sunucu için yeni bir veritabanı kümesi oluşturur. Çıktısı ve hataları gizlenir.
initdb -D /srv/sifa/birincil > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/sifa/birincil/postgresql.conf
#? Birincil sunucuyu başlatır.
pg_ctl -D /srv/sifa/birincil -l /srv/sifa/birincil.log start > /dev/null
#? sifa veritabanını oluşturur.
psql -q -c "CREATE DATABASE sifa"
#? randevular tablosunu oluşturur.
psql -d sifa -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta text)"
#? Birincilin fiziksel yedeğini alarak replikayı oluşturur; -R, replikanın birincile bağlanması için gereken ayarları yazar.
pg_basebackup -D /srv/sifa/replika -R -c fast
#? Replikayı 5433 portunda başlatır.
pg_ctl -D /srv/sifa/replika -o "-p 5433" -l /srv/sifa/replika.log start -w > /dev/null
#? Replika WAL akışına (streaming) başlayana kadar bekler.
until [ "$(psql -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
#? Birincilde pg_stat_recovery'nin satır sayısını gösterir; kurtarma yapmayan sunucuda boştur.
psql -c "SELECT count(*) AS birincilde FROM pg_stat_recovery"
#? Replikada pg_stat_recovery'nin satır sayısını gösterir.
psql -p 5433 -c "SELECT count(*) AS replikada FROM pg_stat_recovery"
#? Replikada kurtarmanın durumunu gösterir: promote istenmiş mi, uygulanan son zaman çizgisi, her şeyin uygulanıp uygulanmadığı ve duraklatma durumu.
psql -p 5433 -c "SELECT promote_triggered, last_replayed_tli, replay_end_lsn = last_replayed_end_lsn AS bosta, pause_state FROM pg_stat_recovery"

# @example uygula
#? Birincile bir randevu ekler ve bu yazmanın WAL konumunu (LSN) LSN değişkenine saklar.
LSN=$(psql -d sifa -Atc "INSERT INTO randevular VALUES (1, 'Ayşe Demir') RETURNING pg_current_wal_insert_lsn()" | head -1)
#? Replika bu konumu uygulayana kadar bekler.
until [ "$(psql -p 5433 -Atc "SELECT last_replayed_end_lsn >= '$LSN' FROM pg_stat_recovery")" = t ]; do sleep 0.2; done
#? pg_stat_recovery'deki son uygulanan konum ve zamanın eski fonksiyonlarla (pg_last_wal_replay_lsn, pg_last_xact_replay_timestamp) aynı olduğunu gösterir.
psql -p 5433 -c "SELECT last_replayed_end_lsn = pg_last_wal_replay_lsn() AS ayni_lsn, recovery_last_xact_time = pg_last_xact_replay_timestamp() AS ayni_zaman, now() - recovery_last_xact_time < interval '1 minute' AS yeni FROM pg_stat_recovery"
#? Replikada randevuları okur.
psql -p 5433 -d sifa -c "SELECT * FROM randevular"

# @example duraklat
#? pg_wal_replay_pause() ile replikada WAL uygulamayı duraklatır.
psql -p 5433 -c "SELECT pg_wal_replay_pause()" > /dev/null
#? Duraklatma tamamlanana kadar bekler.
until [ "$(psql -p 5433 -Atc "SELECT pause_state FROM pg_stat_recovery")" = paused ]; do sleep 0.2; done
#? Birincile bir randevu ekler ve bu yazmanın WAL konumunu (LSN) LSN değişkenine saklar.
LSN=$(psql -d sifa -Atc "INSERT INTO randevular VALUES (2, 'Can Öztürk') RETURNING pg_current_wal_insert_lsn()" | head -1)
#? Replika bu konumu alana (ama uygulamayana) kadar bekler.
until [ "$(psql -p 5433 -Atc "SELECT pg_last_wal_receive_lsn() >= '$LSN'")" = t ]; do sleep 0.2; done
#? Duraklatma durumunu ve alınıp henüz uygulanmamış WAL olup olmadığını gösterir.
psql -p 5433 -c "SELECT pause_state, pg_last_wal_receive_lsn() > last_replayed_end_lsn AS alinmis_uygulanmamis FROM pg_stat_recovery"
#? Replikada randevuları sayar; yeni satır henüz uygulanmamıştır.
psql -p 5433 -d sifa -c "SELECT count(*) FROM randevular"

# @example devam
#? Birincilin şu anki WAL konumunu LSN değişkenine saklar.
LSN=$(psql -Atc "SELECT pg_current_wal_lsn()")
#? pg_wal_replay_resume() ile WAL uygulamayı sürdürür.
psql -p 5433 -c "SELECT pg_wal_replay_resume()" > /dev/null
#? Replika bu konumu uygulayana kadar bekler.
until [ "$(psql -p 5433 -Atc "SELECT last_replayed_end_lsn >= '$LSN' FROM pg_stat_recovery")" = t ]; do sleep 0.2; done
#? Duraklatma durumunu gösterir.
psql -p 5433 -c "SELECT pause_state FROM pg_stat_recovery"
#? Replikada randevuları yeniden sayar.
psql -p 5433 -d sifa -c "SELECT count(*) FROM randevular"

# @example promote
#? pg_promote() ile replikayı birincil yapar.
psql -p 5433 -c "SELECT pg_promote()"
#? Artık kurtarma modunda olmadığını ve pg_stat_recovery'nin boş olduğunu gösterir.
psql -p 5433 -c "SELECT pg_is_in_recovery(), (SELECT count(*) FROM pg_stat_recovery) AS satir"
