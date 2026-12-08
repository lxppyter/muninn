# 25.3.5 Recovering Using a Continuous Archive Backup (PITR) and 25.3.6
# Timelines: a base backup and a WAL archive, an accidental DROP TABLE,
# finding the dropping transaction in the archived WAL, a restore that
# includes the drop (wrong), a restore that stops just before it and pauses,
# checking and promoting, the new timeline and its history file, and moving
# the recovered table back to the live server.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/defter/data > /dev/null 2>&1
#? Arşiv ve yedek dizinlerini oluşturur.
mkdir /srv/arsiv /srv/yedek
#? CONF satırına kadar olan ayarları postgresql.conf'un sonuna ekler: log önekini kapatır, WAL arşivlemeyi açar ve archive_command'ı verir. %p arşivlenecek WAL dosyasının yolu, %f adıdır; test ! -f aynı adda bir dosyanın üzerine yazılmasını önler.
cat >> /srv/defter/data/postgresql.conf <<'CONF'
log_line_prefix = ''
archive_mode = on
archive_command = 'test ! -f /srv/arsiv/%f && cp %p /srv/arsiv/%f'
CONF
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/defter/data -l /srv/defter/sunucu.log start > /dev/null
#? defter veritabanını oluşturur.
psql -q -c "CREATE DATABASE defter"
#? faturalar ve tahsilatlar tablolarını oluşturur ve 100 fatura ekler.
psql -d defter -q <<'SQL'
CREATE TABLE faturalar (no int PRIMARY KEY, musteri text, tutar numeric);
CREATE TABLE tahsilatlar (fatura_no int, tutar numeric);
INSERT INTO faturalar SELECT g, 'müşteri ' || g, 1000 + g FROM generate_series(1, 100) g;
SQL
#? Gece yedeğini alır.
pg_basebackup -D /srv/yedek/gece -c fast
#? Fatura sayısını gösterir.
psql -d defter -c "SELECT count(*) AS fatura FROM faturalar"

# @example gun
#? Gün içinde 50 fatura daha ekler.
psql -d defter -q -c "INSERT INTO faturalar SELECT g, 'müşteri ' || g, 1000 + g FROM generate_series(101, 150) g"
#? Fatura sayısını gösterir.
psql -d defter -c "SELECT count(*) AS fatura FROM faturalar"
#? Kaza: faturalar tablosunu siler.
psql -d defter -c "DROP TABLE faturalar"
#? Kazadan sonra bir tahsilat kaydı ekler.
psql -d defter -q -c "INSERT INTO tahsilatlar VALUES (42, 1042)"
#? pg_switch_wal() sunucuyu yeni bir WAL dosyasına geçirir; dolan dosya arşivlenmeye hazır olur.
psql -q -c "SELECT pg_switch_wal()" > /dev/null
#? archive_status'ta .ready dosyası kalmayana, yani bütün WAL dosyaları arşivlenene kadar bekler.
until [ -z "$(ls /srv/defter/data/pg_wal/archive_status | grep ready)" ]; do sleep 0.2; done
#? Arşiv dizinini listeler.
ls /srv/arsiv

# @example bul
# Kaza hangi işlemde oldu? Arşivdeki WAL'ı okuyarak bulunur.
#? pg_waldump ile arşivdeki her WAL dosyasını okur, dosya silen (rels:) COMMIT kayıtlarını bulur ve işlem numarasını (tx) ve WAL konumunu (lsn) gösterir.
for f in /srv/arsiv/0000*; do pg_waldump "$f" 2>/dev/null; done \
  | grep 'desc: COMMIT.*rels:' \
  | sed -E 's/.*tx: +([0-9]+), lsn: ([^,]+),.*/tx=\1  lsn=\2/'

# @example dahil error
#? Arşivdeki WAL dosyalarında tablo silen işlemin numarasını bulur ve xid değişkenine saklar.
xid=$(for f in /srv/arsiv/0000*; do pg_waldump "$f" 2>/dev/null; done | grep 'desc: COMMIT.*rels:' | sed -E 's/.*tx: +([0-9]+),.*/\1/')
#? Gece yedeğini /srv/geri1'e kopyalar.
cp -r /srv/yedek/gece /srv/geri1
#? Kopyanın postgresql.conf'una geri yükleme ayarlarını ekler: port 5433, arşivleme kapalı, WAL dosyalarının arşivden alınacağı restore_command ve kurtarmanın duracağı işlem (recovery_target_xid). CONF tırnaksız olduğu için $xid değişkeninin değeri yazılır.
cat >> /srv/geri1/postgresql.conf <<CONF
port = 5433
archive_mode = off
restore_command = 'cp /srv/arsiv/%f %p'
recovery_target_xid = '$xid'
CONF
#? recovery.signal dosyası, sunucunun açılışta arşivden geri yükleme (recovery) yapmasını söyler.
touch /srv/geri1/recovery.signal
#? Kopyayı başlatır; sunucu arşivdeki WAL'ı hedef işleme kadar uygular.
pg_ctl -D /srv/geri1 -l /srv/geri1.log start -w > /dev/null
#? Logda kurtarmanın nerede durduğunu gösterir; recovery_target_inclusive varsayılan olarak açık olduğu için hedef işlem de uygulanmıştır.
grep 'recovery stopping' /srv/geri1.log | sed 's/, time .*//'
#? faturalar'ı okumayı dener; tabloyu silen işlem uygulandığı için tablo yok.
psql -p 5433 -d defter -c "SELECT count(*) FROM faturalar"
#? Bir önceki komutun çıkış kodunu status değişkenine saklar.
status=$?
#? Kopyayı durdurur.
pg_ctl -D /srv/geri1 stop -m fast > /dev/null
#? Kutuyu saklanan çıkış koduyla bitirir; böylece kutunun sonucu asıl denenen komutun sonucudur.
exit $status

