# 23.2.1 Collation Concepts: a table whose columns carry different
# collations (ICU Turkish, ICU German, C) in an en_US.UTF-8 database.
# Implicit collation from a column, the default collation of a literal,
# an explicit COLLATE clause, pg_collation_for, conflicting implicit
# collations (error, fixed with COLLATE), || versus ORDER BY on the
# concatenation, and two different explicit collations (error).

# @example kur
#? LANG=en_US.UTF-8 ile yeni bir veritabanı kümesi oluşturur; initdb locale'i bu ortam değişkeninden alır. Çıktısı ve hataları gizlenir.
LANG=en_US.UTF-8 initdb -D /srv/kitap/veri > /dev/null 2>&1
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kitap/veri -l /srv/kitap/veri.log start > /dev/null
#? kitap veritabanını oluşturur.
psql -q -c "CREATE DATABASE kitap"
#? Kolonları farklı collation'lar (ICU Türkçe, ICU Almanca, C) kullanan kitaplar tablosunu oluşturur ve dört satır ekler.
psql -d kitap -q -c 'CREATE TABLE kitaplar (baslik_tr text COLLATE "tr-x-icu", baslik_de text COLLATE "de-x-icu", kod text COLLATE "C")' \
  -c "INSERT INTO kitaplar VALUES ('Işık', 'Licht', 'k-10'), ('İnce Memed', 'Memed mein Falke', 'K-2'), ('Çalıkuşu', 'Zaunkönig', 'k-1'), ('Cevdet Bey', 'Cevdet Bey und seine Söhne', 'K-3')"
#? psql'in \d meta-komutu tablonun kolonlarını collation'larıyla gösterir.
psql -d kitap -c '\d kitaplar'

# @example kolon
#? lower()'ı bir kolona ve bir sabite uygular; kolon kendi collation'ını, sabit veritabanının varsayılanını kullanır.
psql -d kitap -c "SELECT baslik_tr, lower(baslik_tr) AS kolonla, lower('IŞIK') AS sabitle FROM kitaplar ORDER BY baslik_tr"
#? pg_collation_for ile kolonun, sabitin ve COLLATE verilmiş sabitin collation'ını gösterir.
psql -d kitap -c "SELECT pg_collation_for(baslik_tr) AS kolon, pg_collation_for('IŞIK'::text) AS sabit, pg_collation_for('IŞIK' COLLATE \"tr-x-icu\") AS acik FROM kitaplar LIMIT 1"

# @example acik
#? kod kolonunu önce kendi collation'ı (C) ile, sonra COLLATE ile ICU Türkçe'ye göre sıralar.
psql -d kitap -c "SELECT kod FROM kitaplar ORDER BY kod" -c "SELECT kod FROM kitaplar ORDER BY kod COLLATE \"tr-x-icu\""

# @example catisma error
#? Farklı collation'lı iki kolonu karşılaştırmayı dener; hangisinin kullanılacağı belirlenemez.
psql -d kitap -c "SELECT baslik_tr < baslik_de FROM kitaplar"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example cozum
#? Aynı karşılaştırmayı COLLATE ile açıkça bir collation seçerek yapar.
psql -d kitap -c "SELECT baslik_tr, baslik_de, baslik_tr < baslik_de COLLATE \"tr-x-icu\" AS once_mi FROM kitaplar ORDER BY 1"

# @example birlestirme error
#? Farklı collation'lı iki kolonu || ile birleştirir; birleştirme collation gerektirmez.
psql -d kitap -c "SELECT baslik_tr || ' / ' || baslik_de AS ikisi FROM kitaplar LIMIT 1"
#? Birleştirilmiş metne göre sıralamayı dener; sıralama için collation belirlenemez.
psql -d kitap -c "SELECT baslik_tr || ' / ' || baslik_de AS ikisi FROM kitaplar ORDER BY 1"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example iki-acik error
#? İki tarafa iki farklı collation'ı açıkça vererek karşılaştırmayı dener.
psql -d kitap -c "SELECT 'a' COLLATE \"C\" < 'b' COLLATE \"tr-x-icu\""
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1
