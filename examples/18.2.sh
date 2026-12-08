# 18.2 Creating a Database Cluster: initdb, run for real in the container.

# @example initdb
#? /srv/sayfa/data dizininde yeni bir veritabanı kümesi oluşturur; çıktısı kümenin locale, kodlama ve kimlik doğrulama ayarlarını gösterir.
initdb -D /srv/sayfa/data

# @example dolu-dizin error
#? Aynı dizinde ikinci kez initdb çalıştırır; dizin boş olmadığı için hata verir.
initdb -D /srv/sayfa/data

# @example scram-sifresiz error
#? Tüm bağlantılar için scram-sha-256 parola doğrulamasını ister; süper kullanıcıya parola verilmediği için hata verir.
initdb -D /srv/sayfa2/data -A scram-sha-256

# @example guvenli
#? Yeni bir veritabanı kümesi oluşturur: yerel (Unix soketi) bağlantılar için peer, TCP/IP bağlantıları için scram-sha-256 yöntemini pg_hba.conf'a yazar. Çıktısı gizlenir.
initdb -D /srv/sayfa3/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
#? pg_hba.conf'tan yorum ve boş satırları atarak yalnızca kuralları gösterir.
grep -Ev '^(#|$)' /srv/sayfa3/data/pg_hba.conf
