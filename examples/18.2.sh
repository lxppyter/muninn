# 18.2 Creating a Database Cluster: initdb, run for real in the container.

# @example initdb
initdb -D /srv/sayfa/data

# @example dolu-dizin error
initdb -D /srv/sayfa/data

# @example scram-sifresiz error
initdb -D /srv/sayfa2/data -A scram-sha-256

# @example guvenli
initdb -D /srv/sayfa3/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
grep -Ev '^(#|$)' /srv/sayfa3/data/pg_hba.conf
