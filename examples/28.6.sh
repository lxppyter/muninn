# 28.6 WAL Internals: decoding a segment file name, a raw pg_waldump record,
# pg_waldump --stats showing full-page images after a checkpoint,
# pg_controldata's checkpoint and REDO locations, and a cluster that cannot
# start after its pg_wal files were deleted by hand.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; checksum'lar varsayılan olarak açıktır ve yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kargo/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kargo/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start > /dev/null
#? kargo veritabanını oluşturur.
psql -q -c "CREATE DATABASE kargo"
#? gonderiler tablosunu oluşturur ve 10.000 satır ekler.
psql -d kargo -q <<'SQL'
CREATE TABLE gonderiler (takip_no int PRIMARY KEY, durum text);
INSERT INTO gonderiler SELECT g, 'yolda' FROM generate_series(1, 10000) g;
SQL
#? Bir WAL dosyasının boyutunu (wal_segment_size) gösterir.
psql -c "SHOW wal_segment_size"

# @example dosya-adi
#? Şu anki WAL konumunu (LSN), bu konumun hangi WAL dosyasında olduğunu ve dosyanın kaçıncı baytında olduğunu gösterir.
psql -d kargo <<'SQL'
SELECT pg_current_wal_lsn() AS lsn,
       pg_walfile_name(pg_current_wal_lsn()) AS dosya,
       (pg_walfile_name_offset(pg_current_wal_lsn())).file_offset AS dosyadaki_yer;
SQL

# @example ham
#? Bir psql oturumunda WAL konumunu okur, bir gönderi ekler ve konumu yeniden okur. İki konum aralik dosyasına yazılır.
psql -d kargo -Atq <<'SQL' > /srv/kargo/aralik
SELECT pg_current_wal_lsn();
INSERT INTO gonderiler VALUES (10001, 'şubede');
SELECT pg_current_wal_lsn();
SQL
#? pg_waldump ile pg_wal dizinindeki WAL'ı, aralik dosyasındaki iki konum (-s başlangıç, -e bitiş) arasında okur ve kayıtları ham hâliyle gösterir; grep işlemsiz kayıtları ve COMMIT kaydını atar.
pg_waldump -p /srv/kargo/data/pg_wal -s $(sed -n 1p /srv/kargo/aralik) -e $(sed -n 2p /srv/kargo/aralik) 2>/dev/null \
  | grep -v 'tx: *0,' | grep -v 'desc: COMMIT'

# @example istatistik
#? Bir psql oturumunda WAL konumunu okur, önce CHECKPOINT yapar, 5.000 satırı günceller ve konumu yeniden okur. İki konum aralik dosyasına yazılır.
psql -d kargo -Atq <<'SQL' > /srv/kargo/aralik
CHECKPOINT;
SELECT pg_current_wal_lsn();
UPDATE gonderiler SET durum = 'teslim edildi' WHERE takip_no <= 5000;
SELECT pg_current_wal_lsn();
SQL
#? pg_waldump ile pg_wal dizinindeki WAL'ı, aralik dosyasındaki iki konum (-s başlangıç, -e bitiş) arasında okur; --stats=record kayıtları tek tek değil, türlerine göre sayı ve boyut olarak özetler. awk sayısı 0 olan satırları atar.
pg_waldump --stats=record -p /srv/kargo/data/pg_wal -s $(sed -n 1p /srv/kargo/aralik) -e $(sed -n 2p /srv/kargo/aralik) 2>/dev/null \
  | awk '$2 != "0"'

# @example kontrol
#? CHECKPOINT çalıştırır.
psql -q -c "CHECKPOINT"
#? pg_controldata ile kontrol dosyasındaki kümenin durumunu, zaman çizgisini, son checkpoint'in konumunu ve kurtarmanın başlayacağı REDO konumunu gösterir.
pg_controldata /srv/kargo/data | grep -E "cluster state|TimeLineID|Latest checkpoint location|REDO location|REDO WAL file"

# @example silinen error
#? Sunucuyu durdurur.
pg_ctl -D /srv/kargo/data stop > /dev/null
#? pg_wal dizinindeki bütün WAL dosyalarını siler. Bunu gerçek bir sunucuda asla yapma.
rm /srv/kargo/data/pg_wal/0000*
#? Sunucuyu başlatmayı dener; son checkpoint kaydı WAL'da bulunamadığı için açılamaz.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start -w > /dev/null
#? Bir önceki komutun çıkış kodunu status değişkenine saklar.
status=$?
#? Sunucu logunda açılışı durduran satırı gösterir.
grep -E "PANIC|could not locate" /srv/kargo/sunucu.log
#? Kutuyu saklanan çıkış koduyla bitirir; böylece kutunun sonucu asıl denenen komutun sonucudur.
exit $status
