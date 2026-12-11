# pg_receivewal: streaming WAL to another directory in real time.
# Cüzdan: payments must not lose a second. A slot, streaming until an LSN
# (--endpos), the unfinished segment, compression, and what a forgotten slot
# keeps on the server.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/cuzdan/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log -w start > /dev/null
createdb odeme
psql -q -d odeme -c "CREATE TABLE islemler (id int, tutar numeric)"
mkdir /srv/cuzdan/wal

# @example slot
#? Fiziksel bir replikasyon slotu oluşturur ve çıkar.
pg_receivewal --create-slot -S wal_arsiv
psql -c "SELECT slot_name, slot_type, active FROM pg_replication_slots"

# @example akis
#? pg_receivewal'ı slotla arka planda başlatır.
pg_receivewal -D /srv/cuzdan/wal -S wal_arsiv &
PID=$!
sleep 1
#? Yazma yapar, yeni bir WAL dosyasına geçer ve bir satır daha ekler.
psql -q -d odeme -c "INSERT INTO islemler SELECT i, i * 10 FROM generate_series(1, 50000) i"
psql -At -c "SELECT pg_switch_wal()" > /dev/null
psql -q -d odeme -c "INSERT INTO islemler VALUES (50001, 5)"
sleep 1
#? pg_receivewal'ı SIGINT ile durdurur.
kill -INT $PID
wait $PID
echo "çıkış kodu: $?"
ls /srv/cuzdan/wal

# @example endpos
#? Bir satır daha ekler ve o anki LSN'i hedef olarak alır.
psql -q -d odeme -c "INSERT INTO islemler VALUES (50002, 7)"
HEDEF=$(psql -At -c "SELECT pg_current_wal_lsn()")
#? -E ile bu LSN'e ulaşınca kendiliğinden çıkar.
pg_receivewal -D /srv/cuzdan/wal -S wal_arsiv -E "$HEDEF"
echo "çıkış kodu: $?"

# @example slot-durum
#? Slot, alınan konumu sunucuya bildirdi; restart_lsn ilerledi ve slot artık kimse bağlı değilken WAL tutuyor.
psql -c "SELECT slot_name, active, restart_lsn IS NOT NULL AS konum_var, wal_status FROM pg_replication_slots"

# @example sikistirma
#? Yeni bir dizine, lz4 ile sıkıştırarak, kısa bir süre WAL alır; sonra pg_receivewal'ı durdurur.
mkdir /srv/cuzdan/wal-lz4
pg_receivewal -D /srv/cuzdan/wal-lz4 -Z lz4 &
PID=$!
sleep 2
psql -q -d odeme -c "INSERT INTO islemler VALUES (0, 1)"
sleep 1
kill -INT $PID
wait $PID
echo "çıkış kodu: $?"
ls /srv/cuzdan/wal-lz4 | sed -E 's/^[0-9A-F]{24}/SEGMENT/'

# @example unutulan
#? Slotu kullanan kimse yokken 5 WAL dosyası daha üretir.
for i in 1 2 3 4 5; do psql -q -d odeme -c "INSERT INTO islemler SELECT i, 1 FROM generate_series(1, 20000) i" -c "SELECT pg_switch_wal()" > /dev/null; done
#? Slotun tuttuğu WAL miktarı.
psql -At -c "SELECT 'tutulan WAL dosyası: ' || ((pg_current_wal_lsn() - restart_lsn) / (16 * 1024 * 1024))::int FROM pg_replication_slots WHERE slot_name = 'wal_arsiv'"
#? Artık gerekmeyen slotu siler.
pg_receivewal --drop-slot -S wal_arsiv
psql -At -c "SELECT count(*) FROM pg_replication_slots"
