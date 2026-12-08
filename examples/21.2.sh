# 21.2 Role Attributes: CREATEDB, CREATEROLE and its limits since PostgreSQL 16,
# SUPERUSER, and NOLOGIN not ending sessions that are already open.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/market/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/market/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/market/data -l /srv/market/sunucu.log start > /dev/null
#? Giriş yapabilen üç rol oluşturur: hasan, kasa ve muhasebe.
psql -q -c "CREATE USER hasan" -c "CREATE USER kasa" -c "CREATE USER muhasebe"
#? pg_roles'tan rollerin özelliklerini gösterir: süper kullanıcı mı, veritabanı ve rol oluşturabilir mi, giriş yapabilir mi, replikasyon ve satır güvenliğini atlama hakkı var mı.
psql -c "SELECT rolname, rolsuper, rolcreatedb, rolcreaterole, rolcanlogin, rolreplication, rolbypassrls
FROM pg_roles WHERE rolname IN ('postgres', 'hasan', 'kasa') ORDER BY oid"

# @example createdb-yok error
#? hasan olarak bir veritabanı oluşturmayı dener; CREATEDB özelliği yok.
psql -U hasan -d postgres -c "CREATE DATABASE kampanya"

# @example createdb
#? hasan'a CREATEDB özelliğini verir.
psql -c "ALTER ROLE hasan CREATEDB"
#? hasan olarak veritabanını yeniden oluşturmayı dener; artık oluşturabilir.
psql -U hasan -d postgres -c "CREATE DATABASE kampanya"
#? kampanya veritabanının sahibini gösterir; oluşturan rol sahibi olur.
psql -Atc "SELECT datname || ' sahibi: ' || pg_get_userbyid(datdba) FROM pg_database WHERE datname = 'kampanya'"

# @example createrole
#? hasan'a CREATEROLE özelliğini verir.
psql -c "ALTER ROLE hasan CREATEROLE"
#? hasan olarak stajyer rolünü oluşturur.
psql -U hasan -d postgres -c "CREATE USER stajyer"
#? pg_auth_members'tan stajyer'in üyeliklerini gösterir: CREATEROLE ile rol oluşturan, oluşturduğu rol üzerinde ADMIN OPTION ile üyelik alır.
psql -Atc "SELECT m.rolname AS rol, u.rolname AS uye, a.admin_option, g.rolname AS veren
FROM pg_auth_members a
JOIN pg_roles m ON m.oid = a.roleid
JOIN pg_roles u ON u.oid = a.member
JOIN pg_roles g ON g.oid = a.grantor
WHERE m.rolname = 'stajyer'"

# @example createrole-sinir error
#? hasan olarak REPLICATION özelliğiyle bir rol oluşturmayı dener; CREATEROLE yalnızca kendinde olan özellikleri verebilir.
psql -U hasan -d postgres -c "CREATE USER yedek REPLICATION"

# @example baskasi error
#? hasan olarak başka birinin oluşturduğu muhasebe rolünü değiştirmeyi dener; hasan'ın bu rol üzerinde ADMIN OPTION'ı yok.
psql -U hasan -d postgres -c "ALTER ROLE muhasebe CREATEDB"

# @example superuser error
#? hasan olarak süper kullanıcı oluşturmayı dener; bunu yalnızca bir süper kullanıcı yapabilir.
psql -U hasan -d postgres -c "CREATE USER patron SUPERUSER"

# @example nologin
#? kasa ile 4 saniye süren bir oturumu arka planda açar; hata mesajları kasa.err dosyasına yazılır.
psql -U kasa -d postgres -c "SELECT pg_sleep(4)" > /dev/null 2> /srv/market/kasa.err &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? kasa'nın giriş hakkını kaldırır.
psql -c "ALTER ROLE kasa NOLOGIN"
#? kasa olarak yeni bir bağlantı açmayı dener; artık giriş yapamaz.
psql -U kasa -d postgres -c "SELECT 1"
#? pg_stat_activity'de kasa'nın oturumunu arar; NOLOGIN açık oturumu kapatmaz.
psql -Atc "SELECT 'hâlâ açık: ' || usename || ', ' || state FROM pg_stat_activity WHERE usename = 'kasa'"
#? pg_terminate_backend ile kasa'nın oturumunu sonlandırır.
psql -Atc "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE usename = 'kasa'"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Arka plandaki oturumun aldığı hata mesajının ilk satırını gösterir.
head -n 1 /srv/market/kasa.err
#? kasa'nın açık oturumlarını sayar.
psql -Atc "SELECT count(*) || ' oturum' FROM pg_stat_activity WHERE usename = 'kasa'"
