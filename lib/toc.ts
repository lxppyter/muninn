// Table of contents, in the same order as the official PostgreSQL 19 docs.
// `docs` is the page name under https://www.postgresql.org/docs/current/
// A section with `ready: true` has a page on this site.

export const DOCS_BASE = "https://www.postgresql.org/docs/current/";

export interface Section {
  id: string; // "4.1"
  title: string; // official English title
  tr: string; // Turkish title
  docs: string;
  ready?: boolean;
}

export interface Chapter {
  no: number | string; // "II" for the Reference part's unnumbered chapters
  title: string;
  tr: string;
  upper?: string; // breadcrumb text when an English word needs a dotless I
  docs: string;
  sections?: Section[];
}

export interface Part {
  id: string;
  title: string;
  tr: string;
  docs: string;
  chapters: Chapter[];
}

export const PARTS: Part[] = [
  {
    id: "II",
    title: "The SQL Language",
    tr: "SQL Dili",
    docs: "sql.html",
    chapters: [
      {
        no: 4,
        title: "SQL Syntax",
        tr: "SQL Sözdizimi",
        docs: "sql-syntax.html",
        sections: [
          { id: "4.0", title: "Reading the SQL Examples", tr: "SQL Kutularını Okumak", docs: "sql-syntax.html", ready: true },
          { id: "4.1", title: "Lexical Structure", tr: "Sözcüksel Yapı", docs: "sql-syntax-lexical.html", ready: true },
          { id: "4.2", title: "Value Expressions", tr: "Değer İfadeleri", docs: "sql-expressions.html", ready: true },
          { id: "4.3", title: "Calling Functions", tr: "Fonksiyon Çağırma", docs: "sql-syntax-calling-funcs.html", ready: true },
        ],
      },
      {
        no: 5,
        title: "Data Definition",
        tr: "Veri Tanımlama",
        docs: "ddl.html",
        sections: [
          { id: "5.1", title: "Table Basics", tr: "Tablo Temelleri", docs: "ddl-basics.html", ready: true },
          { id: "5.2", title: "Default Values", tr: "Varsayılan Değerler", docs: "ddl-default.html", ready: true },
          { id: "5.3", title: "Identity Columns", tr: "Kimlik Kolonları", docs: "ddl-identity-columns.html", ready: true },
          { id: "5.4", title: "Generated Columns", tr: "Üretilen Kolonlar", docs: "ddl-generated-columns.html", ready: true },
          { id: "5.5", title: "Constraints", tr: "Kısıtlar", docs: "ddl-constraints.html", ready: true },
          { id: "5.6", title: "System Columns", tr: "Sistem Kolonları", docs: "ddl-system-columns.html", ready: true },
          { id: "5.7", title: "Temporal Tables", tr: "Zamansal Tablolar", docs: "ddl-temporal-tables.html", ready: true },
          { id: "5.8", title: "Modifying Tables", tr: "Tabloları Değiştirme", docs: "ddl-alter.html", ready: true },
          { id: "5.9", title: "Privileges", tr: "Yetkiler", docs: "ddl-priv.html", ready: true },
          { id: "5.10", title: "Row Security Policies", tr: "Satır Güvenliği Politikaları", docs: "ddl-rowsecurity.html", ready: true },
          { id: "5.11", title: "Schemas", tr: "Şemalar", docs: "ddl-schemas.html", ready: true },
          { id: "5.12", title: "Inheritance", tr: "Kalıtım", docs: "ddl-inherit.html", ready: true },
          { id: "5.13", title: "Table Partitioning", tr: "Tablo Bölümleme", docs: "ddl-partitioning.html", ready: true },
          { id: "5.14", title: "Foreign Data", tr: "Dış Veri", docs: "ddl-foreign-data.html", ready: true },
          { id: "5.15", title: "Other Database Objects", tr: "Diğer Veritabanı Nesneleri", docs: "ddl-others.html", ready: true },
          { id: "5.16", title: "Dependency Tracking", tr: "Bağımlılık Takibi", docs: "ddl-depend.html", ready: true },
        ],
      },
      {
        no: 6,
        title: "Data Manipulation",
        tr: "Veri İşleme",
        docs: "dml.html",
        sections: [
          { id: "6.1", title: "Inserting Data", tr: "Veri Eklemek", docs: "dml-insert.html", ready: true },
          { id: "6.2", title: "Updating Data", tr: "Veriyi Güncellemek", docs: "dml-update.html", ready: true },
          { id: "6.3", title: "Deleting Data", tr: "Veri Silmek", docs: "dml-delete.html", ready: true },
          { id: "6.4", title: "Returning Data from Modified Rows", tr: "Değişen Satırlardan Veri Döndürmek", docs: "dml-returning.html", ready: true },
        ],
      },
      {
        no: 7,
        title: "Queries",
        tr: "Sorgular",
        docs: "queries.html",
        sections: [
          { id: "7.1", title: "Overview", tr: "Genel Bakış", docs: "queries-overview.html", ready: true },
          { id: "7.2", title: "Table Expressions", tr: "Tablo İfadeleri", docs: "queries-table-expressions.html", ready: true },
          { id: "7.3", title: "Select Lists", tr: "Seçim Listeleri", docs: "queries-select-lists.html", ready: true },
          { id: "7.4", title: "Combining Queries (UNION, INTERSECT, EXCEPT)", tr: "Sorguları Birleştirmek (UNION, INTERSECT, EXCEPT)", docs: "queries-union.html", ready: true },
          { id: "7.5", title: "Sorting Rows (ORDER BY)", tr: "Satırları Sıralamak (ORDER BY)", docs: "queries-order.html", ready: true },
          { id: "7.6", title: "LIMIT and OFFSET", tr: "LIMIT ve OFFSET", docs: "queries-limit.html", ready: true },
          { id: "7.7", title: "VALUES Lists", tr: "VALUES Listeleri", docs: "queries-values.html", ready: true },
          { id: "7.8", title: "WITH Queries (Common Table Expressions)", tr: "WITH Sorguları (Ortak Tablo İfadeleri)", docs: "queries-with.html", ready: true },
        ],
      },
      {
        no: 8,
        title: "Data Types",
        tr: "Veri Tipleri",
        docs: "datatype.html",
        sections: [
          { id: "8.0", title: "Overview: Choosing a Type", tr: "Genel Bakış: Hangi Tip?", docs: "datatype.html", ready: true },
          { id: "8.1", title: "Numeric Types", tr: "Sayısal Tipler", docs: "datatype-numeric.html", ready: true },
          { id: "8.2", title: "Monetary Types", tr: "Parasal Tipler", docs: "datatype-money.html", ready: true },
          { id: "8.3", title: "Character Types", tr: "Karakter Tipleri", docs: "datatype-character.html", ready: true },
          { id: "8.4", title: "Binary Data Types", tr: "İkili Veri Tipleri", docs: "datatype-binary.html", ready: true },
          { id: "8.5", title: "Date/Time Types", tr: "Tarih ve Saat Tipleri", docs: "datatype-datetime.html", ready: true },
          { id: "8.6", title: "Boolean Type", tr: "Boolean Tipi", docs: "datatype-boolean.html", ready: true },
          { id: "8.7", title: "Enumerated Types", tr: "Sıralı Liste (Enum) Tipleri", docs: "datatype-enum.html", ready: true },
          { id: "8.8", title: "Geometric Types", tr: "Geometrik Tipler", docs: "datatype-geometric.html", ready: true },
          { id: "8.9", title: "Network Address Types", tr: "Ağ Adresi Tipleri", docs: "datatype-net-types.html", ready: true },
          { id: "8.10", title: "Bit String Types", tr: "Bit Dizisi Tipleri", docs: "datatype-bit.html", ready: true },
          { id: "8.11", title: "Text Search Types", tr: "Metin Arama Tipleri", docs: "datatype-textsearch.html", ready: true },
          { id: "8.12", title: "UUID Type", tr: "UUID Tipi", docs: "datatype-uuid.html", ready: true },
          { id: "8.13", title: "XML Type", tr: "XML Tipi", docs: "datatype-xml.html", ready: true },
          { id: "8.14", title: "JSON Types", tr: "JSON Tipleri", docs: "datatype-json.html", ready: true },
          { id: "8.15", title: "Arrays", tr: "Diziler", docs: "arrays.html", ready: true },
          { id: "8.16", title: "Composite Types", tr: "Bileşik Tipler", docs: "rowtypes.html", ready: true },
          { id: "8.17", title: "Range Types", tr: "Aralık Tipleri", docs: "rangetypes.html", ready: true },
          { id: "8.18", title: "Domain Types", tr: "Domain Tipleri", docs: "domains.html", ready: true },
          { id: "8.19", title: "Object Identifier Types", tr: "Nesne Tanımlayıcı (OID) Tipleri", docs: "datatype-oid.html", ready: true },
          { id: "8.20", title: "pg_lsn Type", tr: "pg_lsn Tipi", docs: "datatype-pg-lsn.html", ready: true },
          { id: "8.21", title: "Pseudo-Types", tr: "Sözde Tipler", docs: "datatype-pseudo.html", ready: true },
        ],
      },
      {
        no: 9,
        title: "Functions and Operators",
        tr: "Fonksiyonlar ve Operatörler",
        docs: "functions.html",
        sections: [
          { id: "9.0", title: "Overview: Which Functions?", tr: "Genel Bakış: Hangi Fonksiyonlar?", docs: "functions.html", ready: true },
          { id: "9.1", title: "Logical Operators", tr: "Mantıksal Operatörler", docs: "functions-logical.html", ready: true },
          { id: "9.2", title: "Comparison Functions and Operators", tr: "Karşılaştırma Fonksiyonları ve Operatörleri", docs: "functions-comparison.html", ready: true },
          { id: "9.3", title: "Mathematical Functions and Operators", tr: "Matematik Fonksiyonları ve Operatörleri", docs: "functions-math.html", ready: true },
          { id: "9.4", title: "String Functions and Operators", tr: "Metin Fonksiyonları ve Operatörleri", docs: "functions-string.html", ready: true },
          { id: "9.7", title: "Pattern Matching", tr: "Desen Eşleme", docs: "functions-matching.html", ready: true },
          { id: "9.8", title: "Data Type Formatting Functions", tr: "Biçimlendirme Fonksiyonları", docs: "functions-formatting.html", ready: true },
          { id: "9.9", title: "Date/Time Functions and Operators", tr: "Tarih ve Saat Fonksiyonları", docs: "functions-datetime.html", ready: true },
          { id: "9.17", title: "JSON Functions and Operators", tr: "JSON Fonksiyonları ve Operatörleri", docs: "functions-json.html", ready: true },
          { id: "9.18", title: "Sequence Manipulation Functions", tr: "Sequence Fonksiyonları", docs: "functions-sequence.html", ready: true },
          { id: "9.19", title: "Conditional Expressions", tr: "Koşul İfadeleri", docs: "functions-conditional.html", ready: true },
          { id: "9.22", title: "Aggregate Functions", tr: "Toplama (Aggregate) Fonksiyonları", docs: "functions-aggregate.html", ready: true },
          { id: "9.23", title: "Window Functions", tr: "Pencere (Window) Fonksiyonları", docs: "functions-window.html", ready: true },
          { id: "9.25", title: "Subquery Expressions", tr: "Alt Sorgu İfadeleri", docs: "functions-subquery.html", ready: true },
          { id: "9.26", title: "Row and Array Comparisons", tr: "Satır ve Dizi Karşılaştırmaları", docs: "functions-comparisons.html", ready: true },
          { id: "9.27", title: "Set Returning Functions", tr: "Küme Döndüren Fonksiyonlar", docs: "functions-srf.html", ready: true },
          { id: "9.28", title: "System Information Functions and Operators", tr: "Sistem Bilgisi Fonksiyonları", docs: "functions-info.html", ready: true },
          { id: "9.29", title: "System Administration Functions", tr: "Sistem Yönetimi Fonksiyonları", docs: "functions-admin.html", ready: true },
        ],
      },
      {
        no: 10,
        title: "Type Conversion",
        tr: "Tip Dönüşümü",
        docs: "typeconv.html",
        sections: [
          { id: "10.1", title: "Overview", tr: "Genel Bakış", docs: "typeconv-overview.html", ready: true },
          { id: "10.3", title: "Functions", tr: "Fonksiyonlar", docs: "typeconv-func.html", ready: true },
          { id: "10.4", title: "Value Storage", tr: "Değer Saklama", docs: "typeconv-query.html", ready: true },
          { id: "10.5", title: "UNION, CASE, and Related Constructs", tr: "UNION, CASE ve Benzerleri", docs: "typeconv-union-case.html", ready: true },
        ],
      },
      {
        no: 11,
        title: "Indexes",
        tr: "İndeksler",
        docs: "indexes.html",
        sections: [
          { id: "11.1", title: "Introduction", tr: "Giriş", docs: "indexes-intro.html", ready: true },
          { id: "11.2", title: "Index Types", tr: "İndeks Tipleri", docs: "indexes-types.html", ready: true },
          { id: "11.3", title: "Multicolumn Indexes", tr: "Çok Kolonlu İndeksler", docs: "indexes-multicolumn.html", ready: true },
          { id: "11.4", title: "Indexes and ORDER BY", tr: "İndeksler ve ORDER BY", docs: "indexes-ordering.html", ready: true },
          { id: "11.5", title: "Combining Multiple Indexes", tr: "Birden Çok İndeksi Birleştirmek", docs: "indexes-bitmap-scans.html", ready: true },
          { id: "11.6", title: "Unique Indexes", tr: "Benzersiz İndeksler", docs: "indexes-unique.html", ready: true },
          { id: "11.7", title: "Indexes on Expressions", tr: "İfade İndeksleri", docs: "indexes-expressional.html", ready: true },
          { id: "11.8", title: "Partial Indexes", tr: "Kısmi İndeksler", docs: "indexes-partial.html", ready: true },
          { id: "11.9", title: "Index-Only Scans and Covering Indexes", tr: "Yalnızca İndeks Taraması ve Kapsayan İndeksler", docs: "indexes-index-only-scans.html", ready: true },
          { id: "11.10", title: "Operator Classes and Operator Families", tr: "Operatör Sınıfları ve Aileleri", docs: "indexes-opclass.html", ready: true },
          { id: "11.12", title: "Examining Index Usage", tr: "İndeks Kullanımını İncelemek", docs: "indexes-examine.html", ready: true },
        ],
      },
      {
        no: 12,
        title: "Full Text Search",
        tr: "Tam Metin Arama",
        docs: "textsearch.html",
        sections: [
          { id: "12.1", title: "Introduction", tr: "Giriş", docs: "textsearch-intro.html", ready: true },
          { id: "12.2", title: "Tables and Indexes", tr: "Tablolar ve İndeksler", docs: "textsearch-tables.html", ready: true },
          { id: "12.3", title: "Controlling Text Search", tr: "Aramayı Kontrol Etmek", docs: "textsearch-controls.html", ready: true },
          { id: "12.4", title: "Additional Features", tr: "Ek Özellikler", docs: "textsearch-features.html", ready: true },
          { id: "12.6", title: "Dictionaries", tr: "Sözlükler", docs: "textsearch-dictionaries.html", ready: true },
          { id: "12.8", title: "Testing and Debugging Text Search", tr: "Test ve Hata Ayıklama", docs: "textsearch-debugging.html", ready: true },
          { id: "12.9", title: "Preferred Index Types for Text Search", tr: "Metin Arama için İndeks Tipleri", docs: "textsearch-indexes.html", ready: true },
        ],
      },
      {
        no: 13,
        title: "Concurrency Control",
        tr: "Eşzamanlılık Kontrolü",
        docs: "mvcc.html",
        sections: [
          { id: "13.1", title: "Introduction", tr: "Giriş", docs: "mvcc-intro.html", ready: true },
          { id: "13.2", title: "Transaction Isolation", tr: "İşlem İzolasyonu", docs: "transaction-iso.html", ready: true },
          { id: "13.3", title: "Explicit Locking", tr: "Açık Kilitleme", docs: "explicit-locking.html", ready: true },
          { id: "13.4", title: "Data Consistency Checks at the Application Level", tr: "Uygulama Düzeyinde Tutarlılık Kontrolleri", docs: "applevel-consistency.html", ready: true },
          { id: "13.5", title: "Serialization Failure Handling", tr: "Serileştirme Hatalarını Ele Almak", docs: "mvcc-serialization-failure-handling.html", ready: true },
        ],
      },
      {
        no: 14,
        title: "Performance Tips",
        tr: "Performans İpuçları",
        docs: "performance-tips.html",
        sections: [
          { id: "14.1", title: "Using EXPLAIN", tr: "EXPLAIN Kullanımı", docs: "using-explain.html", ready: true },
          { id: "14.2", title: "Statistics Used by the Planner", tr: "Planlayıcının Kullandığı İstatistikler", docs: "planner-stats.html", ready: true },
          { id: "14.4", title: "Populating a Database", tr: "Veritabanını Doldurmak", docs: "populate.html", ready: true },
          { id: "14.5", title: "Non-Durable Settings", tr: "Dayanıklılığı Azaltan Ayarlar", docs: "non-durability.html", ready: true },
        ],
      },
      {
        no: 15,
        title: "Parallel Query",
        tr: "Paralel Sorgu",
        docs: "parallel-query.html",
        sections: [
          { id: "15.1", title: "How Parallel Query Works", tr: "Paralel Sorgu Nasıl Çalışır", docs: "how-parallel-query-works.html", ready: true },
          { id: "15.2", title: "When Can Parallel Query Be Used?", tr: "Paralel Sorgu Ne Zaman Kullanılabilir?", docs: "when-can-parallel-query-be-used.html", ready: true },
          { id: "15.3", title: "Parallel Plans", tr: "Paralel Planlar", docs: "parallel-plans.html", ready: true },
          { id: "15.4", title: "Parallel Safety", tr: "Paralel Güvenlik", docs: "parallel-safety.html", ready: true },
        ],
      },
    ],
  },
  {
    id: "III",
    title: "Server Administration",
    tr: "Sunucu Yönetimi",
    docs: "admin.html",
    chapters: [
      {
        no: 18,
        title: "Server Setup and Operation",
        tr: "Sunucu Kurulumu ve İşletimi",
        docs: "runtime.html",
        sections: [
          { id: "18.0", title: "Reading the Command-Line Examples", tr: "Komut Satırını Okumak", docs: "app-psql.html", ready: true },
          { id: "18.2", title: "Creating a Database Cluster", tr: "Veritabanı Kümesi Oluşturmak", docs: "creating-cluster.html", ready: true },
          { id: "18.3", title: "Starting the Database Server", tr: "Sunucuyu Başlatmak", docs: "server-start.html", ready: true },
          { id: "18.4", title: "Managing Kernel Resources", tr: "Çekirdek Kaynaklarını Yönetmek", docs: "kernel-resources.html", ready: true },
          { id: "18.5", title: "Shutting Down the Server", tr: "Sunucuyu Kapatmak", docs: "server-shutdown.html", ready: true },
          { id: "18.6", title: "Upgrading a PostgreSQL Cluster", tr: "PostgreSQL Kümesini Yükseltmek", docs: "upgrading.html", ready: true },
          { id: "18.9", title: "Secure TCP/IP Connections with SSL", tr: "SSL ile Güvenli TCP/IP Bağlantıları", docs: "ssl-tcp.html", ready: true },
        ],
      },
      {
        no: 19,
        title: "Server Configuration",
        tr: "Sunucu Yapılandırması",
        docs: "runtime-config.html",
        sections: [
          { id: "19.1", title: "Setting Parameters", tr: "Parametreleri Ayarlamak", docs: "config-setting.html", ready: true },
          { id: "19.2", title: "File Locations", tr: "Dosya Konumları", docs: "runtime-config-file-locations.html", ready: true },
          { id: "19.3", title: "Connections and Authentication", tr: "Bağlantılar ve Kimlik Doğrulama", docs: "runtime-config-connection.html", ready: true },
          { id: "19.4", title: "Resource Consumption", tr: "Kaynak Tüketimi", docs: "runtime-config-resource.html", ready: true },
          { id: "19.5", title: "Write Ahead Log", tr: "WAL Ayarları", docs: "runtime-config-wal.html", ready: true },
          { id: "19.6", title: "Replication", tr: "Replikasyon Ayarları", docs: "runtime-config-replication.html", ready: true },
          { id: "19.7", title: "Query Planning", tr: "Sorgu Planlama", docs: "runtime-config-query.html", ready: true },
          { id: "19.8", title: "Error Reporting and Logging", tr: "Hata Raporlama ve Loglama", docs: "runtime-config-logging.html", ready: true },
          { id: "19.9", title: "Run-time Statistics", tr: "Çalışma Zamanı İstatistikleri", docs: "runtime-config-statistics.html", ready: true },
          { id: "19.10", title: "Vacuuming", tr: "Vacuum Ayarları", docs: "runtime-config-vacuum.html", ready: true },
          { id: "19.11", title: "Client Connection Defaults", tr: "İstemci Bağlantı Varsayılanları", docs: "runtime-config-client.html", ready: true },
          { id: "19.12", title: "Lock Management", tr: "Kilit Yönetimi", docs: "runtime-config-locks.html", ready: true },
        ],
      },
      {
        no: 20,
        title: "Client Authentication",
        tr: "İstemci Kimlik Doğrulama",
        docs: "client-authentication.html",
        sections: [
          { id: "20.1", title: "The pg_hba.conf File", tr: "pg_hba.conf Dosyası", docs: "auth-pg-hba-conf.html", ready: true },
          { id: "20.2", title: "User Name Maps", tr: "Kullanıcı Adı Eşlemeleri", docs: "auth-username-maps.html", ready: true },
          { id: "20.5", title: "Password Authentication", tr: "Parola ile Doğrulama", docs: "auth-password.html", ready: true },
          { id: "20.9", title: "Peer Authentication", tr: "Peer Doğrulama", docs: "auth-peer.html", ready: true },
          { id: "20.11", title: "Certificate Authentication", tr: "Sertifika ile Doğrulama", docs: "auth-cert.html", ready: true },
          { id: "20.15", title: "Authentication Problems", tr: "Doğrulama Sorunları", docs: "client-authentication-problems.html", ready: true },
        ],
      },
      {
        no: 21,
        title: "Database Roles",
        tr: "Veritabanı Rolleri",
        docs: "user-manag.html",
        sections: [
          { id: "21.1", title: "Database Roles", tr: "Veritabanı Rolleri", docs: "database-roles.html", ready: true },
          { id: "21.2", title: "Role Attributes", tr: "Rol Özellikleri", docs: "role-attributes.html", ready: true },
          { id: "21.3", title: "Role Membership", tr: "Rol Üyeliği", docs: "role-membership.html", ready: true },
          { id: "21.4", title: "Dropping Roles", tr: "Rolleri Silmek", docs: "role-removal.html", ready: true },
          { id: "21.5", title: "Predefined Roles", tr: "Ön Tanımlı Roller", docs: "predefined-roles.html", ready: true },
          { id: "21.6", title: "Function Security", tr: "Fonksiyon Güvenliği", docs: "perm-functions.html", ready: true },
        ],
      },
      {
        no: 22,
        title: "Managing Databases",
        tr: "Veritabanlarını Yönetmek",
        docs: "managing-databases.html",
        sections: [
          { id: "22.2", title: "Creating a Database", tr: "Veritabanı Oluşturmak", docs: "manage-ag-createdb.html", ready: true },
          { id: "22.3", title: "Template Databases", tr: "Şablon Veritabanları", docs: "manage-ag-templatedbs.html", ready: true },
          { id: "22.5", title: "Destroying a Database", tr: "Veritabanını Silmek", docs: "manage-ag-dropdb.html", ready: true },
          { id: "22.6", title: "Tablespaces", tr: "Tablespace'ler", docs: "manage-ag-tablespaces.html", ready: true },
        ],
      },
      {
        no: 23,
        title: "Localization",
        tr: "Yerelleştirme",
        docs: "charset.html",
        sections: [
          { id: "23.1.1", title: "Overview", tr: "Locale'e Genel Bakış", docs: "locale.html#LOCALE-OVERVIEW", ready: true },
          { id: "23.1.2", title: "Behavior", tr: "Locale Neyi Etkiler", docs: "locale.html#LOCALE-BEHAVIOR", ready: true },
          { id: "23.1.4", title: "Locale Providers", tr: "Locale Sağlayıcıları", docs: "locale.html#LOCALE-PROVIDERS", ready: true },
          { id: "23.2.1", title: "Concepts", tr: "Collation Kavramları", docs: "collation.html#COLLATION-CONCEPTS", ready: true },
          { id: "23.2.2", title: "Managing Collations", tr: "Collation Yönetimi", docs: "collation.html#COLLATION-MANAGING", ready: true },
          { id: "23.2.3", title: "ICU Custom Collations", tr: "ICU Özel Collation'ları", docs: "collation.html#ICU-CUSTOM-COLLATIONS", ready: true },
          { id: "23.3", title: "Character Set Support", tr: "Karakter Kümeleri", docs: "multibyte.html", ready: true },
        ],
      },
      {
        no: 24,
        title: "Routine Database Maintenance Tasks",
        tr: "Rutin Bakım İşleri",
        docs: "maintenance.html",
        sections: [
          { id: "24.1.2", title: "Recovering Disk Space", tr: "Vakum ve Disk Alanı", docs: "routine-vacuuming.html#VACUUM-FOR-SPACE-RECOVERY", ready: true },
          { id: "24.1.3", title: "Updating Planner Statistics", tr: "Planlayıcı İstatistikleri", docs: "routine-vacuuming.html#VACUUM-FOR-STATISTICS", ready: true },
          { id: "24.1.4", title: "Updating the Visibility Map", tr: "Visibility Map", docs: "routine-vacuuming.html#VACUUM-FOR-VISIBILITY-MAP", ready: true },
          { id: "24.1.5", title: "Preventing Transaction ID Wraparound Failures", tr: "Transaction ID Wraparound", docs: "routine-vacuuming.html#VACUUM-FOR-WRAPAROUND", ready: true },
          { id: "24.1.6", title: "The Autovacuum Daemon", tr: "Autovacuum", docs: "routine-vacuuming.html#AUTOVACUUM", ready: true },
          { id: "24.2", title: "Routine Reindexing", tr: "Rutin Reindex", docs: "routine-reindex.html", ready: true },
          { id: "24.3", title: "Log File Maintenance", tr: "Log Dosyası Bakımı", docs: "logfile-maintenance.html", ready: true },
        ],
      },
      {
        no: 25,
        title: "Backup and Restore",
        tr: "Yedekleme ve Geri Yükleme",
        docs: "backup.html",
        sections: [
          { id: "25.1", title: "SQL Dump", tr: "SQL Dump: pg_dump ve pg_restore", docs: "backup-dump.html", ready: true },
          { id: "25.3.1", title: "Setting Up WAL Archiving", tr: "WAL Arşivleme", docs: "continuous-archiving.html#BACKUP-ARCHIVING-WAL", ready: true },
          { id: "25.3.2", title: "Making a Base Backup", tr: "Base Backup Almak", docs: "continuous-archiving.html#BACKUP-BASE-BACKUP", ready: true },
          { id: "25.3.3", title: "Making an Incremental Backup", tr: "Artımlı Yedek", docs: "continuous-archiving.html#BACKUP-INCREMENTAL-BACKUP", ready: true },
          { id: "25.3.5", title: "Recovering Using a Continuous Archive Backup", tr: "Zamanda Geri Dönüş (PITR)", docs: "continuous-archiving.html#BACKUP-PITR-RECOVERY", ready: true },
        ],
      },
      {
        no: 26,
        title: "High Availability, Load Balancing, and Replication",
        tr: "Yüksek Erişilebilirlik, Yük Dengeleme ve Replikasyon",
        docs: "high-availability.html",
        sections: [
          { id: "26.2.5", title: "Streaming Replication", tr: "Streaming Replikasyon", docs: "warm-standby.html#STREAMING-REPLICATION", ready: true },
          { id: "26.2.6", title: "Replication Slots", tr: "Replikasyon Slotları", docs: "warm-standby.html#STREAMING-REPLICATION-SLOTS", ready: true },
          { id: "26.2.8", title: "Synchronous Replication", tr: "Senkron Replikasyon", docs: "warm-standby.html#SYNCHRONOUS-REPLICATION", ready: true },
          { id: "26.2.9", title: "Read-Your-Writes Consistency", tr: "Kendi Yazdığını Okumak", docs: "warm-standby.html#READ-YOUR-WRITES-CONSISTENCY", ready: true },
          { id: "26.3", title: "Failover", tr: "Failover", docs: "warm-standby-failover.html", ready: true },
          { id: "26.4", title: "Hot Standby", tr: "Hot Standby", docs: "hot-standby.html", ready: true },
        ],
      },
      {
        no: 27,
        title: "Monitoring Database Activity",
        tr: "Veritabanı Etkinliğini İzleme",
        docs: "monitoring.html",
        sections: [
          { id: "27.1", title: "Standard Unix Tools", tr: "Standart Unix Araçları", docs: "monitoring-ps.html", ready: true },
          { id: "27.2.2", title: "Viewing Statistics", tr: "İstatistikleri Görmek", docs: "monitoring-stats.html#MONITORING-STATS-VIEWS", ready: true },
          { id: "27.2.3", title: "pg_stat_activity", tr: "pg_stat_activity", docs: "monitoring-stats.html#MONITORING-PG-STAT-ACTIVITY-VIEW", ready: true },
          { id: "27.2.7", title: "pg_stat_recovery", tr: "pg_stat_recovery", docs: "monitoring-stats.html#MONITORING-PG-STAT-RECOVERY-VIEW", ready: true },
          { id: "27.2.14", title: "pg_stat_io", tr: "pg_stat_io", docs: "monitoring-stats.html#MONITORING-PG-STAT-IO-VIEW", ready: true },
          { id: "27.2.19", title: "pg_stat_database", tr: "pg_stat_database", docs: "monitoring-stats.html#MONITORING-PG-STAT-DATABASE-VIEW", ready: true },
          { id: "27.2.21", title: "pg_stat_all_tables", tr: "Tablo ve İndeks İstatistikleri", docs: "monitoring-stats.html#MONITORING-PG-STAT-ALL-TABLES-VIEW", ready: true },
          { id: "27.3", title: "Viewing Locks", tr: "Kilitleri Görmek", docs: "monitoring-locks.html", ready: true },
          { id: "27.4", title: "Progress Reporting", tr: "İlerleme Raporları", docs: "progress-reporting.html", ready: true },
          { id: "27.6", title: "Monitoring Disk Usage", tr: "Disk Kullanımı", docs: "diskusage.html", ready: true },
        ],
      },
      {
        no: 28,
        title: "Reliability and the Write-Ahead Log",
        tr: "Güvenilirlik ve WAL",
        docs: "wal.html",
        sections: [
          { id: "28.2", title: "Data Checksums", tr: "Veri Checksum'ları", docs: "checksums.html", ready: true },
          { id: "28.3", title: "Write-Ahead Logging (WAL)", tr: "Write-Ahead Logging (WAL)", docs: "wal-intro.html", ready: true },
          { id: "28.4", title: "Asynchronous Commit", tr: "Asenkron Commit", docs: "wal-async-commit.html", ready: true },
          { id: "28.5", title: "WAL Configuration", tr: "WAL Yapılandırması", docs: "wal-configuration.html", ready: true },
          { id: "28.6", title: "WAL Internals", tr: "WAL'ın İç Yapısı", docs: "wal-internals.html", ready: true },
        ],
      },
      {
        no: 29,
        title: "Logical Replication",
        tr: "Mantıksal Replikasyon",
        docs: "logical-replication.html",
        sections: [
          { id: "29.1", title: "Publication", tr: "Yayın", docs: "logical-replication-publication.html", ready: true },
          { id: "29.2", title: "Subscription", tr: "Abonelik", docs: "logical-replication-subscription.html", ready: true },
          { id: "29.4", title: "Row Filters", tr: "Satır Filtreleri", docs: "logical-replication-row-filter.html", ready: true },
          { id: "29.5", title: "Column Lists", tr: "Kolon Listeleri", docs: "logical-replication-col-lists.html", ready: true },
          { id: "29.7", title: "Replicating Sequences", tr: "Sekans Replikasyonu", docs: "logical-replication-sequences.html", ready: true },
          { id: "29.8", title: "Conflicts", tr: "Çakışmalar", docs: "logical-replication-conflicts.html", ready: true },
          { id: "29.11", title: "Monitoring", tr: "İzleme", docs: "logical-replication-monitoring.html", ready: true },
        ],
      },
      {
        no: 30,
        title: "Just-in-Time Compilation (JIT)",
        tr: "Anında Derleme (JIT)",
        docs: "jit.html",
        sections: [
          { id: "30.1", title: "What Is JIT compilation?", tr: "JIT Nedir", docs: "jit-reason.html", ready: true },
          { id: "30.2", title: "When to JIT?", tr: "JIT Ne Zaman Kullanılır", docs: "jit-decision.html", ready: true },
          { id: "30.3", title: "Configuration", tr: "JIT Ayarları", docs: "jit-configuration.html", ready: true },
          { id: "30.4", title: "Extensibility", tr: "Genişletilebilirlik", docs: "jit-extensibility.html", ready: true },
        ],
      },
    ],
  },
  {
    id: "V",
    title: "Server Programming",
    tr: "Sunucu Programlama",
    docs: "server-programming.html",
    chapters: [
      {
        no: 36,
        title: "Extending SQL",
        tr: "SQL'i Genişletmek",
        docs: "extend.html",
        sections: [
          { id: "36.3", title: "User-Defined Functions", tr: "Kullanıcı Tanımlı Fonksiyonlar", docs: "xfunc.html", ready: true },
          { id: "36.4", title: "User-Defined Procedures", tr: "Kullanıcı Tanımlı Prosedürler", docs: "xproc.html", ready: true },
          { id: "36.5", title: "Query Language (SQL) Functions", tr: "SQL Fonksiyonları", docs: "xfunc-sql.html", ready: true },
          { id: "36.6", title: "Function Overloading", tr: "Fonksiyon Aşırı Yükleme", docs: "xfunc-overload.html", ready: true },
          { id: "36.7", title: "Function Volatility Categories", tr: "Fonksiyon Değişkenlik Kategorileri", docs: "xfunc-volatility.html", ready: true },
          { id: "36.12", title: "User-Defined Aggregates", tr: "Kullanıcı Tanımlı Aggregate'ler", docs: "xaggr.html", ready: true },
          { id: "36.17", title: "Packaging Related Objects into an Extension", tr: "Eklentiler", docs: "extend-extensions.html", ready: true },
        ],
      },
      {
        no: 37,
        title: "Triggers",
        tr: "Trigger'lar",
        upper: "TRIGGER'LAR",
        docs: "triggers.html",
        sections: [
          { id: "37.1", title: "Overview of Trigger Behavior", tr: "Trigger'ın Davranışı", docs: "trigger-definition.html", ready: true },
          { id: "37.2", title: "Visibility of Data Changes", tr: "Değişikliklerin Görünürlüğü", docs: "trigger-datachanges.html", ready: true },
        ],
      },
      {
        no: 38,
        title: "Event Triggers",
        tr: "Event Trigger'lar",
        upper: "EVENT TRIGGER'LAR",
        docs: "event-triggers.html",
        sections: [
          { id: "38.1", title: "Overview of Event Trigger Behavior", tr: "Event Trigger'ın Davranışı", docs: "event-trigger-definition.html", ready: true },
          { id: "38.5", title: "A Database Login Event Trigger Example", tr: "Giriş (Login) Event Trigger'ı", docs: "event-trigger-database-login-example.html", ready: true },
        ],
      },
      {
        no: 39,
        title: "The Rule System",
        tr: "Kural Sistemi",
        docs: "rules.html",
        sections: [
          { id: "39.2", title: "Views and the Rule System", tr: "View'lar", docs: "rules-views.html", ready: true },
          { id: "39.3", title: "Materialized Views", tr: "Materialized View'lar", docs: "rules-materializedviews.html", ready: true },
          { id: "39.7", title: "Rules Versus Triggers", tr: "Kurallar mı, Trigger'lar mı?", docs: "rules-triggers.html", ready: true },
        ],
      },
      {
        no: 41,
        title: "PL/pgSQL — SQL Procedural Language",
        tr: "PL/pgSQL",
        docs: "plpgsql.html",
        sections: [
          { id: "41.1", title: "Overview", tr: "Genel Bakış", docs: "plpgsql-overview.html", ready: true },
          { id: "41.2", title: "Structure of PL/pgSQL", tr: "PL/pgSQL'in Yapısı", docs: "plpgsql-structure.html", ready: true },
          { id: "41.3", title: "Declarations", tr: "Tanımlamalar", docs: "plpgsql-declarations.html", ready: true },
          { id: "41.5", title: "Basic Statements", tr: "Temel Komutlar", docs: "plpgsql-statements.html", ready: true },
          { id: "41.6", title: "Control Structures", tr: "Kontrol Yapıları", docs: "plpgsql-control-structures.html", ready: true },
          { id: "41.7", title: "Cursors", tr: "Cursor'lar", docs: "plpgsql-cursors.html", ready: true },
          { id: "41.8", title: "Transaction Management", tr: "İşlem Yönetimi", docs: "plpgsql-transactions.html", ready: true },
          { id: "41.9", title: "Errors and Messages", tr: "Hatalar ve Mesajlar", docs: "plpgsql-errors-and-messages.html", ready: true },
          { id: "41.10", title: "Trigger Functions", tr: "Trigger Fonksiyonları", docs: "plpgsql-trigger.html", ready: true },
          { id: "41.11", title: "PL/pgSQL under the Hood", tr: "Perde Arkası", docs: "plpgsql-implementation.html", ready: true },
          { id: "41.12", title: "Tips for Developing in PL/pgSQL", tr: "Geliştirme İpuçları", docs: "plpgsql-development-tips.html", ready: true },
        ],
      },
    ],
  },
  {
    id: "VI",
    title: "Reference",
    tr: "Referans",
    docs: "reference.html",
    chapters: [
      {
        no: "II",
        title: "PostgreSQL Client Applications",
        tr: "İstemci Uygulamaları",
        docs: "reference-client.html",
        sections: [
          { id: "psql.1", title: "psql: Connecting and Options", tr: "Bağlanmak ve Seçenekler", docs: "app-psql.html", ready: true },
          { id: "psql.2", title: "psql: Inspecting Objects", tr: "Nesneleri İncelemek", docs: "app-psql.html", ready: true },
          { id: "psql.3", title: "psql: Output and the Query Buffer", tr: "Çıktı ve Sorgu Tamponu", docs: "app-psql.html", ready: true },
          { id: "psql.4", title: "psql: \\copy and COPY", tr: "\\copy ve COPY", docs: "app-psql.html", ready: true },
          { id: "psql.5", title: "psql: Variables and SQL Interpolation", tr: "Değişkenler", docs: "app-psql.html", ready: true },
          { id: "psql.6", title: "psql: Scripting", tr: "Script Yazmak", docs: "app-psql.html", ready: true },
          { id: "psql.7", title: "psql: Prompt, .psqlrc and History", tr: "Prompt ve .psqlrc", docs: "app-psql.html", ready: true },
          { id: "pg_dump", title: "pg_dump, pg_restore, pg_dumpall", tr: "Mantıksal Yedek Araçları", docs: "app-pgdump.html", ready: true },
          { id: "pgbench", title: "pgbench", tr: "Yük Testi", docs: "pgbench.html", ready: true },
          { id: "vacuumdb", title: "vacuumdb, reindexdb", tr: "Bakım Araçları", docs: "app-vacuumdb.html", ready: true },
          { id: "pg_amcheck", title: "pg_amcheck", tr: "Bozulma Kontrolü", docs: "app-pgamcheck.html", ready: true },
          { id: "pg_basebackup", title: "pg_basebackup", tr: "Fiziksel Yedek", docs: "app-pgbasebackup.html", ready: true },
          { id: "pg_verifybackup", title: "pg_verifybackup, pg_combinebackup", tr: "Yedeği Doğrulamak ve Birleştirmek", docs: "app-pgverifybackup.html", ready: true },
          { id: "pg_receivewal", title: "pg_receivewal", tr: "WAL Akışını Almak", docs: "app-pgreceivewal.html", ready: true },
          { id: "pg_isready", title: "pg_isready", tr: "Sunucu Hazır mı?", docs: "app-pg-isready.html", ready: true },
          { id: "createdb", title: "createdb, createuser, dropdb, dropuser", tr: "Veritabanı ve Rol Araçları", docs: "app-createdb.html", ready: true },
        ],
      },
      {
        no: "III",
        title: "PostgreSQL Server Applications",
        tr: "Sunucu Uygulamaları",
        docs: "reference-server.html",
        sections: [
          { id: "initdb", title: "initdb", tr: "Küme Oluşturmak", docs: "app-initdb.html", ready: true },
          { id: "pg_ctl", title: "pg_ctl", tr: "Sunucuyu Yönetmek", docs: "app-pg-ctl.html", ready: true },
          { id: "pg_controldata", title: "pg_controldata, pg_resetwal", tr: "Kontrol Dosyası", docs: "app-pgcontroldata.html", ready: true },
          { id: "pg_waldump", title: "pg_waldump", tr: "WAL'ı Okumak", docs: "pgwaldump.html", ready: true },
          { id: "pg_archivecleanup", title: "pg_archivecleanup", tr: "Arşivi Temizlemek", docs: "pgarchivecleanup.html", ready: true },
          { id: "pg_rewind", title: "pg_rewind", tr: "Eski Primary'yi Geri Sarmak", docs: "app-pgrewind.html", ready: true },
          { id: "pg_upgrade", title: "pg_upgrade", tr: "Sürüm Yükseltmek", docs: "pgupgrade.html", ready: true },
          { id: "pg_checksums", title: "pg_checksums", tr: "Sağlamaları Yönetmek", docs: "app-pgchecksums.html", ready: true },
          { id: "pg_test_fsync", title: "pg_test_fsync, pg_test_timing", tr: "Disk ve Saat Testleri", docs: "pgtestfsync.html", ready: true },
          { id: "pg_createsubscriber", title: "pg_createsubscriber", tr: "Replikayı Abone Yapmak", docs: "app-pgcreatesubscriber.html", ready: true },
        ],
      },
    ],
  },
  {
    id: "VII",
    title: "Internals",
    tr: "İç Yapı",
    docs: "internals.html",
    chapters: [
      {
        no: 66,
        title: "Database Physical Storage",
        tr: "Fiziksel Depolama",
        docs: "storage.html",
        sections: [
          { id: "66.1", title: "Database File Layout", tr: "Veritabanı Dosya Düzeni", docs: "storage-file-layout.html", ready: true },
          { id: "66.2", title: "TOAST", tr: "TOAST", docs: "storage-toast.html", ready: true },
          { id: "66.3", title: "Free Space Map", tr: "Boş Alan Haritası", docs: "storage-fsm.html", ready: true },
          { id: "66.6", title: "Database Page Layout", tr: "Sayfa Yapısı", docs: "storage-page-layout.html", ready: true },
          { id: "66.7", title: "Heap-Only Tuples (HOT)", tr: "HOT Güncellemeler", docs: "storage-hot.html", ready: true },
        ],
      },
    ],
  },
  {
    id: "VIII",
    title: "Appendixes",
    tr: "Ekler",
    docs: "appendixes.html",
    chapters: [
      {
        no: "F",
        title: "Additional Supplied Modules and Extensions",
        tr: "Ek Modüller ve Eklentiler",
        docs: "contrib.html",
        sections: [
          { id: "F.3", title: "auto_explain", tr: "Yavaş Sorguların Planını Loglamak", docs: "auto-explain.html", ready: true },
          { id: "F.25", title: "pg_buffercache", tr: "Paylaşılan Önbelleğe Bakmak", docs: "pgbuffercache.html", ready: true },
          { id: "F.31", title: "pg_prewarm", tr: "Önbelleği Isıtmak", docs: "pgprewarm.html", ready: true },
          { id: "F.34", title: "pg_stat_statements", tr: "Sorgu İstatistikleri", docs: "pgstatstatements.html", ready: true },
          { id: "F.35", title: "pgstattuple", tr: "Şişmeyi Ölçmek", docs: "pgstattuple.html", ready: true },
        ],
      },
    ],
  },
];

// Numbered sections ("41.5", "F.34") live under /bolum/; Reference pages,
// named after their tool ("psql.1", "pg_dump"), under /referans/.
export const sectionHref = (id: string) =>
  /^[a-z]/.test(id) ? `/referans/${id.replaceAll(".", "/")}/` : `/bolum/${id.replaceAll(".", "/")}/`;

export function findSection(id: string) {
  for (const part of PARTS)
    for (const ch of part.chapters)
      for (const s of ch.sections ?? []) if (s.id === id) return { part, chapter: ch, section: s };
  return null;
}
