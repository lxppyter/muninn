# pg_dump, pg_restore, pg_dumpall: the options beyond chapter 25.1.
# Veteriner: a clinic schema and a log schema. Selecting what to dump, the archive's
# table of contents, restoring one table (without its indexes), an edited restore
# list, statistics, owner and privileges, compression, --strict-names,
# --lock-wait-timeout, and pg_dumpall -g.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/vet/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/vet/data -l /srv/vet/sunucu.log -w start > /dev/null
#? klinik veritabanını oluşturur.
createdb klinik
#? SQL satırına kadar olan komutlarla iki şema, tablolar, bir rol ve yetkiler oluşturur.
psql -q -d klinik -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE hekim LOGIN PASSWORD 'gizli-deneme';
CREATE SCHEMA kayit;
CREATE SCHEMA gunluk;
CREATE TABLE kayit.hastalar (id int PRIMARY KEY, ad text NOT NULL, tur text NOT NULL);
CREATE TABLE kayit.muayeneler (id int PRIMARY KEY, hasta_id int REFERENCES kayit.hastalar, tarih date NOT NULL, tani text);
CREATE INDEX muayeneler_tarih_idx ON kayit.muayeneler (tarih);
CREATE TABLE gunluk.erisimler (zaman timestamptz, kullanici text, islem text);
INSERT INTO kayit.hastalar VALUES (1, 'Pamuk', 'kedi'), (2, 'Karabaş', 'köpek'), (3, 'Tarçın', 'kedi');
INSERT INTO kayit.muayeneler VALUES (1, 1, '2026-12-01', 'aşı'), (2, 2, '2026-12-03', 'kontrol'), (3, 1, '2026-12-09', 'diş');
INSERT INTO gunluk.erisimler SELECT '2026-12-01'::timestamptz + i * interval '1 minute', 'hekim', 'okuma' FROM generate_series(1, 5000) i;
GRANT USAGE ON SCHEMA kayit TO hekim;
GRANT SELECT, INSERT ON kayit.hastalar, kayit.muayeneler TO hekim;
ANALYZE;
SQL

# @example toc
#? Custom biçimde bir arşiv alır.
pg_dump -Fc -d klinik -f /srv/vet/klinik.dump
#? Arşivin içindekiler listesini (TOC) gösterir; ; ile başlayan başlık satırları atlanır.
pg_restore -l /srv/vet/klinik.dump | grep -v '^;'

# @example secim
#? Yalnızca kayit şemasını alır.
pg_dump -d klinik -n kayit | grep -E '^(CREATE|COPY)'
#? Bütün veritabanını alır ama gunluk.erisimler tablosunun verisini almaz; tanımı kalır.
pg_dump -d klinik --exclude-table-data='gunluk.erisimler' | grep -E '^(CREATE TABLE|COPY)'

# @example strict error
#? İki tablo deseni verir; biri hiçbir tabloya uymuyor.
pg_dump -d klinik -t kayit.hastalar -t kayit.hasta_yok | grep -E '^CREATE TABLE'
#? Aynısı --strict-names ile: her desen en az bir nesneye uymalı.
pg_dump -d klinik -t kayit.hastalar -t kayit.hasta_yok --strict-names | grep -E '^CREATE TABLE'

# @example tek-tablo
#? Boş bir veritabanı oluşturur ve arşivden yalnızca şemayı ve muayeneler tablosunu geri yükler.
createdb klinik_kurtarma
psql -q -d klinik_kurtarma -c "CREATE SCHEMA kayit"
pg_restore -d klinik_kurtarma -n kayit -t muayeneler /srv/vet/klinik.dump
#? Geri yüklenen tabloya bakar.
psql -d klinik_kurtarma -c '\d kayit.muayeneler'

# @example liste
#? İçindekiler listesini bir dosyaya yazar.
pg_restore -l /srv/vet/klinik.dump > /srv/vet/liste.txt
#? gunluk.erisimler tablosunun veri satırını başına ; koyarak devre dışı bırakır.
sed -i '/TABLE DATA gunluk erisimler/s/^/;/' /srv/vet/liste.txt
#? Değiştirilen satırı gösterir.
grep 'erisimler' /srv/vet/liste.txt
#? Yeni bir veritabanına bu listeye göre geri yükler.
createdb klinik_test
pg_restore -d klinik_test -L /srv/vet/liste.txt /srv/vet/klinik.dump
#? Tabloların satır sayılarını karşılaştırır.
psql -d klinik_test -At -c "SELECT 'hastalar: ' || (SELECT count(*) FROM kayit.hastalar) || ', erisimler: ' || (SELECT count(*) FROM gunluk.erisimler)"

# @example betik
#? Arşivden yalnızca hastalar tablosunun SQL komutlarını üretir; -f - çıktıyı ekrana yazar. grep yorumları, boş satırları, oturum ayarlarını ve her çalışmada değişen \restrict satırlarını atlar.
pg_restore -f - -n kayit -t hastalar /srv/vet/klinik.dump | grep -Ev '^(--|$|SET |SELECT pg_catalog|\\(un)?restrict )'

# @example sahip-yetki
#? Düz bir döküm içinde sahiplik ve yetki komutlarını sayar.
echo "varsayılan: $(pg_dump -d klinik | grep -cE '^(ALTER .* OWNER TO|GRANT)')"
#? Aynı döküm -O ve -x ile.
echo "-O -x: $(pg_dump -d klinik -O -x | grep -cE '^(ALTER .* OWNER TO|GRANT)')"

# @example istatistik
#? Varsayılan döküm ve --statistics ile alınan dökümde istatistik bölümlerini sayar.
echo "varsayılan: $(pg_dump -d klinik | grep -c 'Type: STATISTICS DATA')"
echo "--statistics: $(pg_dump -d klinik --statistics | grep -c 'Type: STATISTICS DATA')"

# @example sikistirma
#? Dizin biçiminde, iki paralel işle ve zstd sıkıştırmasıyla döküm alır.
pg_dump -Fd -j 2 -Z zstd -d klinik -f /srv/vet/klinik.dir
#? Dizindeki dosyaları gösterir.
ls /srv/vet/klinik.dir

# @example kilit
#? Arka planda bir oturum tabloyu ACCESS EXCLUSIVE kipinde kilitleyip 4 saniye bekler.
psql -q -d klinik -c "BEGIN; LOCK kayit.hastalar IN ACCESS EXCLUSIVE MODE; SELECT pg_sleep(4); COMMIT;" > /dev/null &
sleep 1
#? pg_dump, kilit için en fazla 1 saniye bekler.
pg_dump -d klinik --lock-wait-timeout=1s -f /srv/vet/kilitli.sql
echo "çıkış kodu: $?"
wait

# @example dumpall
#? Yalnızca küme geneli nesneleri (roller, tablespace'ler) alır; rol parolaları atlanır.
pg_dumpall -g --no-role-passwords | grep -E '^(CREATE|ALTER) ROLE'
