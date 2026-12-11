# pg_createsubscriber: turning a physical standby into a logical subscriber.
# Otopark: a parking company moves reporting to its own server without copying the data again.

# @example kur
#? Birincil (5433) ve ondan kurulan fiziksel bekleme sunucusu (5434).
initdb -D /srv/otopark/birincil > /dev/null 2>&1
sed -i "1i host replication all 127.0.0.1/32 trust" /srv/otopark/birincil/pg_hba.conf
cat >> /srv/otopark/birincil/postgresql.conf <<'CONF'
log_line_prefix = ''
wal_level = logical
max_slot_wal_keep_size = -1
CONF
pg_ctl -D /srv/otopark/birincil -l /srv/otopark/birincil.log -o "-p 5433" -w start > /dev/null
psql -p 5433 -qc "CREATE TABLE giris (id int PRIMARY KEY, plaka text)" -c "INSERT INTO giris SELECT g, '34 ABC ' || g FROM generate_series(1, 5000) g"
pg_basebackup -h 127.0.0.1 -p 5433 -D /srv/otopark/rapor -R
pg_ctl -D /srv/otopark/rapor -l /srv/otopark/rapor.log -o "-p 5434" -w start > /dev/null
sleep 1
psql -p 5434 -Atc "SELECT 'rapor: ' || count(*) || ' giriş, kurtarmada: ' || pg_is_in_recovery() FROM giris"

# @example calisirken error
#? Hedef çalışırken başlamaz.
cd /srv/otopark
pg_createsubscriber -D /srv/otopark/rapor -d postgres -P "host=127.0.0.1 port=5433 dbname=postgres"

# @example donustur
#? Hedefi durdurur ve dönüştürür; -l sunucunun log'larını bir dizine yazar.
pg_ctl -D /srv/otopark/rapor -w stop > /dev/null
cd /srv/otopark
pg_createsubscriber -D /srv/otopark/rapor -d postgres -P "host=127.0.0.1 port=5433 dbname=postgres" -l /srv/otopark/cslog
echo "çıkış kodu: $?"

# @example sonra
#? Hedefi yeniden başlatır: artık bekleme sunucusu değil, bir abone.
pg_ctl -D /srv/otopark/rapor -l /srv/otopark/rapor.log -o "-p 5434" -w start > /dev/null
psql -p 5434 -Atc "SELECT 'kurtarmada: ' || pg_is_in_recovery()"
psql -p 5434 -Atc "SELECT 'abonelik: ' || subname || ', etkin: ' || subenabled FROM pg_subscription" | sed -E 's/pg_createsubscriber_[0-9a-f_]+/pg_createsubscriber_<oid>_<rastgele>/g'
psql -p 5433 -Atc "SELECT 'yayın: ' || pubname || ', bütün tablolar: ' || puballtables FROM pg_publication" | sed -E 's/pg_createsubscriber_[0-9a-f_]+/pg_createsubscriber_<oid>_<rastgele>/g'
ls /srv/otopark/rapor | grep pg_createsubscriber
#? Sistem tanımlayıcıları artık farklı.
[ "$(pg_controldata /srv/otopark/birincil | grep 'system identifier')" != "$(pg_controldata /srv/otopark/rapor | grep 'system identifier')" ] && echo "sistem tanımlayıcıları farklı"

# @example akis
#? Birincile yeni bir giriş: mantıksal replikasyonla gelir.
psql -p 5433 -qc "INSERT INTO giris VALUES (5001, '06 XYZ 1')"
sleep 2
psql -p 5434 -Atc "SELECT 'rapor: ' || count(*) || ' giriş' FROM giris"
#? Rapor sunucusu artık yazılabilir: kendi tablosunu açar.
psql -p 5434 -qc "CREATE TABLE rapor_ozet (gun date, adet int)" && echo "rapor_ozet oluşturuldu"

# @example ddl
#? Birincilde şema değişikliği: DDL mantıksal replikasyonla gelmez.
psql -p 5433 -qc "ALTER TABLE giris ADD COLUMN ucret numeric" -c "INSERT INTO giris VALUES (5002, '35 DEF 2', 40)"
sleep 3
psql -p 5434 -Atc "SELECT 'rapor: ' || count(*) || ' giriş' FROM giris"
grep -m1 -oE 'logical replication target relation "[^"]+" is missing replicated column: "[^"]+"' /srv/otopark/rapor.log
#? Aynı değişikliği abonede de yapınca bekleyen satır gelir.
psql -p 5434 -qc "ALTER TABLE giris ADD COLUMN ucret numeric"
sleep 6
psql -p 5434 -Atc "SELECT 'rapor: ' || count(*) || ' giriş' FROM giris"
