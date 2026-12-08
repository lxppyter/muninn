# 30.4 JIT Extensibility: where the LLVM bitcode used for inlining lives
# ($pkglibdir/bitcode), the bitcode of PostgreSQL's own functions
# (postgres/ and postgres.index.bc), an extension's bitcode (pg_trgm),
# a JIT query with inlining that uses the extension's operator, and the
# provider library llvmjit.so named by jit_provider.

# @example dizin
#? pg_config --pkglibdir ile PostgreSQL'in kütüphane dizinini LIB değişkenine saklar.
LIB=$(pg_config --pkglibdir)
#? Bu dizini yazar.
echo "pkglibdir: $LIB"
#? bitcode dizininde postgres ve bazı eklentilerin klasörlerini ve dizin dosyalarını (.index.bc) listeler; satır içi yerleştirme (inlining) bu dosyaları kullanır.
ls "$LIB/bitcode" | grep -E '^(postgres|pg_trgm|cube|hstore)(\.index\.bc)?$'
#? postgres klasöründeki .bc dosyalarını sayar; 100'den fazlaysa 100+ yazar.
echo "postgres altında $(find "$LIB/bitcode/postgres" -name '*.bc' | wc -l | awk '{print ($1 > 100) ? "100+" : $1}') .bc dosyası"
#? pg_trgm eklentisinin .bc dosyalarını, kütüphane dizinine göre yollarıyla listeler.
find "$LIB/bitcode/pg_trgm" -name '*.bc' | sed "s|$LIB/||" | sort

# @example eklenti
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/patili/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna max_parallel_workers_per_gather = 0 ekler; paralel sorgu kapanır, planlar sade kalır.
echo "max_parallel_workers_per_gather = 0" >> /srv/patili/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/patili/veri -l /srv/patili/veri.log start > /dev/null
#? patili veritabanını oluşturur.
psql -q -c "CREATE DATABASE patili"
#? pg_trgm eklentisini kurar, 200.000 satırlık hayvanlar tablosunu oluşturur ve VACUUM ANALYZE çalıştırır.
psql -d patili -q -c "CREATE EXTENSION pg_trgm" -c "CREATE TABLE hayvanlar (ad text)" -c "INSERT INTO hayvanlar SELECT 'Pamuk ' || g FROM generate_series(1, 200000) g" -c "VACUUM ANALYZE hayvanlar"
#? Eşikleri 0'a indirip pg_trgm'in % (benzerlik) operatörünü kullanan bir sorgunun planındaki JIT bölümünü gösterir.
psql -d patili -Atc "SET jit = on" -c "SET jit_above_cost = 0" -c "SET jit_inline_above_cost = 0" -c "EXPLAIN (ANALYZE, TIMING OFF, BUFFERS OFF) SELECT count(*) FROM hayvanlar WHERE ad % 'Pamuk 12'" | sed -n '/JIT:/,/Options/p'

# @example saglayici
#? Kullanılan JIT sağlayıcısının adını gösterir.
psql -d patili -Atc "SHOW jit_provider"
#? Kütüphane dizininde llvmjit ile başlayan dosyaları listeler; sağlayıcı bir paylaşılan kütüphanedir.
ls "$(pg_config --pkglibdir)" | grep '^llvmjit'
