-- 11.6 Unique Indexes
-- Cüzdan: one account per e-mail (whatever the case), one monthly budget per
-- category, and only one active card per account.

-- @example kurulum
CREATE TABLE kullanicilar (
  id     int PRIMARY KEY,
  email  text NOT NULL UNIQUE
);
SELECT indexrelid::regclass AS indeks, indisunique AS benzersiz, indisprimary AS birincil
FROM pg_index WHERE indrelid = 'kullanicilar'::regclass ORDER BY 1;

-- @example tekrar error
INSERT INTO kullanicilar VALUES (1, 'ayla@ornek.com'), (2, 'ayla@ornek.com');

-- @example buyuk-harf
INSERT INTO kullanicilar VALUES (1, 'ayla@ornek.com'), (2, 'Ayla@Ornek.com');
SELECT * FROM kullanicilar ORDER BY id;

-- @example ifade error
DELETE FROM kullanicilar WHERE id = 2;
CREATE UNIQUE INDEX kullanicilar_email_lower ON kullanicilar (lower(email));
INSERT INTO kullanicilar VALUES (3, 'AYLA@ornek.com');

-- @example butce-null
CREATE TABLE butceler (
  kullanici_id int NOT NULL,
  kategori     text,              -- NULL: genel bütçe
  limit_tl     numeric(10,2) NOT NULL,
  UNIQUE (kullanici_id, kategori)
);
INSERT INTO butceler VALUES (1, 'market', 4000), (1, NULL, 15000), (1, NULL, 9000);
SELECT * FROM butceler ORDER BY kategori NULLS FIRST, limit_tl;

-- @example nulls-not-distinct error
TRUNCATE butceler;
ALTER TABLE butceler DROP CONSTRAINT butceler_kullanici_id_kategori_key;
ALTER TABLE butceler ADD UNIQUE NULLS NOT DISTINCT (kullanici_id, kategori);
INSERT INTO butceler VALUES (1, 'market', 4000), (1, NULL, 15000), (1, NULL, 9000);

-- @example kismi
CREATE TABLE kartlar (
  id        int PRIMARY KEY,
  hesap_id  int NOT NULL,
  aktif     boolean NOT NULL
);
CREATE UNIQUE INDEX kartlar_tek_aktif ON kartlar (hesap_id) WHERE aktif;
INSERT INTO kartlar VALUES (1, 10, false), (2, 10, false), (3, 10, true);
SELECT * FROM kartlar ORDER BY id;

-- @example kismi-hata error
INSERT INTO kartlar VALUES (4, 10, true);

-- @example on-conflict
INSERT INTO butceler VALUES (1, 'market', 4500)
ON CONFLICT (kullanici_id, kategori) DO UPDATE SET limit_tl = EXCLUDED.limit_tl
RETURNING *;
