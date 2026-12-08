# 26.2.8 Synchronous Replication: synchronous_standby_names and sync_state,
# remote_apply making a commit visible on the standby at once, a COMMIT that
# hangs when the synchronous standby is down (wait event SyncRep), cancelling
# it (already committed locally), and releasing waits by clearing the setting.

# @example kur
#? Birincil sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/cuzdan/birincil > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/cuzdan/birincil/postgresql.conf
#? Birincil sunucuyu başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/cuzdan/birincil -l /srv/cuzdan/birincil.log start > /dev/null
#? cuzdan veritabanını oluşturur.
psql -q -c "CREATE DATABASE cuzdan"
#? transferler tablosunu oluşturur.
psql -d cuzdan -q -c "CREATE TABLE transferler (id int PRIMARY KEY, gonderen text, alan text, tutar int)"
#? Birincilin fiziksel yedeğini alarak replikayı oluşturur. -R, replikanın birincile bağlanması için standby.signal dosyasını ve primary_conninfo ayarını yazar; -c fast hemen bir checkpoint ister.
pg_basebackup -D /srv/cuzdan/replika -R -c fast
#? Replikanın postgresql.conf'una cluster_name = 'yedek' ekler; replika birincile bu adla bağlanır.
echo "cluster_name = 'yedek'" >> /srv/cuzdan/replika/postgresql.conf
#? Replikayı 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/cuzdan/replika -o "-p 5433" -l /srv/cuzdan/replika.log start -w > /dev/null
#? synchronous_standby_names'i 'yedek' yapar: commit'ler bu replikanın onayını bekler ve ayarları yeniden yükletir.
psql -q -c "ALTER SYSTEM SET synchronous_standby_names = 'yedek'" -c "SELECT pg_reload_conf()"
#? Replika eşzamanlı (sync) olarak görünene kadar bekler.
until [ "$(psql -Atc "SELECT sync_state FROM pg_stat_replication")" = "sync" ]; do sleep 0.2; done
#? Birincilde replikanın adını, durumunu ve eşzamanlılığını gösterir.
psql -c "SELECT application_name, state, sync_state FROM pg_stat_replication"

# @example remote-apply
#? Oturumda synchronous_commit'i remote_apply yapar ve bir transfer ekler; commit, replika bu satırı uygulayana kadar bekler.
psql -d cuzdan <<'SQL'
SET synchronous_commit = remote_apply;
INSERT INTO transferler VALUES (1, 'Ayşe', 'Mehmet', 200);
SQL
#? Replikada transferleri okur; satır hemen görünür.
psql -p 5433 -d cuzdan -c "SELECT * FROM transferler"

# @example bekleyen
# Eşzamanlı replika kapanırsa commit'ler bekler.
#? Replikayı durdurur.
pg_ctl -D /srv/cuzdan/replika stop > /dev/null
#? Arka planda bir transfer eklemeyi dener; commit, replikanın onayını beklemeye başlar.
psql -d cuzdan -c "INSERT INTO transferler VALUES (2, 'Mehmet', 'Zeynep', 50)" > /srv/cuzdan/oturum.txt 2>&1 &
#? Kabuğu 2 saniye bekletir; arka planda açılan oturumun beklemeye girmesine zaman tanır.
sleep 2
#? pg_stat_activity'de SyncRep olayında bekleyen oturumu gösterir.
psql -c "SELECT state, wait_event_type, wait_event, query FROM pg_stat_activity WHERE wait_event = 'SyncRep'"
#? Bekleyen oturumun sorgusunu iptal eder.
psql -q -c "SELECT pg_cancel_backend(pid) FROM pg_stat_activity WHERE wait_event = 'SyncRep'" > /dev/null
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? İptal edilen oturumun aldığı uyarıyı gösterir.
cat /srv/cuzdan/oturum.txt
#? Birincildeki transferleri listeler; işlem yerelde commit edilmiştir.
psql -d cuzdan -c "SELECT * FROM transferler ORDER BY id"

# @example birak
#? Arka planda bir transfer daha eklemeyi dener; commit yine bekler.
psql -d cuzdan -c "INSERT INTO transferler VALUES (3, 'Zeynep', 'Ayşe', 75)" > /srv/cuzdan/oturum2.txt 2>&1 &
#? Kabuğu 2 saniye bekletir; arka planda açılan oturumun beklemeye girmesine zaman tanır.
sleep 2
#? Bekleyen oturum sayısını gösterir.
psql -Atc "SELECT count(*) AS bekleyen FROM pg_stat_activity WHERE wait_event = 'SyncRep'"
#? synchronous_standby_names'i varsayılanına (boş) döndürür; artık hiçbir replika beklenmez ve ayarları yeniden yükletir.
psql -q -c "ALTER SYSTEM RESET synchronous_standby_names" -c "SELECT pg_reload_conf()"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Arka plandaki oturumun çıktısını gösterir; bekleme bitmiş ve INSERT tamamlanmıştır.
cat /srv/cuzdan/oturum2.txt
