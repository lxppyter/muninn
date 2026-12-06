-- 18.2 Creating a Database Cluster
-- Sayfa kitapçısı moves to its own server. The DBA inspects what initdb
-- created: databases, data directory, block size, checksums, locale and
-- the authentication rules it left behind.

-- @example kume
SELECT datname, datistemplate, datallowconn,
       pg_encoding_to_char(encoding) AS kodlama, datcollate
FROM pg_database
WHERE datname IN ('postgres', 'template0', 'template1')
ORDER BY datname;

-- @example veri-dizini
SHOW data_directory;

-- @example kontrol
SELECT database_block_size, bytes_per_wal_segment, data_page_checksum_version
FROM pg_control_init();

-- @example checksum
SHOW data_checksums;
SELECT datname, checksum_failures FROM pg_stat_database WHERE datname = current_database();

-- @example siralama
CREATE TABLE yazarlar (ad text);
INSERT INTO yazarlar VALUES ('Zülfü Livaneli'), ('Çetin Altan'), ('Ahmet Ümit'), ('İlber Ortaylı'), ('Orhan Pamuk');
SELECT ad FROM yazarlar ORDER BY ad;

-- @example siralama-tr
SELECT ad FROM yazarlar ORDER BY ad COLLATE "tr-TR-x-icu";

-- @example hba
SELECT rule_number, type, database, user_name, address, auth_method
FROM pg_hba_file_rules
ORDER BY rule_number;
