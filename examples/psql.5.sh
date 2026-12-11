# psql 5: variables and SQL interpolation. Berber: appointments.
# \set and -v, :name vs :'name' vs :"name", the injection risk of plain :name,
# \gset, status variables (ROW_COUNT, ERROR, SQLSTATE), \if and \gexec.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/berber/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/berber/data -l /srv/berber/sunucu.log -w start > /dev/null
#? berber veritabanını oluşturur.
createdb berber
#? SQL satırına kadar olan komutları berber veritabanında çalıştırır.
psql -q -d berber -v ON_ERROR_STOP=1 <<'SQL'
CREATE TABLE randevular (id int PRIMARY KEY, musteri text, hizmet text, ucret int);
INSERT INTO randevular VALUES (1, 'Can', 'saç', 300), (2, 'Ali', 'sakal', 150), (3, 'Can', 'sakal', 150), (4, 'Efe', 'saç', 300);
CREATE TABLE "Kasa Defteri" (gun date, toplam int);
SQL

# @example set
#? P satırına kadar olan psql komutlarını çalıştırır.
psql -d berber <<'P'
\set musteri Can
\set selam 'Merhaba, ' :musteri '!'
\echo :selam
\echo veritabanı: :DBNAME, kullanıcı: :USER, sunucu sürümü: :SERVER_VERSION_NUM
P

# @example tirnak
#? Değişkeni -v ile verir ve üç biçimde kullanır: :'..' metin olarak, :".." ad olarak.
psql -d berber -v musteri=Can -v tablo='Kasa Defteri' <<'P'
SELECT id, hizmet FROM randevular WHERE musteri = :'musteri' ORDER BY id;
SELECT count(*) AS kayit FROM :"tablo";
P

# @example tirnaksiz
#? Tırnaksız :musteri, değeri SQL metnine olduğu gibi yapıştırır.
psql -d berber -v musteri=Can <<'P'
SELECT id FROM randevular WHERE musteri = :musteri;
P

# @example enjeksiyon
#? Dışarıdan gelen kötü niyetli bir değer: önce tırnaksız, sonra :'..' ile.
psql -d berber -v "musteri='x' OR true" <<'P'
SELECT count(*) AS tirnaksiz FROM randevular WHERE musteri = :musteri;
SELECT count(*) AS tirnakli FROM randevular WHERE musteri = :'musteri';
P

# @example gset
#? Sorgunun tek satırlık sonucunu kolon adlarıyla psql değişkenlerine yazar.
psql -d berber <<'P'
SELECT count(*) AS adet, sum(ucret) AS ciro FROM randevular WHERE hizmet = 'saç' \gset sac_
\echo saç: :sac_adet randevu, :sac_ciro TL
UPDATE randevular SET ucret = ucret + 50 WHERE hizmet = 'sakal';
\echo güncellenen satır: :ROW_COUNT
SELECT 1/0;
\echo hata: :ERROR, kod: :SQLSTATE
P

# @example if
#? Sorgunun sonucuna göre farklı komutlar çalıştırır.
psql -d berber <<'P'
SELECT count(*) > 3 AS kalabalik FROM randevular \gset
\if :kalabalik
  \echo Bugün kalabalık: ikinci koltuk açılıyor.
\else
  \echo Bugün sakin.
\endif
\if :{?olmayan_degisken}
  \echo tanımlı
\else
  \echo olmayan_degisken tanımlı değil
\endif
P

# @example gexec
#? Sorgunun ürettiği her metni ayrı bir SQL komutu olarak çalıştırır.
psql -d berber <<'P'
SELECT format('CREATE INDEX ON randevular (%I)', kolon)
FROM unnest(ARRAY['musteri', 'hizmet']) AS kolon \gexec
\di
P
