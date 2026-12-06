-- 8.19 Object Identifier Types
-- Hızlı Kargo: the DBA looks at the gonderi table through the system
-- catalogs. Every object has an OID; regclass turns names into OIDs and back.

-- @example kurulum
CREATE TABLE gonderi (
    gonderi_no  integer PRIMARY KEY,
    alici       text NOT NULL
);

-- @example regclass
SELECT 'gonderi'::regclass AS ad,
       'gonderi'::regclass::oid = (SELECT oid FROM pg_class WHERE relname = 'gonderi') AS ayni_oid;

-- @example kilitler
LOCK TABLE gonderi IN SHARE MODE;
SELECT relation::regclass AS tablo, mode AS kilit
FROM pg_locks
WHERE pid = pg_backend_pid() AND relation = 'gonderi'::regclass;

-- @example yok-hata error
SELECT 'gonderiler'::regclass;

-- @example regtype
SELECT 'int'::regtype AS int_yazinca,
       'timestamptz'::regtype AS timestamptz_yazinca,
       pg_typeof(now()) AS now_tipi;
