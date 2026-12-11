# pg_test_fsync and pg_test_timing. Their results are measurements and
# change on every run, so the numbers are masked with N; what matters here
# is the shape of the output. This machine is a container, not a database
# server, so its numbers would mean nothing anyway.
# Kargo: the DBA checks a new disk and a new virtual machine before moving the database.

# @example fsync
#? Test dosyası WAL'ın duracağı dosya sistemine yazılmalı; -s 1 her testi 1 saniye çalıştırır.
mkdir -p /srv/kargo/pg_wal
pg_test_fsync -s 1 -f /srv/kargo/pg_wal/test.out | sed -E 's/ +[0-9]+(\.[0-9]+)? ops\/sec +[0-9]+ usecs\/op/   N ops\/sec   N usecs\/op/'

# @example timing
#? Saati 1 saniye boyunca art arda okur. Histogramın kendisi her çalıştırmada değiştiği için yalnızca özet satırları.
pg_test_timing -d 1 | grep -E "^(Testing|System clock|Average|TSC)" | sed -E 's/[0-9]+\.[0-9]+ ns/N ns/'
