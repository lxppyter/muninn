# pg_amcheck: running amcheck's corruption checks from the shell.
# Lokanta: an orders table. A healthy check, what it runs (-e), a logically
# corrupt expression index (a function wrongly marked IMMUTABLE) that only
# --heapallindexed finds, and a heap page damaged on disk.
# The cluster is created without data checksums so that the damaged page is
# found by amcheck itself, not by the checksum check on read.

# @example kur
#? Checksum'sız yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb --no-data-checksums -D /srv/lokanta/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/lokanta/data -l /srv/lokanta/sunucu.log -w start > /dev/null
#? siparis veritabanını ve tablosunu oluşturur.
createdb siparis
psql -q -d siparis -c "CREATE TABLE siparisler (id int PRIMARY KEY, masa int, tutar numeric)" -c "CREATE INDEX siparisler_masa_idx ON siparisler (masa)" -c "INSERT INTO siparisler SELECT i, i % 40, i * 1.5 FROM generate_series(1, 2000) i"

# @example eklenti-yok error
#? amcheck eklentisi kurulu değilken.
pg_amcheck -d siparis

# @example saglam
#? --install-missing eksik eklentiyi kurar; sağlam bir veritabanında pg_amcheck hiçbir şey yazmaz.
pg_amcheck --install-missing -d siparis
echo "çıkış kodu: $?"

# @example echo
#? -e gönderilen sorguları gösterir; grep hangi kontrol fonksiyonunun kaç kez çağrıldığını sayar. Sistem katalogları da kontrol ediliyor.
echo "bütün veritabanı:"
pg_amcheck -e -d siparis | grep -oE '(verify_heapam|bt_index_check|bt_index_parent_check)\(' | sort | uniq -c
#? Yalnızca public şeması.
echo "yalnızca public:"
pg_amcheck -e -d siparis -s public | grep -oE '(verify_heapam|bt_index_check|bt_index_parent_check)\(' | sort | uniq -c

# @example yalanci
#? KDV oranını bir tablodan okuyan ama IMMUTABLE diye işaretlenmiş bir fonksiyon ve onun üzerinde bir ifade indeksi.
psql -q -d siparis <<'SQL'
CREATE TABLE kdv (oran int);
INSERT INTO kdv VALUES (10);
CREATE FUNCTION kdvli(numeric) RETURNS numeric IMMUTABLE LANGUAGE sql
  AS 'SELECT $1 * (100 + (SELECT oran FROM public.kdv)) / 100';
CREATE INDEX siparisler_kdvli_idx ON siparisler (kdvli(tutar));
UPDATE kdv SET oran = 20;
SQL
#? Aynı sorgu, önce indeksle, sonra indeks kapalıyken.
psql -d siparis -At -c "SELECT 'indeksle: ' || count(*) FROM siparisler WHERE kdvli(tutar) = 18"
psql -q -d siparis -At -c "SET enable_indexscan = off" -c "SET enable_bitmapscan = off" -c "SELECT 'indekssiz: ' || count(*) FROM siparisler WHERE kdvli(tutar) = 18"

# @example yalanci-kontrol error
#? Varsayılan kontrol hiçbir şey bulmaz.
pg_amcheck -d siparis -s public
echo "çıkış kodu: $?"
#? --heapallindexed her tablo satırının indekste olup olmadığını da kontrol eder.
pg_amcheck -d siparis -s public --heapallindexed

# @example bozuk-sayfa
#? Tablo dosyasının yolunu bulur.
DOSYA=$(psql -At -d siparis -c "SELECT pg_relation_filepath('siparisler')")
#? Sunucuyu durdurur ve tablonun 2. sayfasının satır işaretçilerinin üzerine 32 bayt çöp yazar; disk bozulmasının benzeri.
pg_ctl -D /srv/lokanta/data -w stop > /dev/null
printf 'BOZUKBOZUKBOZUKBOZUKBOZUKBOZUKBO' | dd of=/srv/lokanta/data/$DOSYA bs=1 seek=$((8192*2+40)) conv=notrunc 2> /dev/null
pg_ctl -D /srv/lokanta/data -l /srv/lokanta/sunucu.log -w start > /dev/null
#? Yalnızca tabloyu, indeksleri olmadan kontrol eder; ilk dört bulgu.
pg_amcheck -d siparis -t siparisler --no-dependent-indexes > /srv/lokanta/bulgular.txt
echo "çıkış kodu: $?"
head -8 /srv/lokanta/bulgular.txt
echo "toplam bulgu: $(grep -c "^heap table" /srv/lokanta/bulgular.txt)"
