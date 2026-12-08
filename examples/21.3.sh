# 21.3 Role Membership: group roles, GRANT role TO role with the INHERIT, SET
# and ADMIN options, SET ROLE, and attributes that are not inherited.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/saglik/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/saglik/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/saglik/data -l /srv/saglik/sunucu.log start > /dev/null
#? İki tablo oluşturur ve doldurur; giriş yapamayan iki grup rolüne (doktorlar, hemsireler) tablo hakları verir; dr_elif ve hem_can kullanıcılarını oluşturup gruplara üye yapar.
psql -q <<'SQL'
CREATE TABLE hastalar (id int PRIMARY KEY, ad text NOT NULL);
CREATE TABLE receteler (id int PRIMARY KEY, hasta_id int REFERENCES hastalar, ilac text NOT NULL);
INSERT INTO hastalar VALUES (1, 'Ayten Kara'), (2, 'Murat Öz');
INSERT INTO receteler VALUES (1, 1, 'Amoksisilin');
-- Group roles: no login, they only collect privileges.
CREATE ROLE doktorlar NOLOGIN;
CREATE ROLE hemsireler NOLOGIN;
GRANT SELECT ON hastalar TO doktorlar, hemsireler;
GRANT SELECT, INSERT ON receteler TO doktorlar;
GRANT CREATE ON SCHEMA public TO doktorlar;
-- People.
CREATE USER dr_elif;
CREATE USER hem_can;
GRANT doktorlar TO dr_elif;
GRANT hemsireler TO hem_can;
SQL
#? psql'in \drg meta-komutu rol üyeliklerini listeler: kim hangi rolün üyesi, hangi seçeneklerle (INHERIT, SET, ADMIN) ve bu üyeliği kim verdi.
psql -c '\drg'

# @example doktor
#? dr_elif olarak bir reçete ekler ve reçeteleri hasta adlarıyla listeler; haklar doktorlar grubundan miras gelir.
psql -U dr_elif -d postgres -c "INSERT INTO receteler VALUES (2, 2, 'Parasetamol')" \
  -c "SELECT r.id, h.ad, r.ilac FROM receteler r JOIN hastalar h ON h.id = r.hasta_id ORDER BY r.id"

# @example hemsire error
#? hem_can olarak iki tabloyu saymayı dener; hemsireler grubunun hastalar'da hakkı var, receteler'de yok.
psql -U hem_can -d postgres -c "SELECT count(*) FROM hastalar" -c "SELECT count(*) FROM receteler"

# @example set-role
#? dr_elif olarak bir tablo oluşturur, SET ROLE doktorlar ile rolünü değiştirip bir tablo daha oluşturur, sonra RESET ROLE ile geri döner. Son sorgu iki tablonun sahiplerini gösterir.
psql -U dr_elif -d postgres <<'SQL'
CREATE TABLE kisisel_not (metin text);
SET ROLE doktorlar;
SELECT session_user, current_user;
CREATE TABLE vardiya_notu (metin text);
RESET ROLE;
SELECT tablename, tableowner FROM pg_tables WHERE tablename IN ('kisisel_not', 'vardiya_notu') ORDER BY tablename;
SQL

# @example set-yok error
#? hem_can olarak üyesi olmadığı doktorlar rolüne geçmeyi dener.
psql -U hem_can -d postgres -c "SET ROLE doktorlar"

# @example inherit-false
#? stajyer'i oluşturur ve hemsireler'e INHERIT FALSE ile üye yapar: grubun hakları kendiliğinden kullanılmaz.
psql -q -c "CREATE USER stajyer" -c "GRANT hemsireler TO stajyer WITH INHERIT FALSE"
#? stajyer olarak hastalar'ı okumayı dener, sonra SET ROLE hemsireler ile gruba geçip yeniden dener.
psql -U stajyer -d postgres <<'SQL'
SELECT count(*) FROM hastalar;
SET ROLE hemsireler;
SELECT count(*) FROM hastalar;
SQL

# @example set-false
#? denetci'yi oluşturur ve doktorlar'a SET FALSE ile üye yapar: grubun hakları miras gelir, ama SET ROLE ile gruba geçilemez.
psql -q -c "CREATE USER denetci" -c "GRANT doktorlar TO denetci WITH SET FALSE"
#? denetci olarak receteler'i okur, sonra doktorlar rolüne geçmeyi dener.
psql -U denetci -d postgres <<'SQL'
SELECT count(*) AS recete FROM receteler;
SET ROLE doktorlar;
SQL

# @example drg
#? psql'in \drg meta-komutu rol üyeliklerini listeler: kim hangi rolün üyesi, hangi seçeneklerle (INHERIT, SET, ADMIN) ve bu üyeliği kim verdi.
psql -c '\drg'

# @example admin-yok error
#? dr_onur rolünü oluşturur.
psql -q -c "CREATE USER dr_onur"
#? dr_elif olarak dr_onur'u doktorlar'a üye yapmayı dener; dr_elif'in bu grup üzerinde ADMIN OPTION'ı yok.
psql -U dr_elif -d postgres -c "GRANT doktorlar TO dr_onur"

# @example admin error
#? bashekim'i oluşturur ve doktorlar'a yalnızca ADMIN ile üye yapar: üye ekleyebilir, ama grubun haklarını kullanamaz ve gruba geçemez.
psql -q -c "CREATE USER bashekim" -c "GRANT doktorlar TO bashekim WITH ADMIN TRUE, INHERIT FALSE, SET FALSE"
#? bashekim olarak dr_onur'u doktorlar'a üye yapar, sonra receteler'i okumayı dener.
psql -U bashekim -d postgres -c "GRANT doktorlar TO dr_onur" -c "SELECT count(*) FROM receteler"

# @example ozellik error
#? CREATEDB özelliği olan yonetim grup rolünü oluşturur ve dr_elif'i üye yapar.
psql -q -c "CREATE ROLE yonetim NOLOGIN CREATEDB" -c "GRANT yonetim TO dr_elif"
#? dr_elif'in yonetim'in haklarını kullanıp kullanamadığını (USAGE) sorar.
psql -U dr_elif -d postgres -Atc "SELECT pg_has_role('dr_elif', 'yonetim', 'USAGE')"
#? dr_elif olarak bir veritabanı oluşturmayı dener; CREATEDB gibi rol özellikleri miras gelmez.
psql -U dr_elif -d postgres -c "CREATE DATABASE poliklinik"

# @example ozellik-set
#? dr_elif olarak SET ROLE yonetim ile gruba geçer ve veritabanını oluşturur; özellik, rolün kendisi olunca kullanılır.
psql -U dr_elif -d postgres -c "SET ROLE yonetim" -c "CREATE DATABASE poliklinik"
#? poliklinik veritabanının sahibini gösterir.
psql -Atc "SELECT 'poliklinik sahibi: ' || pg_get_userbyid(datdba) FROM pg_database WHERE datname = 'poliklinik'"
