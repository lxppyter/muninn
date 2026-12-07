# Image for the command-line examples (examples/*.sh), built by
# scripts/run-examples.mjs. It is the official postgres:19 image plus the
# PostgreSQL 18 binaries, so upgrade examples (18.6) can run pg_upgrade from a
# real 18 cluster. The image's own apt source is limited to 19; add 18.
FROM postgres:19
RUN sed -i 's/ main 19$/ main 19 18/' /etc/apt/sources.list.d/pgdg.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends postgresql-18 \
 && rm -rf /var/lib/apt/lists/*
# Operating-system users for the authentication examples (20.2, 20.9), and
# sudo so the examples, which run as postgres, can act as them.
RUN apt-get update \
 && apt-get install -y --no-install-recommends sudo \
 && rm -rf /var/lib/apt/lists/* \
 && useradd -m deploy && useradd -m ahmet && useradd -m ayse \
 && echo 'postgres ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/postgres \
 && chmod 0440 /etc/sudoers.d/postgres