# @example geri-yukle
#? Arşivdeki WAL dosyalarında tablo silen işlemin numarasını bulur ve xid değişkenine saklar.
xid=$(for f in /srv/arsiv/0000*; do pg_waldump "$f" 2>/dev/null; done | grep 'desc: COMMIT.*rels:' | sed -E 's/.*tx: +([0-9]+),.*/\1/')
#? Gece yedeğini /srv/geri2'ye kopyalar.
cp -r /srv/yedek/gece /srv/geri2
#? Kopyanın postgresql.conf'una geri yükleme ayarlarını ekler: port 5434, arşivleme kapalı, WAL dosyalarının arşivden alınacağı restore_command ve kurtarmanın duracağı işlem (recovery_target_xid) ve recovery_target_inclusive = off: kurtarma hedef işlemden hemen önce durur. CONF tırnaksız olduğu için $xid değişkeninin değeri yazılır.
cat >> /srv/geri2/postgresql.conf <<CONF
port = 5434
archive_mode = off
restore_command = 'cp /srv/arsiv/%f %p'
recovery_target_xid = '$xid'
recovery_target_inclusive = off
CONF
#? recovery.signal dosyası, sunucunun açılışta arşivden geri yükleme (recovery) yapmasını söyler.
touch /srv/geri2/recovery.signal
#? Kopyayı başlatır.
pg_ctl -D /srv/geri2 -l /srv/geri2.log start -w > /dev/null
#? Logda kurtarmanın başladığı, durduğu ve beklemeye geçtiği satırları gösterir.
grep -E 'starting point-in-time|recovery stopping|pausing|pg_wal_replay_resume' /srv/geri2.log | sed 's/, time .*//'
#? Sunucunun hâlâ kurtarma modunda olup olmadığını ve tahsilat sayısını gösterir; kazadan sonraki tahsilat uygulanmamıştır.
psql -p 5434 -d defter -c "SELECT pg_is_in_recovery(), (SELECT count(*) FROM tahsilatlar) AS tahsilat"

# @example kilit error
#? faturalar üzerindeki kilitleri gösterir; kurtarma tablo silme işleminden önce durduğu için o işlemin kilidi hâlâ tutuluyor.
psql -p 5434 -d defter -c "SELECT locktype, mode, granted FROM pg_locks WHERE relation = 'faturalar'::regclass"
#? lock_timeout'u 2 saniye yapıp faturalar'ı okumayı dener; kilit yüzünden zaman aşımına uğrar.
psql -p 5434 -d defter -c "SET lock_timeout = '2s'" -c "SELECT count(*) FROM faturalar"

# @example promote
#? pg_wal_replay_resume() ile kurtarmayı bitirir; sunucu normal moda geçer (promote).
psql -p 5434 -q -c "SELECT pg_wal_replay_resume()" > /dev/null
#? Sunucu kurtarma modundan çıkana kadar bekler.
until [ "$(psql -p 5434 -Atc 'SELECT pg_is_in_recovery()')" = "f" ]; do sleep 0.2; done
#? Logda yeni zaman çizgisinin (timeline) seçildiğini ve sunucunun bağlantı kabul etmeye hazır olduğunu gösteren satırları bulur.
grep -E 'selected new timeline|archive recovery complete|ready to accept connections' /srv/geri2.log
#? Fatura ve tahsilat sayısını gösterir; faturalar geri gelmiştir, kazadan sonraki tahsilat yoktur.
psql -p 5434 -d defter -c "SELECT pg_is_in_recovery(), (SELECT count(*) FROM faturalar) AS fatura, (SELECT count(*) FROM tahsilatlar) AS tahsilat"

# @example timeline
#? pg_wal dizinindeki dosyaları listeler; yeni zaman çizgisinin dosyaları 00000002 ile başlar.
ls /srv/geri2/pg_wal | grep -v -E 'archive_status|summaries'
#? 00000002.history dosyasını gösterir: yeni zaman çizgisinin eskisinden hangi noktada ayrıldığını yazar.
cat /srv/geri2/pg_wal/00000002.history
#? pg_controldata ile son checkpoint'in zaman çizgisini gösterir.
pg_controldata /srv/geri2 | grep "Latest checkpoint's TimeLineID"

# @example tasi
# Kurtarılan tabloyu asıl sunucuya taşımak.
#? Kurtarılan sunucudan faturalar tablosunu yedekler ve çıktıyı doğrudan asıl sunucudaki psql'e verir.
pg_dump -p 5434 -d defter -t faturalar | psql -q -d defter > /dev/null
#? Asıl sunucuda fatura ve tahsilat sayısını gösterir; faturalar geri gelmiş, tahsilat da yerinde kalmıştır.
psql -d defter -c "SELECT (SELECT count(*) FROM faturalar) AS fatura, (SELECT count(*) FROM tahsilatlar) AS tahsilat"
