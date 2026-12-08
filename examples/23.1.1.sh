# 23.1.1 Locale Overview: initdb takes its locale from the environment
# (LANG), a single category can be overridden (--lc-messages), the values
# written to postgresql.conf, LC_ALL overriding LANG (locale C and the
# SQL_ASCII encoding), the per-database LC_COLLATE/LC_CTYPE in pg_database,
# CREATE DATABASE with a different locale needing template0, and which lc_*
# settings can be changed later.

# @example kur
#? Kabuktaki LANG ortam değişkenini en_US.UTF-8 yapar; sonraki komutlar bu değeri görür.
export LANG=en_US.UTF-8
#? Yeni bir küme oluşturur. --lc-messages=C yalnızca mesaj dilini C yapar, diğer kategoriler LANG'den gelir. sed, initdb çıktısından yalnızca locale ve encoding satırlarını gösterir.
initdb -D /srv/kitap/veri --lc-messages=C 2>&1 | sed -n '/locale configuration/,/encoding has/p'
#? initdb'nin postgresql.conf'a yazdığı lc_ ayarlarını, satır sonundaki yorumları atarak gösterir.
grep '^lc_' /srv/kitap/veri/postgresql.conf | sed 's/ *#.*//'
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kitap/veri -l /srv/kitap/veri.log start > /dev/null

# @example lc-all
#? LC_ALL=C ile ikinci bir küme oluşturmayı dener ve locale ile encoding satırlarını gösterir; LC_ALL, LANG'i ezer.
LANG=en_US.UTF-8 LC_ALL=C initdb -D /srv/kitap/deneme 2>&1 | grep -E 'locale "|encoding has'

# @example veritabani error
#? pg_database'ten veritabanlarının locale sağlayıcısını, sıralama (datcollate) ve karakter sınıfı (datctype) locale'lerini ve encoding'ini gösterir.
psql -c "SELECT datname, datlocprovider, datcollate, datctype, pg_encoding_to_char(encoding) AS encoding FROM pg_database ORDER BY 1"
#? C locale'li bir veritabanı oluşturmayı dener. Varsayılan şablon template1'in locale'i farklı olduğu için reddedilir.
psql -c "CREATE DATABASE katalog LOCALE 'C'"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example template0
#? Aynı veritabanını TEMPLATE template0 ile oluşturur; template0 farklı locale'e izin verir.
psql -q -c "CREATE DATABASE katalog LOCALE 'C' TEMPLATE template0"
#? İki veritabanının locale'lerini yan yana gösterir.
psql -c "SELECT datname, datcollate, datctype FROM pg_database WHERE datname IN ('postgres', 'katalog') ORDER BY 1"

# @example ayarlar error
#? pg_settings'ten lc ile başlayan ayarları ve ne zaman değiştirilebileceklerini (context) gösterir.
psql -c "SELECT name, setting, context FROM pg_settings WHERE name LIKE 'lc%' ORDER BY 1"
#? lc_collate'i okumayı dener; böyle bir ayar yok, sıralama locale'i veritabanına aittir.
psql -c "SHOW lc_collate"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1
