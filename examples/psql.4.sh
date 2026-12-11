# psql 4: \copy and COPY. Terzi: loading customer measurements from CSV files on the
# client, server-side COPY and its privileges, HEADER MATCH, ON_ERROR, REJECT_LIMIT,
# exporting a query, stdin, and a compressed copy through a program.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/terzi/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/terzi/data -l /srv/terzi/sunucu.log -w start > /dev/null
#? terzi veritabanını oluşturur.
createdb terzi
#? Tabloyu, uygulamanın kullanacağı süper kullanıcı olmayan rolü ve yetkisini oluşturur.
psql -q -d terzi -v ON_ERROR_STOP=1 <<'SQL'
CREATE TABLE olculer (musteri text PRIMARY KEY, gogus int NOT NULL CHECK (gogus BETWEEN 60 AND 160), bel int NOT NULL, boy int);
CREATE ROLE atolye LOGIN;
GRANT SELECT, INSERT ON olculer TO atolye;
SQL
#? İstemci tarafında bir CSV dosyası yazar.
cat > /srv/terzi/olculer.csv <<'CSV'
musteri,gogus,bel,boy
Ayşe Demir,92,74,168
Mehmet Kaya,104,92,
Zeynep Ak,88,70,162
CSV

# @example sunucu-yetki error
#? Süper kullanıcı olmayan atolye rolüyle, sunucu tarafında bir dosyadan COPY dener.
psql -d terzi -U atolye -c "COPY olculer FROM '/srv/terzi/olculer.csv' WITH (FORMAT csv, HEADER)"

# @example istemci
#? Aynı rolle ve aynı dosyayla \copy: dosyayı psql okur ve sunucuya gönderir.
psql -d terzi -U atolye -c "\copy olculer FROM '/srv/terzi/olculer.csv' WITH (FORMAT csv, HEADER)"
#? Yüklenen satırları gösterir; boş boy değeri NULL olarak geldi.
psql -d terzi -c "SELECT * FROM olculer ORDER BY musteri"

# @example goreli error
#? Süper kullanıcıyla, göreli bir dosya yoluyla sunucu tarafı COPY dener.
cd /srv/terzi && psql -d terzi -c "COPY olculer FROM 'olculer.csv' WITH (FORMAT csv, HEADER)"

# @example header-match error
#? Kolon sırası tablodan farklı bir dosya yazar.
cat > /srv/terzi/yeni.csv <<'CSV'
musteri,bel,gogus,boy
Ali Şen,80,98,175
CSV
#? HEADER MATCH ile yüklemeyi dener: başlık satırı tablonun kolonlarıyla aynı sırada olmalı.
psql -d terzi -c "\copy olculer FROM '/srv/terzi/yeni.csv' WITH (FORMAT csv, HEADER MATCH)"

# @example hata-hepsi error
#? İkinci satırı hatalı bir dosya yazar.
cat > /srv/terzi/hatali.csv <<'CSV'
musteri,gogus,bel,boy
Elif Su,90,72,165
Can Er,yüz,88,180
Deniz Ay,96,80,172
CSV
#? Varsayılan davranışla yüklemeyi dener.
psql -d terzi -c "\copy olculer FROM '/srv/terzi/hatali.csv' WITH (FORMAT csv, HEADER)"

# @example hata-sonrasi
#? Hatalı COPY'den sonra Elif Su'nun satırı tabloda mı?
psql -d terzi -c "SELECT count(*) AS elif FROM olculer WHERE musteri = 'Elif Su'"

# @example on-error
#? Hatalı satırları atlayarak yükler ve her atlanan satırı bildirir.
psql -d terzi -c "\copy olculer FROM '/srv/terzi/hatali.csv' WITH (FORMAT csv, HEADER, ON_ERROR ignore, LOG_VERBOSITY verbose)"
#? Yüklenen satırları gösterir.
psql -d terzi -c "SELECT musteri, gogus FROM olculer ORDER BY musteri"

# @example kisit-atlanmaz error
#? Göğüs ölçüsü boş bir satır içeren dosya yazar.
cat > /srv/terzi/bos-olcu.csv <<'CSV'
musteri,gogus,bel,boy
Selin Er,,66,160
CSV
#? ON_ERROR ignore ile yüklemeyi dener; hata bir tip dönüşümü değil, NOT NULL kısıtlaması.
psql -d terzi -c "\copy olculer FROM '/srv/terzi/bos-olcu.csv' WITH (FORMAT csv, HEADER, ON_ERROR ignore)"

# @example reject-limit error
#? İki satırında tip hatası olan bir dosya yazar.
cat > /srv/terzi/cok-hatali.csv <<'CSV'
musteri,gogus,bel,boy
Okan Tez,altmış,70,170
Selin Er,seksen,66,160
Kaan Ece,94,78,176
CSV
#? En fazla bir hatalı satıra izin vererek yüklemeyi dener.
psql -d terzi -c "\copy olculer FROM '/srv/terzi/cok-hatali.csv' WITH (FORMAT csv, HEADER, ON_ERROR ignore, REJECT_LIMIT 1)"

# @example disa
#? Bir sorgunun sonucunu istemci tarafında bir CSV dosyasına yazar.
psql -d terzi -c "\copy (SELECT musteri, gogus, bel FROM olculer WHERE bel < 80 ORDER BY musteri) TO '/srv/terzi/dar-bel.csv' WITH (FORMAT csv, HEADER)"
#? Dosyayı gösterir.
cat /srv/terzi/dar-bel.csv

# @example stdin
#? STDIN satırına kadar olan satırları psql'e verir: \copy komutu, iki veri satırı ve bitiş işareti.
psql -d terzi <<'STDIN'
\copy olculer (musteri, gogus, bel) FROM stdin WITH (FORMAT csv)
Burak Öz,100,86
Gül Kar,86,68
\.
SELECT count(*) AS toplam FROM olculer;
STDIN

# @example program
#? Bütün tabloyu gzip ile sıkıştırılmış bir dosyaya yazar; sıkıştırmayı istemcideki gzip yapar.
psql -d terzi -c "\copy olculer TO program 'gzip > /srv/terzi/yedek.csv.gz' WITH (FORMAT csv)"
#? Sıkıştırılmış dosyanın ilk iki satırını açarak gösterir.
zcat /srv/terzi/yedek.csv.gz | head -2

# @example to-stdout
#? COPY ... TO STDOUT çıktısını \g ile bir dosyaya yönlendirir; komut birden çok satıra yayılabilir.
psql -d terzi <<'P'
COPY (SELECT musteri, boy
      FROM olculer
      WHERE boy IS NOT NULL
      ORDER BY boy DESC LIMIT 2)
TO STDOUT WITH (FORMAT csv) \g /srv/terzi/uzunlar.csv
P
#? Dosyayı gösterir.
cat /srv/terzi/uzunlar.csv
