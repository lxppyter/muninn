# psql 6: scripting. Kitapçı: a nightly price-update script.
# Without ON_ERROR_STOP the script keeps going; with it psql stops and exits 3;
# -1 makes the whole file one transaction; -f gives line numbers; \ir; \if on the
# server version; AUTOCOMMIT off and ON_ERROR_ROLLBACK.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/kitap/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/kitap/data -l /srv/kitap/sunucu.log -w start > /dev/null
#? kitap veritabanını oluşturur.
createdb kitap
#? Tabloyu oluşturur.
psql -q -d kitap -c "CREATE TABLE kitaplar (id int PRIMARY KEY, baslik text, fiyat numeric(8,2) CHECK (fiyat > 0))" -c "INSERT INTO kitaplar VALUES (1, 'Tutunamayanlar', 450), (2, 'İnce Memed', 320), (3, 'Saatleri Ayarlama Enstitüsü', 380)"
#? Üç adımlı bir zam betiği yazar; ikinci adım CHECK kısıtlamasını ihlal eder.
cat > /srv/kitap/zam.sql <<'SQL'
UPDATE kitaplar SET fiyat = fiyat * 1.10 WHERE id = 1;
UPDATE kitaplar SET fiyat = -1 WHERE id = 2;
UPDATE kitaplar SET fiyat = fiyat * 1.10 WHERE id = 3;
SQL
#? Fiyatları başa döndüren küçük bir betik.
cat > /srv/kitap/sifirla.sql <<'SQL'
UPDATE kitaplar SET fiyat = CASE id WHEN 1 THEN 450 WHEN 2 THEN 320 ELSE 380 END;
SQL

# @example devam
#? Betiği varsayılan ayarlarla çalıştırır.
psql -X -d kitap -f /srv/kitap/zam.sql
#? psql'in çıkış kodunu yazar.
echo "çıkış kodu: $?"
#? Fiyatları gösterir.
psql -X -d kitap -At -c "SELECT id, fiyat FROM kitaplar ORDER BY id"

# @example dur
#? Fiyatları başa döndürür; sessiz.
psql -X -q -d kitap -f /srv/kitap/sifirla.sql
#? Aynı betiği ON_ERROR_STOP ile çalıştırır.
psql -X -d kitap -v ON_ERROR_STOP=1 -f /srv/kitap/zam.sql
#? psql'in çıkış kodunu yazar.
echo "çıkış kodu: $?"
#? Fiyatları gösterir.
psql -X -d kitap -At -c "SELECT id, fiyat FROM kitaplar ORDER BY id"

# @example tek-islem
#? Fiyatları başa döndürür; sessiz.
psql -X -q -d kitap -f /srv/kitap/sifirla.sql
#? Betiği tek bir işlem olarak ve ON_ERROR_STOP ile çalıştırır.
psql -X -d kitap -1 -v ON_ERROR_STOP=1 -f /srv/kitap/zam.sql
#? psql'in çıkış kodunu yazar.
echo "çıkış kodu: $?"
#? Fiyatları gösterir.
psql -X -d kitap -At -c "SELECT id, fiyat FROM kitaplar ORDER BY id"

# @example tek-islem-durmadan
#? Fiyatları başa döndürür; sessiz.
psql -X -q -d kitap -f /srv/kitap/sifirla.sql
#? Betiği -1 ile ama ON_ERROR_STOP olmadan çalıştırır.
psql -X -d kitap -1 -f /srv/kitap/zam.sql
#? psql'in çıkış kodunu yazar.
echo "çıkış kodu: $?"
#? Fiyatları gösterir.
psql -X -d kitap -At -c "SELECT id, fiyat FROM kitaplar ORDER BY id"

# @example yonlendirme error
#? Aynı betiği -f yerine kabuk yönlendirmesiyle verir; hata mesajındaki farka bak.
psql -X -d kitap -v ON_ERROR_STOP=1 < /srv/kitap/zam.sql

# @example ir
#? Ana betik ve onun dizinindeki bir alt betik yazar.
mkdir -p /srv/kitap/betikler
cat > /srv/kitap/betikler/ana.sql <<'SQL'
\echo ana betik başladı
\ir rapor.sql
\echo ana betik bitti
SQL
cat > /srv/kitap/betikler/rapor.sql <<'SQL'
SELECT count(*) AS kitap, round(avg(fiyat)) AS ortalama FROM kitaplar;
SQL
#? Ana betiği başka bir dizinden çalıştırır: \ir alt betiği ana betiğin dizininde arar.
cd /tmp && psql -X -d kitap -f /srv/kitap/betikler/ana.sql

# @example surum
#? Sunucu sürümüne göre farklı komut çalıştıran bir betik.
psql -X -d kitap <<'P'
SELECT :SERVER_VERSION_NUM >= 190000 AS yeni_surum \gset
\if :yeni_surum
  \echo PostgreSQL 19 veya üstü: :SERVER_VERSION_NAME
\else
  \echo eski bir sunucu
\endif
P

# @example autocommit
#? AUTOCOMMIT kapalı bir oturumda güncelleme yapar ve COMMIT etmeden çıkar.
psql -X -d kitap <<'P'
\set AUTOCOMMIT off
UPDATE kitaplar SET fiyat = 999 WHERE id = 1;
SELECT fiyat FROM kitaplar WHERE id = 1;
P
#? Yeni bir oturumda aynı satıra bakar.
psql -X -d kitap -At -c "SELECT fiyat FROM kitaplar WHERE id = 1"

# @example on-error-rollback
#? Açık bir işlemde bir komut hata verir; ON_ERROR_ROLLBACK on ile işlem devam eder.
psql -X -d kitap <<'P'
\set ON_ERROR_ROLLBACK on
BEGIN;
UPDATE kitaplar SET fiyat = 500 WHERE id = 1;
UPDATE kitaplar SET fiyat = -5 WHERE id = 2;
UPDATE kitaplar SET fiyat = 400 WHERE id = 3;
COMMIT;
SELECT id, fiyat FROM kitaplar ORDER BY id;
P
