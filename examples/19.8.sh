# 19.8 Error Reporting and Logging: a wallet server that logs slow queries,
# errors, DDL, temp files and lock waits, plus a JSON copy of the log.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için trust, yani parolasız giriş; TCP/IP bağlantıları için scram-sha-256. Çıktısı ve hataları gizlenir.
initdb -D /srv/cuzdan/data --auth-local=trust --auth-host=scram-sha-256 > /dev/null 2>&1
#? AYAR satırına kadar olan ayarları postgresql.conf'un sonuna ekler: logging_collector logları veri dizinindeki log klasörüne toplar; log_destination hem düz metin hem JSON log yazar; log_line_prefix her satırın başına uygulama adını, kullanıcıyı ve veritabanını ekler; 250 ms'den uzun sorgular, DDL komutları ve tüm geçici dosyalar loglanır.
cat >> /srv/cuzdan/data/postgresql.conf <<'AYAR'
logging_collector = on
log_destination = 'stderr,jsonlog'
log_line_prefix = '[%a] %u@%d '
log_min_duration_statement = 250ms
log_statement = 'ddl'
log_temp_files = 0
AYAR
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/baslangic.log start > /dev/null
#? Log'da arama yapan küçük bir yardımcı betik (/srv/loga-bak) yazar: her çalıştırmada değişen süreleri ve numaraları N yapar, böylece çıktılar karşılaştırılabilir.
cat > /srv/loga-bak <<'BETIK'
#!/bin/sh
# Log'da $1'i arar ($2 kadar sonraki satırla). Her çalıştırmada değişen
# süreleri, PID'leri ve işlem numaralarını N yapar.
grep -h -A "${2:-0}" -E "$1" /srv/cuzdan/data/log/*.log |
  sed -E 's/[0-9]+\.[0-9]+ ms/N ms/g; s/(process|lock:|queue:|transaction) [0-9]+/\1 N/g; s/pgsql_tmp[0-9]+/pgsql_tmpN/'
BETIK
#? Betiği çalıştırılabilir yapar.
chmod +x /srv/loga-bak
#? Log klasöründeki dosyaları listeler; dosya adındaki tarihi TARİH ile değiştirir.
ls /srv/cuzdan/data/log | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}/TARİH/'

# @example ddl
#? hesaplar tablosunu oluşturur; log_statement = 'ddl' olduğu için bu komut loga yazılır.
psql -q -c "CREATE TABLE hesaplar (id int PRIMARY KEY, bakiye numeric(12,2) NOT NULL)"
#? Tabloya 200.000 satır ekler.
psql -q -c "INSERT INTO hesaplar SELECT g, g % 5000 FROM generate_series(1, 200000) AS g"
#? Tablonun istatistiklerini toplar.
psql -q -c "ANALYZE hesaplar"
#? Log'da "LOG:  statement:" geçen satırları, yani loglanan komutları gösterir.
/srv/loga-bak "LOG:  statement:"

# @example yavas
#? Uygulama adı odeme olan bir oturumda 0,3 saniye süren bir sorgu çalıştırır; 250 ms'yi aştığı için loglanır.
PGAPPNAME=odeme psql -q -c "SELECT pg_sleep(0.3)" > /dev/null
#? Aynı uygulamayla 0,1 saniye süren bir sorgu çalıştırır; sınırın altında kaldığı için loglanmaz.
PGAPPNAME=odeme psql -q -c "SELECT pg_sleep(0.1)" > /dev/null
#? Log'da odeme uygulamasının süre (duration) satırlarını gösterir.
/srv/loga-bak "odeme.*duration:"

# @example hata
#? Sıfıra bölme hatası veren bir UPDATE çalıştırır.
PGAPPNAME=odeme psql -q -c "UPDATE hesaplar SET bakiye = bakiye - 100 WHERE id = 7 AND bakiye / 0 > 1"
#? Log'da hatayı ve bir sonraki satırı gösterir.
/srv/loga-bak "division by zero" 1

# @example gecici
#? work_mem'i 64kB'ye indirip büyük bir sıralama yapar; sıralama belleğe sığmadığı için geçici dosya kullanılır.
PGAPPNAME=rapor psql -q -c "SET work_mem = '64kB'" -c "SELECT id FROM hesaplar ORDER BY bakiye DESC, id LIMIT 1 OFFSET 199999" > /dev/null
#? Log'da geçici dosya satırını ve bir sonraki satırı gösterir.
/srv/loga-bak "temporary file" 1

# @example kilit
#? gece-isi uygulamasıyla arka planda bir işlem açar: 1 numaralı satırı günceller ve kilidi 3 saniye tutar.
PGAPPNAME=gece-isi psql -q -c "BEGIN" -c "UPDATE hesaplar SET bakiye = bakiye + 1 WHERE id = 1" -c "SELECT pg_sleep(3)" -c "COMMIT" > /dev/null 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? odeme uygulamasıyla aynı satırı güncellemeye çalışır; kilit bırakılana kadar bekler.
PGAPPNAME=odeme psql -q -c "UPDATE hesaplar SET bakiye = bakiye - 50 WHERE id = 1"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Log'da kilidi hâlâ beklediğini ve sonunda aldığını söyleyen satırları gösterir.
/srv/loga-bak "still waiting|acquired" 3

# @example plan
#? auto_explain modülünü bu oturuma yükler ve log_min_duration = 0 ile her sorgunun planını loga yazdırır; sonra bir sorgu çalıştırır.
PGAPPNAME=rapor psql -q -c "LOAD 'auto_explain'" -c "SET auto_explain.log_min_duration = 0" -c "SELECT bakiye FROM hesaplar WHERE id = 42" > /dev/null
#? Log'da sorgu planını ve ardından gelen 3 satırı gösterir.
/srv/loga-bak "plan:" 3

# @example json
#? JSON logda sıfıra bölme hatasının satırını bulur ve yalnızca seçilen alanları gösterir.
grep -h "division by zero" /srv/cuzdan/data/log/*.json |
  grep -oE '"(user|dbname|application_name|error_severity|state_code|message|statement)":"[^"]*"'

# @example sifre
#? Parolalı bir rol oluşturur; log_statement = 'ddl' olduğu için bu komut da loga yazılır.
psql -q -c "CREATE ROLE muhasebe LOGIN PASSWORD 'deneme-sifre-123'"
#? Log'da bu rolle ilgili satırı gösterir.
/srv/loga-bak "ROLE muhasebe"
