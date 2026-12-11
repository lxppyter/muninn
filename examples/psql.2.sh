# psql 2: inspecting objects with the \d family, patterns and -E.
# Market: a small schema with tables, an index, a view, a function, an extension,
# roles and grants, then psql's meta-commands that describe them.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/market/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/market/data -l /srv/market/sunucu.log -w start > /dev/null
#? market veritabanını oluşturur.
createdb market
#? SQL satırına kadar olan komutları market veritabanında çalıştırır; ON_ERROR_STOP ilk hatada durdurur.
psql -q -d market -v ON_ERROR_STOP=1 <<'SQL'
CREATE EXTENSION citext;
CREATE ROLE kasiyer LOGIN;
CREATE ROLE muhasebe NOLOGIN;
CREATE SCHEMA depo;
CREATE TABLE urunler (barkod text PRIMARY KEY, ad citext NOT NULL, fiyat numeric(8,2) NOT NULL CHECK (fiyat > 0), stok int NOT NULL DEFAULT 0);
COMMENT ON TABLE urunler IS 'Raftaki ürünler';
CREATE INDEX urunler_ad_idx ON urunler (ad);
CREATE TABLE satislar (id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, barkod text REFERENCES urunler, adet int NOT NULL);
CREATE TABLE depo.sayimlar (barkod text, sayilan int);
CREATE VIEW azalanlar AS SELECT barkod, ad, stok FROM urunler WHERE stok < 10;
CREATE FUNCTION kdvli(fiyat numeric) RETURNS numeric LANGUAGE sql IMMUTABLE RETURN round(fiyat * 1.20, 2);
INSERT INTO urunler VALUES ('869001', 'Çay 1 kg', 210, 40), ('869002', 'Şeker 5 kg', 185, 6);
GRANT SELECT, INSERT ON satislar TO kasiyer;
GRANT SELECT ON urunler TO kasiyer, muhasebe;
SQL

# @example liste
#? Bulunulan şemalardaki tabloları, view'ları ve sequence'leri listeler.
psql -d market -c '\d'
#? Yalnızca tabloları, boyutları ve açıklamalarıyla listeler.
psql -d market -c '\dt+'

# @example tablo
#? Bir tablonun kolonlarını, indekslerini, kısıtlamalarını ve ona başvuran tabloları gösterir.
psql -d market -c '\d urunler'

# @example digerleri
#? İndeksleri listeler.
psql -d market -c '\di'
#? View'ları listeler.
psql -d market -c '\dv'
#? View'ın tanımını CREATE OR REPLACE VIEW olarak gösterir.
psql -d market -c '\sv azalanlar'
#? Adı kdv ile başlayan fonksiyonları listeler; desensiz \df, citext eklentisinin onlarca fonksiyonunu da gösterirdi.
psql -d market -c '\df kdv*'
#? Fonksiyonun tanımını gösterir.
psql -d market -c '\sf kdvli'

# @example sema-rol
#? Şemaları listeler.
psql -d market -c '\dn'
#? Rolleri ve özelliklerini listeler.
psql -d market -c '\du'
#? Kurulu eklentileri listeler.
psql -d market -c '\dx'
#? Tabloların erişim yetkilerini listeler.
psql -d market -c '\dp'

# @example desen
#? Adı "sat" ile başlayan tabloları listeler.
psql -d market -c '\dt sat*'
#? depo şemasındaki tabloları listeler; search_path'te olmayan şema adıyla belirtilir.
psql -d market -c '\dt depo.*'
#? Desen verilmezse search_path dışındaki depo.sayimlar görünmez.
psql -d market -c '\dt'

# @example dconfig
#? Varsayılan değerinden farklı ayarlanmış sunucu parametrelerini listeler.
psql -d market -c '\dconfig'
#? Adında "work_mem" geçen parametreleri listeler.
psql -d market -c '\dconfig *work_mem*'

# @example gizli
#? \dn'in sunucuya gönderdiği gizli sorguyu da gösterir.
psql -d market -E -c '\dn'
