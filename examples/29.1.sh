# 29.1 Publication: CREATE PUBLICATION FOR TABLE, \dRp+ and
# pg_publication_tables, replica identity (UPDATE refused on a table without a
# primary key, fixed with REPLICA IDENTITY), a minimal subscriber, effective
# wal_level turning logical when the first logical slot appears (PostgreSQL
# 19), publish = 'insert, update' leaving deletes behind, FOR ALL TABLES EXCEPT.

# @example kur
#? Yayıncı sunucu için yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kitap/merkez > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kitap/merkez/postgresql.conf
#? Yayıncı sunucuyu 5432 portunda başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kitap/merkez -l /srv/kitap/merkez.log start > /dev/null
#? kitapci veritabanını oluşturur.
psql -q -c "CREATE DATABASE kitapci"
#? kitaplar (birincil anahtarlı) ve satislar (birincil anahtarsız) tablolarını oluşturur ve doldurur.
psql -d kitapci -q <<'SQL'
CREATE TABLE kitaplar (isbn text PRIMARY KEY, ad text, fiyat numeric, stok int);
CREATE TABLE satislar (isbn text, adet int, tarih date);
INSERT INTO kitaplar VALUES ('978-1', 'Kürk Mantolu Madonna', 180, 12), ('978-2', 'Tutunamayanlar', 420, 3);
INSERT INTO satislar VALUES ('978-1', 1, '2026-12-01');
SQL
#? Yalnızca kitaplar tablosunu içeren katalog yayınını oluşturur.
psql -d kitapci -c "CREATE PUBLICATION katalog FOR TABLE kitaplar"
#? psql'in \dRp+ meta-komutu yayının ayrıntılarını ve içindeki tabloları gösterir.
psql -d kitapci -c "\dRp+ katalog"

# @example identity error
#? Birincil anahtarı olmayan satislar tablosunu yayına ekler.
psql -d kitapci -c "ALTER PUBLICATION katalog ADD TABLE satislar"
#? satislar'a satır ekler; INSERT için tablonun replica identity'si gerekmez.
psql -d kitapci -c "INSERT INTO satislar VALUES ('978-2', 1, '2026-12-02')"
#? satislar'da güncelleme yapmayı dener; yayın güncellemeleri de gönderdiği için satırı tanımlayan bir replica identity gerekir.
psql -d kitapci -c "UPDATE satislar SET adet = 2 WHERE isbn = '978-1'"

# @example identity-full
#? satislar'ın replica identity'sini FULL yapar: satır, tüm kolonlarıyla tanımlanır.
psql -d kitapci -c "ALTER TABLE satislar REPLICA IDENTITY FULL"
#? Güncellemeyi yeniden dener; artık çalışır.
psql -d kitapci -c "UPDATE satislar SET adet = 2 WHERE isbn = '978-1'"
#? İki tablonun replica identity türünü gösterir: d varsayılan (birincil anahtar), f FULL.
psql -d kitapci -c "SELECT relname, relreplident FROM pg_class WHERE relname IN ('kitaplar', 'satislar') ORDER BY relname"
#? satislar'ı yayından çıkarır.
psql -d kitapci -c "ALTER PUBLICATION katalog DROP TABLE satislar"

# @example abone
#? wal_level ayarını ve sunucunun gerçekte kullandığı effective_wal_level değerini gösterir.
psql -Atc "SELECT 'wal_level: ' || current_setting('wal_level') || ', effective_wal_level: ' || current_setting('effective_wal_level')"
#? Abone sunucu için ikinci bir küme oluşturur.
initdb -D /srv/kitap/web > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kitap/web/postgresql.conf
#? Abone sunucuyu 5433 portunda başlatır; -w açılışı bekler.
pg_ctl -D /srv/kitap/web -o "-p 5433" -l /srv/kitap/web.log start -w > /dev/null
#? Abonede site veritabanını oluşturur.
psql -p 5433 -q -c "CREATE DATABASE site"
#? Abonede aynı yapıda kitaplar tablosunu oluşturur; mantıksal replikasyon tablo yapısını kopyalamaz.
psql -p 5433 -d site -q -c "CREATE TABLE kitaplar (isbn text PRIMARY KEY, ad text, fiyat numeric, stok int)"
#? katalog_abone aboneliğini oluşturur: yayıncıya bağlanır, katalog yayınına abone olur, yayıncıda bir replikasyon slotu açar ve tabloların mevcut verisini kopyalar.
psql -p 5433 -d site -c "CREATE SUBSCRIPTION katalog_abone CONNECTION 'port=5432 dbname=kitapci' PUBLICATION katalog"
#? Abonede iki kitap görünene kadar saniyenin beşte biri aralıklarla bekler.
until [ "$(psql -p 5433 -d site -Atc "SELECT count(*) FROM kitaplar")" = "2" ]; do sleep 0.2; done
#? Abonedeki kitapları gösterir.
psql -p 5433 -d site -c "SELECT * FROM kitaplar ORDER BY isbn"
#? wal_level ayarını ve sunucunun gerçekte kullandığı effective_wal_level değerini gösterir. Mantıksal slot açılınca effective_wal_level logical olur.
psql -Atc "SELECT 'wal_level: ' || current_setting('wal_level') || ', effective_wal_level: ' || current_setting('effective_wal_level')"

# @example publish
#? Yayının yalnızca INSERT ve UPDATE göndermesini sağlar; DELETE gönderilmez.
psql -d kitapci -c "ALTER PUBLICATION katalog SET (publish = 'insert, update')"
#? Yayıncıda bir kitap ekler, birinin stokunu günceller ve birini siler.
psql -d kitapci -c "INSERT INTO kitaplar VALUES ('978-3', 'Saatleri Ayarlama Enstitüsü', 260, 7)" -c "UPDATE kitaplar SET stok = 2 WHERE isbn = '978-2'" -c "DELETE FROM kitaplar WHERE isbn = '978-1'"
#? Yayıncının şu anki WAL konumunu LSN değişkenine saklar.
LSN=$(psql -Atc "SELECT pg_current_wal_lsn()")
#? Abone, katalog_abone slotu üzerinden bu konuma kadar her şeyi onaylayana kadar bekler.
until [ "$(psql -Atc "SELECT confirmed_flush_lsn >= '$LSN' FROM pg_replication_slots WHERE slot_name = 'katalog_abone'")" = "t" ]; do sleep 0.2; done
#? Yayıncıdaki kitapları stoklarıyla tek satırda listeler.
psql -d kitapci -Atc "SELECT 'merkez: ' || string_agg(isbn || ' stok ' || stok, ', ' ORDER BY isbn) FROM kitaplar"
#? Abonedeki kitapları listeler; silinen kitap abonede durmaktadır.
psql -p 5433 -d site -Atc "SELECT 'site:   ' || string_agg(isbn || ' stok ' || stok, ', ' ORDER BY isbn) FROM kitaplar"

# @example hepsi
#? Yayıncıda personel tablosunu oluşturur.
psql -d kitapci -q -c "CREATE TABLE personel (id int PRIMARY KEY, ad text, maas numeric)"
#? Tüm tabloları, personel hariç, içeren yedekleme yayınını oluşturur.
psql -d kitapci -c "CREATE PUBLICATION yedekleme FOR ALL TABLES EXCEPT (TABLE personel)"
#? pg_publication_tables'tan her yayının hangi tabloları içerdiğini gösterir.
psql -d kitapci -c "SELECT pubname, tablename FROM pg_publication_tables ORDER BY pubname, tablename"
