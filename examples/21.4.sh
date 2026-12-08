# 21.4 Dropping Roles: a role that owns objects in several databases cannot be
# dropped; REASSIGN OWNED and DROP OWNED must run in every database.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/terzi/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/terzi/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/terzi/data -l /srv/terzi/sunucu.log start > /dev/null
#? usta ve derya rollerini ve üç veritabanını oluşturur: atolye ile muhasebe'nin sahibi usta, kampanya'nın sahibi derya.
psql -q <<'SQL'
CREATE ROLE usta NOLOGIN;
CREATE USER derya;
CREATE DATABASE atolye OWNER usta;
CREATE DATABASE muhasebe OWNER usta;
CREATE DATABASE kampanya OWNER derya;
SQL
#? atolye ve muhasebe veritabanlarında derya'ya public şemasında nesne oluşturma (CREATE) hakkı verir.
for db in atolye muhasebe; do
  psql -q -d $db -c "GRANT CREATE ON SCHEMA public TO derya"
done
#? atolye'de musteriler tablosunu oluşturur ve derya'ya okuma hakkı verir.
psql -q -d atolye -c "CREATE TABLE musteriler (id int PRIMARY KEY, ad text)" \
                  -c "GRANT SELECT ON musteriler TO derya"
#? derya olarak atolye'de bir tablo ve bir görünüm oluşturur.
psql -q -U derya -d atolye -c "CREATE TABLE olculer (musteri_id int, bel int, boy int)" \
                           -c "CREATE VIEW buyuk_beden AS SELECT * FROM olculer WHERE bel > 100"
#? derya olarak muhasebe'de bir tablo oluşturur.
psql -q -U derya -d muhasebe -c "CREATE TABLE kumas_alimlari (tarih date, metre numeric)"
#? Her iki veritabanında public şemasındaki nesneleri sahipleriyle listeler.
for db in atolye muhasebe; do
  psql -d $db -Atc "SELECT current_database() || ': ' || string_agg(c.relname || ' (' || pg_get_userbyid(c.relowner) || ')', ', ' ORDER BY c.relname)
    FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace"
done

# @example drop error
#? derya'yı silmeyi dener; derya'ya ait nesneler ve verilmiş haklar olduğu için silinemez.
psql -d atolye -c "DROP ROLE derya"

# @example tek-db error
#? ON_ERROR_STOP ile atolye'de derya'nın nesnelerini usta'ya devreder, derya'ya kalanları ve verilmiş hakları siler, sonra rolü silmeyi dener. Diğer veritabanlarında hâlâ derya'ya ait şeyler var.
psql -v ON_ERROR_STOP=1 -d atolye <<'SQL'
REASSIGN OWNED BY derya TO usta;
DROP OWNED BY derya;
DROP ROLE derya;
SQL

# @example atolye-sonra
#? atolye'nin veritabanının public şemasındaki nesneleri sahipleriyle birlikte tek satırda listeler.
psql -d atolye -Atc "SELECT string_agg(c.relname || ' (' || pg_get_userbyid(c.relowner) || ')', ', ' ORDER BY c.relname)
  FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace"
#? musteriler tablosunun yetki listesini gösterir; derya'nın okuma hakkı DROP OWNED ile silinmiştir.
psql -d atolye -Atc "SELECT 'musteriler yetkileri: ' || array_to_string(relacl, ', ') FROM pg_class WHERE relname = 'musteriler'"
#? kampanya veritabanının sahibini gösterir.
psql -Atc "SELECT 'kampanya sahibi: ' || pg_get_userbyid(datdba) FROM pg_database WHERE datname = 'kampanya'"

# @example her-db
#? Kalan her veritabanında aynı iki komutu çalıştırır: derya'nın nesnelerini usta'ya devreder, haklarını siler.
for db in muhasebe kampanya postgres; do
  psql -q -d $db -c "REASSIGN OWNED BY derya TO usta" -c "DROP OWNED BY derya"
done
#? derya'yı siler; artık ona bağlı bir şey kalmamıştır.
psql -c "DROP ROLE derya"
#? muhasebe'nin veritabanının public şemasındaki nesneleri sahipleriyle birlikte tek satırda listeler.
psql -d muhasebe -Atc "SELECT string_agg(c.relname || ' (' || pg_get_userbyid(c.relowner) || ')', ', ')
  FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace"
