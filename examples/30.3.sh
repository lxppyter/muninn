# 30.3 JIT Configuration: the jit parameters and who can change them,
# enabling JIT only for a reporting role, jit_provider pointing to a
# library that does not exist (JIT silently unavailable), a session-start
# developer option that cannot be changed inside a session, and
# jit_dump_bitcode writing LLVM bitcode files into the data directory.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/kargo/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna max_parallel_workers_per_gather = 0 ekler; paralel sorgu kapanır, planlar sade kalır.
echo "max_parallel_workers_per_gather = 0" >> /srv/kargo/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/veri -l /srv/kargo/veri.log start > /dev/null
#? kargo veritabanını oluşturur.
psql -q -c "CREATE DATABASE kargo"
#? 500.000 satırlık gonderiler tablosunu oluşturur ve VACUUM ANALYZE çalıştırır.
psql -d kargo -q -c "CREATE TABLE gonderiler (id int, sube int, kg numeric)" -c "INSERT INTO gonderiler SELECT g, g % 80, (g % 500) / 10.0 FROM generate_series(1, 500000) g" -c "VACUUM ANALYZE gonderiler"
#? Adı jit ile başlayan tüm ayarları, değerlerini ve ne zaman değiştirilebileceklerini (context) gösterir.
psql -c "SELECT name, setting, context FROM pg_settings WHERE name LIKE 'jit%' ORDER BY 1"

# @example rol
#? analiz rolünü oluşturur, ona tüm veriyi okuma hakkı verir ve ALTER ROLE ... SET ile yalnızca bu rol için jit'i açar.
psql -q -c "CREATE ROLE analiz LOGIN" -c "GRANT pg_read_all_data TO analiz" -c "ALTER ROLE analiz SET jit = on"
#? postgres oturumunda jit'in değerini ve JIT'in kullanılabilir olup olmadığını gösterir.
psql -d kargo -Atc "SELECT 'postgres: ' || current_setting('jit') || ', ' || pg_jit_available()"
#? analiz oturumunda aynısını gösterir; rolün ayarı oturum açılırken uygulanır.
psql -d kargo -U analiz -Atc "SELECT 'analiz:   ' || current_setting('jit') || ', ' || pg_jit_available()"
#? pg_db_role_setting'ten rollere atanmış ayarları gösterir.
psql -c "SELECT r.rolname, s.setconfig FROM pg_db_role_setting s JOIN pg_roles r ON r.oid = s.setrole"

# @example saglayici
# Var olmayan bir JIT sağlayıcısı: sunucu yine açılır, yalnızca JIT çalışmaz.
#? postgresql.conf'a var olmayan bir jit_provider ekler.
echo "jit_provider = 'olmayan_jit'" >> /srv/kargo/veri/postgresql.conf
#? Sunucuyu yeniden başlatır; jit_provider yalnızca sunucu başlarken okunur.
pg_ctl -D /srv/kargo/veri restart -l /srv/kargo/veri.log > /dev/null
#? jit'i açıp sağlayıcının adını ve JIT'in kullanılabilir olup olmadığını gösterir.
psql -d kargo -q -c "SET jit = on" -c "SHOW jit_provider" -c "SELECT pg_jit_available()"
#? Eşiği 0'a indirip bir sorgunun planında JIT bölümü olup olmadığını sayar.
echo "JIT bölümü: $(psql -d kargo -Atc "SET jit = on" -c "SET jit_above_cost = 0" -c "EXPLAIN SELECT sube, sum(kg) FROM gonderiler GROUP BY sube" | grep -c 'JIT:')"
#? sed ile hatalı satırı postgresql.conf'tan siler.
sed -i '/olmayan_jit/d' /srv/kargo/veri/postgresql.conf
#? Sunucuyu yeniden başlatır; jit_provider yalnızca sunucu başlarken okunur.
pg_ctl -D /srv/kargo/veri restart -l /srv/kargo/veri.log > /dev/null
#? JIT'in yeniden kullanılabilir olduğunu gösterir.
echo "geri alındıktan sonra: $(psql -d kargo -qAtc "SET jit = on" -c "SELECT pg_jit_available()")"

# @example oturum error
#? jit_debugging_support'u oturumda açmayı dener; bu ayar yalnızca bağlantı başlarken verilebilir.
psql -d kargo -c "SET jit_debugging_support = on"
#? Kutuyu 1 çıkış koduyla bitirir: kutuda hata veren bir komut olduğunu belirtir.
exit 1

# @example bitcode
#? Veri dizinindeki .bc dosyalarını sayar.
ls /srv/kargo/veri | grep -c '\.bc$'
#? jit_dump_bitcode'u açıp JIT'e giren bir sorgu çalıştırır; üretilen LLVM bitcode'u veri dizinine yazılır.
psql -d kargo -q -c "SET jit = on" -c "SET jit_above_cost = 0" -c "SET jit_dump_bitcode = on" -c "SELECT sube, sum(kg) FROM gonderiler GROUP BY sube" > /dev/null
#? Veri dizinindeki .bc dosyalarını listeler; sed dosya adındaki süreç numarasını PID.N yapar.
ls /srv/kargo/veri | grep '\.bc$' | sed -E 's/^[0-9]+\.[0-9]+/PID.N/' | sort
