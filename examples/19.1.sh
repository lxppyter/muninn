# 19.1 Setting Parameters: ALTER SYSTEM, reload, restart, which file wins, and
# a typo in postgresql.conf, on a real server.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için peer, TCP/IP bağlantıları için scram-sha-256 yöntemini pg_hba.conf'a yazar. Çıktısı gizlenir.
initdb -D /srv/sayfa/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/sayfa/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log start > /dev/null
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo ok

# @example alter-system
#? ALTER SYSTEM, ayarı postgresql.conf'a değil postgresql.auto.conf dosyasına yazar. Değer, ayar dosyaları yeniden okunana kadar geçerli olmaz.
psql -c "ALTER SYSTEM SET log_min_duration_statement = '250ms'"
#? postgresql.auto.conf dosyasını gösterir; ALTER SYSTEM'in yazdığı satır buradadır.
cat /srv/sayfa/data/postgresql.auto.conf
#? Ayarın şu an geçerli olan değerini yazar; henüz yeniden okuma yapılmadığı için eski değerdir.
psql -Atc "SHOW log_min_duration_statement"

# @example reload
#? pg_reload_conf() sunucuya ayar dosyalarını yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? Ayarın geçerli değerini yeniden yazar; artık yeni değer görünür.
psql -Atc "SHOW log_min_duration_statement"
#? Sunucu logunda SIGHUP'un alındığını ve hangi ayarın değiştiğini gösteren satırları bulur.
grep -E "SIGHUP|changed to" /srv/sayfa/sunucu.log

# @example restart-gerekli
#? shared_buffers'ı postgresql.auto.conf'a yazar. Bu ayar yalnızca sunucu başlarken okunur.
psql -c "ALTER SYSTEM SET shared_buffers = '256MB'"
#? pg_reload_conf() sunucuya ayar dosyalarını yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? pg_settings'ten shared_buffers'ın geçerli değerini ve pending_restart kolonunu gösterir; pending_restart, değişikliğin yeniden başlatma beklediğini söyler.
psql -c "SELECT name, setting, unit, pending_restart FROM pg_settings WHERE name = 'shared_buffers'"
#? Sunucu logunda ayarın yeniden başlatmadan değiştirilemediğini söyleyen satırı bulur.
grep "cannot be changed" /srv/sayfa/sunucu.log

# @example restart
#? Sunucuyu durdurup yeniden başlatır; yeniden başlatma isteyen ayarlar böylece geçerli olur.
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log restart
#? shared_buffers'ın yeni değerini yazar.
psql -Atc "SHOW shared_buffers"

# @example oncelik
#? postgresql.conf'un sonuna work_mem = '8MB' ekler.
echo "work_mem = '8MB'" >> /srv/sayfa/data/postgresql.conf
#? Aynı ayarı ALTER SYSTEM ile postgresql.auto.conf'a 16MB olarak yazar.
psql -c "ALTER SYSTEM SET work_mem = '16MB'"
#? Sunucuya ayar dosyalarını yeniden okumasını söyler; çıktısı atılır.
psql -Atc "SELECT pg_reload_conf()" > /dev/null
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? pg_file_settings ayar dosyalarındaki her satırı gösterir: hangi dosyada, kaçıncı satırda olduğunu ve uygulanıp uygulanmadığını (applied).
psql -c "SELECT sourcefile, sourceline, setting, applied FROM pg_file_settings WHERE name = 'work_mem'"
#? work_mem'in geçerli değerini yazar; postgresql.auto.conf postgresql.conf'tan sonra okunduğu için onun değeri kazanır.
psql -Atc "SHOW work_mem"

# @example pgoptions
#? PGOPTIONS ortam değişkeni bağlantı kurulurken sunucuya ayar gönderir; -c statement_timeout=2s yalnızca bu oturum için geçerlidir.
PGOPTIONS="-c statement_timeout=2s" psql -Atc "SHOW statement_timeout"

# @example yazim-hatasi
#? postgresql.conf'un sonuna adı yanlış yazılmış bir ayar (shared_bufers) ekler.
echo "shared_bufers = '1GB'" >> /srv/sayfa/data/postgresql.conf
#? pg_reload_conf() sunucuya ayar dosyalarını yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? Sunucu logunun son 3 satırını gösterir.
tail -n 3 /srv/sayfa/sunucu.log
#? pg_file_settings'te hata kolonu dolu olan satırları, yani okunamayan ayarları listeler.
psql -c "SELECT sourceline, name, error FROM pg_file_settings WHERE error IS NOT NULL"

# @example restart-hata error
#? Hatalı ayar dosyasıyla sunucuyu yeniden başlatmayı dener.
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log restart

# @example restart-hata-log
#? Sunucu logundaki son iki LOG veya FATAL satırını gösterir; sunucunun neden açılmadığı buradadır.
grep -oE "(LOG|FATAL):.*" /srv/sayfa/sunucu.log | tail -n 2
