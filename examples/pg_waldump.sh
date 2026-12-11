# pg_waldump: reading what a few statements wrote to WAL.
# Kütüphane: the DBA wants to see what an INSERT and an UPDATE leave behind.

# @example kur
#? Deneme kümesi, bir tablo ve bir CHECKPOINT. Başlangıç LSN'i bir dosyaya yazılır.
initdb -D /srv/kutuphane/data > /dev/null 2>&1
pg_ctl -D /srv/kutuphane/data -l /srv/kutuphane/sunucu.log -w start > /dev/null
psql -qc "CREATE TABLE kitap (id int PRIMARY KEY, ad text)" -c "CHECKPOINT"
psql -Atc "SELECT pg_current_wal_lsn()" > /srv/kutuphane/bas.lsn
#? İki satır ekler, birini günceller; bitiş LSN'i ve tablonun dosya yolu.
psql -qc "INSERT INTO kitap VALUES (1, 'Saatleri Ayarlama Enstitüsü'), (2, 'Tutunamayanlar')"
psql -qc "UPDATE kitap SET ad = 'Huzur' WHERE id = 2"
psql -Atc "SELECT pg_current_wal_lsn()" > /srv/kutuphane/bit.lsn
psql -Atc "SELECT 'kitap: ' || pg_relation_filepath('kitap') || ', indeks: ' || pg_relation_filepath('kitap_pkey')"
psql -Atc "SELECT spcname || ': ' || oid FROM pg_tablespace WHERE spcname = 'pg_default'"
psql -Atc "SELECT datname || ': ' || oid FROM pg_database WHERE datname = 'postgres'"

# @example tablo
#? Yalnızca kitap tablosunu değiştiren kayıtlar: -R tablespace/veritabanı/relfilenode.
pg_waldump -p /srv/kutuphane/data/pg_wal -s $(cat /srv/kutuphane/bas.lsn) -e $(cat /srv/kutuphane/bit.lsn) -R 1663/5/16384 \
  | sed -E 's/len \(rec\/tot\): +[0-9]+\/ +[0-9]+, //; s/lsn: [0-9A-F]+\/[0-9A-F]+, prev [0-9A-F]+\/[0-9A-F]+, //'

# @example islem
#? Yalnızca UPDATE'in işlemi: -x ile işlem numarası. COMMIT kaydı zamanı da taşır.
pg_waldump -p /srv/kutuphane/data/pg_wal -s $(cat /srv/kutuphane/bas.lsn) -e $(cat /srv/kutuphane/bit.lsn) -x 664 \
  | sed -E 's/len \(rec\/tot\): +[0-9]+\/ +[0-9]+, //; s/lsn: [0-9A-F]+\/[0-9A-F]+, prev [0-9A-F]+\/[0-9A-F]+, //; s/COMMIT [0-9-]+ [0-9:.]+ UTC/COMMIT <zaman>/'

# @example fpw
#? CHECKPOINT'ten sonra sayfaya ilk dokunuş: kayıt sayfanın tamamını (full page image) taşır.
psql -qc "CHECKPOINT"
psql -Atc "SELECT pg_current_wal_lsn()" > /srv/kutuphane/bas2.lsn
psql -qc "UPDATE kitap SET ad = 'Kürk Mantolu Madonna' WHERE id = 1"
psql -Atc "SELECT pg_current_wal_lsn()" > /srv/kutuphane/bit2.lsn
#? -w: yalnızca tam sayfa görüntüsü içeren kayıtlar; -b: yedek blok ayrıntıları.
pg_waldump -p /srv/kutuphane/data/pg_wal -s $(cat /srv/kutuphane/bas2.lsn) -e $(cat /srv/kutuphane/bit2.lsn) -R 1663/5/16384 -w -b \
  | sed -E 's/lsn: [0-9A-F]+\/[0-9A-F]+, prev [0-9A-F]+\/[0-9A-F]+, //'

# @example istatistik
#? Aynı aralığın özeti: -z, kayıt sayısı ve boyutu, tam sayfa görüntülerinin boyutu.
pg_waldump -p /srv/kutuphane/data/pg_wal -s $(cat /srv/kutuphane/bas2.lsn) -e $(cat /srv/kutuphane/bit2.lsn) -R 1663/5/16384 -z \
  | grep -E "^(Type|Heap |Total)"
