# 21.1 Database Roles: roles belong to the whole cluster, CREATE ROLE versus
# CREATE USER and createuser, psql's \du, and unquoted names folding to lower case.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/mimar/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/mimar/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/mimar/data -l /srv/mimar/sunucu.log start > /dev/null
#? pg_roles'tan pg_ ile başlamayan rolleri gösterir, sonra pg_ ile başlayan ön tanımlı rolleri sayar.
psql -c "SELECT oid, rolname, rolsuper, rolcanlogin FROM pg_roles WHERE rolname !~ '^pg_'" \
     -c "SELECT count(*) AS on_tanimli_roller FROM pg_roles WHERE rolname ~ '^pg_'"

# @example olustur
#? CREATE ROLE ile zeynep'i, CREATE USER ile kerem'i oluşturur. CREATE USER, CREATE ROLE'un LOGIN varsayılanlı hâlidir.
psql -c "CREATE ROLE zeynep" -c "CREATE USER kerem"
#? İki rolün giriş yapıp yapamadığını (rolcanlogin) gösterir.
psql -c "SELECT rolname, rolcanlogin FROM pg_roles WHERE rolname IN ('zeynep', 'kerem') ORDER BY rolname"

# @example zeynep error
#? zeynep olarak bağlanmayı dener; CREATE ROLE ile oluşturulduğu için giriş hakkı (LOGIN) yok.
psql -U zeynep -d postgres -c "SELECT 1"

# @example createuser
#? createuser kabuk programıyla giriş yapabilen selin rolünü oluşturur; --echo, sunucuya gönderdiği SQL komutunu da yazar.
createuser --echo --login selin

# @example du
#? psql'in \du meta-komutu rolleri ve özelliklerini listeler.
psql -c '\du'

# @example kume
#? projeler ve muhasebe veritabanlarını oluşturur.
psql -q -c "CREATE DATABASE projeler" -c "CREATE DATABASE muhasebe"
#? projeler veritabanına bağlanıp üç rolü arar.
psql -d projeler -Atc "SELECT current_database() || ': ' || string_agg(rolname, ', ' ORDER BY rolname) FROM pg_roles WHERE rolname IN ('zeynep', 'kerem', 'selin')"
#? Aynı sorguyu muhasebe veritabanında çalıştırır; roller kümeye ait olduğu için her veritabanında aynıdır.
psql -d muhasebe -Atc "SELECT current_database() || ': ' || string_agg(rolname, ', ' ORDER BY rolname) FROM pg_roles WHERE rolname IN ('zeynep', 'kerem', 'selin')"

# @example tekrar error
#? muhasebe veritabanında kerem'i yeniden oluşturmayı dener; rol zaten kümede var.
psql -d muhasebe -c "CREATE ROLE kerem"

# @example paylasilan
#? pg_class'ta üç katalog tablosunun relisshared kolonunu gösterir; true olanlar tüm veritabanlarınca paylaşılır.
psql -c "SELECT relname, relisshared FROM pg_class WHERE relname IN ('pg_authid', 'pg_database', 'pg_class') ORDER BY relname"

# @example buyuk-harf error
#? Tırnaksız Mert adıyla bir rol oluşturur; tırnaksız adlar küçük harfe çevrilir.
psql -c "CREATE ROLE Mert LOGIN"
#? Adı büyük küçük harf ayırmadan mert olan rolü bulur; kayıtlı ad mert'tir.
psql -Atc "SELECT rolname FROM pg_roles WHERE rolname ILIKE 'mert'"
#? -U Mert ile bağlanmayı dener; psql kullanıcı adını olduğu gibi gönderir ve Mert adında bir rol yok.
psql -U Mert -d postgres -c "SELECT 1"
