# Image for the command-line examples (examples/*.sh), built by
# scripts/run-examples.mjs. It is the official postgres:19 image plus the
# PostgreSQL 18 binaries, so upgrade examples (18.6) can run pg_upgrade from a
# real 18 cluster. The image's own apt source is limited to 19; add 18.
FROM postgres:19
RUN sed -i 's/ main 19$/ main 19 18/' /etc/apt/sources.list.d/pgdg.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends postgresql-18 \
 && rm -rf /var/lib/apt/lists/*
