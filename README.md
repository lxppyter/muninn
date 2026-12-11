# Muninn

**Dokümanı oku. Resmini zihnine çiz.**

> *Just the source.* — lxppyter

**Site:** https://lxppyter.github.io/muninn/

Muninn, resmi PostgreSQL 19 dokümanının Türkçe anlatımıdır. Dokümanı bölüm bölüm, aynı sırayla izler ve her konuyu gerçek bir senaryo, etkileşimli görseller ve gerçek bir PostgreSQL 19 sunucusundan alınmış sorgu çıktılarıyla anlatır.

*Muninn, İskandinav mitolojisinde Odin'in hafızayı temsil eden kuzgunudur: her gün dünyayı dolaşır ve gördüklerini geri getirir.*

Muninn kaynağa bağlı kalır: kendi müfredatını uydurmaz, resmi dokümanı izler ve sunucunun gerçekten ne döndürdüğünü gösterir.

**Türkçe bir kaynak.** Muninn yalnızca Türkçe yazılır ve Türkçe okurlar için hazırlanır; sitenin İngilizce bir sürümü yoktur. Teknik terimler, hata mesajları ve çıktılar sektörde kullanıldığı gibi, özgün hâlleriyle kalır. Amaç, Türkçe teknik literatüre gerçek çıktılarla doğrulanmış, kaliteli bir kaynak kazandırmaktır.

> **Yalnızca bilgisayar için.** Muninn mobil uyumlu değildir. En iyi deneyim için siteyi bilgisayar ekranında açın; sayfa düzeni en az 768px genişliğinde bir pencere ister.

[English](README.en.md)

![Muninn ana sayfa](docs/screenshots/ana-sayfa.png)

## Neler var?

- **Önce senaryo.** Her bölüm gerçek bir durumla açılır: bir hata, bir soru, bir iş isteği. Örnekleri beş sabit senaryo taşır: Sayfa kitapçısı, Cüzdan, Patili Veteriner, Martı Otel ve Hızlı Kargo.
- **Yalnızca gerçek çıktı.** Hiçbir sonuç elle yazılmaz. Sitedeki her sorgu PostgreSQL 19'da çalıştırılır; çıktısı, hata mesajları dahil, olduğu gibi kaydedilip gösterilir. Komut satırı araçları (initdb, pg_ctl, psql) da aynı şekilde çalıştırılır.
- **Etkileşimli görseller.** 30'dan fazla görsel (birleştirmeler, küme işlemleri, özyineleme, saat dilimleri, satır güvenliği, bölüm budama…) girdiyi değiştirip PostgreSQL'in ne yaptığını görmeni sağlar.
- **Tuzaklar ve mülakat soruları.** Her bölüm sık yapılan bir hata, kısa bir özet ve örnek cevaplı bir mülakat sorusuyla biter.
- **Doküman çok genişse seçerek.** 9. bölümden itibaren başlıklar, günlük işte kullanılan ve mülakatlarda sorulanlara göre seçilir; menü dokümanın numaralarını korur. Kurulum (16–17. bölümler) ve Regresyon Testleri (31) yer almıyor.

![Ana sayfadaki bölümler](docs/screenshots/ana-sayfa-bolumler.png)

![Bir ders sayfası: 8.5 Tarih ve Saat Tipleri](docs/screenshots/ders-sayfasi.png)

## Durum

| Kısım | Bölüm | Durum |
|---|---|---|
| II. SQL Dili | 4 SQL Sözdizimi | 4 / 4 |
| | 5 Veri Tanımlama | 16 / 16 |
| | 6 Veri İşleme | 4 / 4 |
| | 7 Sorgular | 8 / 8 |
| | 8 Veri Tipleri | 22 / 22 |
| | 9 Fonksiyonlar ve Operatörler | 18 / 18 (seçilmiş) |
| | 10 Tip Dönüşümü | 4 / 4 (seçilmiş) |
| | 11 İndeksler | 11 / 11 (seçilmiş) |
| | 12 Tam Metin Arama | 7 / 7 (seçilmiş) |
| | 13 Eşzamanlılık Kontrolü | 5 / 5 (seçilmiş) |
| | 14 Performans İpuçları | 4 / 4 (seçilmiş) |
| | 15 Paralel Sorgu | 4 / 4 (seçilmiş) |
| III. Sunucu Yönetimi | 18 Sunucu Kurulumu ve İşletimi | 6 / 6 (seçilmiş) |
| | 19 Sunucu Yapılandırması | 8 / 8 (seçilmiş) |
| | 20 İstemci Kimlik Doğrulama | 6 / 6 (seçilmiş) |
| | 21 Veritabanı Rolleri | 6 / 6 |
| | 22 Veritabanlarını Yönetmek | 4 / 4 (seçilmiş) |
| | 23 Yerelleştirme | 7 / 7 (seçilmiş) |
| | 24 Rutin Bakım İşleri | 7 / 7 (seçilmiş) |
| | 25 Yedekleme ve Geri Yükleme | 5 / 5 (seçilmiş) |
| | 26 Yüksek Erişilebilirlik, Yük Dengeleme ve Replikasyon | 6 / 6 (seçilmiş) |
| | 27 Veritabanı Etkinliğini İzleme | 10 / 10 (seçilmiş) |
| | 28 Güvenilirlik ve WAL | 3 / 3 (seçilmiş) |
| | 29 Mantıksal Replikasyon | 7 / 7 (seçilmiş) |
| | 30 Anında Derleme (JIT) | 4 / 4 |
| V. Sunucu Programlama | 36 SQL'i Genişletmek | 7 / 7 (seçilmiş) |
| | 37 Trigger'lar | 2 / 2 (seçilmiş) |
| | 38 Event Trigger'lar | 2 / 2 (seçilmiş) |
| | 39 Kural Sistemi | 3 / 3 (seçilmiş) |
| | 41 PL/pgSQL | 11 / 11 (seçilmiş) |

## Sırada ne var?

Plan aşağıdaki sırayla ilerler. Her yeni içerik, sitedeki diğer sayfalar gibi resmî dokümana dayanır ve bütün çıktıları gerçek bir PostgreSQL 19 sunucusunda çalıştırılarak doğrulanır.

1. **Veritabanı geliştiricisinin bilmesi gerekenler:** view ve materialized view, fonksiyon ve prosedür yazmak, trigger'lar ve event trigger'lar, PL/pgSQL (cursor'lar, hata yakalama, `RAISE`, dinamik SQL), `MERGE` ve `INSERT ... ON CONFLICT`, prepared statement'lar, `LISTEN`/`NOTIFY`.
2. **psql:** meta-komutlar, `copy`, değişkenler, `watch` ve script yazmak.
3. **Referans kısmı, sade bir dille:** sık kullanılan SQL komutları ve `pg_dump`, `pgbench`, `initdb`, `pg_ctl` gibi araçlar. Her sayfada komutun ne yaptığı, en sık kullanılan biçimi, önemli seçenekleri ve gerçek örnekler; tam söz dizimi için resmî dokümana link.
4. **Eksik DBA konuları:** pg_stat_statements ve auto_explain, çekirdek kaynakları (huge pages, paylaşımlı bellek), fiziksel depolama (sayfa yapısı, FSM, TOAST) ve yarım kalan bölümlerin eksik alt başlıkları.
5. **Uzun vadede:** Linux, Docker ve izleme (Prometheus, Grafana) gibi bir DBA'nın yanında bilmesi gereken konular. Sektörde yaygın PostgreSQL araçları (PgBouncer, pgBackRest, Patroni) değerlendiriliyor.

## Teknolojiler

- [Next.js 16](https://nextjs.org), statik export ile: site düz HTML, CSS ve JS'tir; çalışırken sunucu ya da veritabanı gerekmez
- Ders sayfaları için [MDX](https://mdxjs.com), stil için [Tailwind CSS v4](https://tailwindcss.com)
- Çıktıları üretmek için [node-postgres](https://node-postgres.com) ve yerel bir PostgreSQL 19 Docker konteyneri

## Proje yapısı

```text
app/bolum/<bölüm>/<başlık>/page.mdx   ders sayfaları
examples/<başlık>.sql                 sitede gösterilen bütün sorgular
examples/<başlık>.sh                  bütün komut satırı örnekleri (initdb, pg_ctl, psql)
generated/                            PostgreSQL 19'dan kaydedilen çıktılar
components/                           sayfa blokları ve etkileşimli görseller
scripts/                              örnekleri çalıştırma, görsel verisini üretme ve kontrol
lib/toc.ts                            içindekiler
```

## Yerelde çalıştırmak

Gerekenler: Node.js 20+ ve Docker (yalnızca çıktıları yeniden üretmek için).

```bash
npm ci
npm run dev          # http://localhost:3000
```

Site `generated/` içindeki kayıtlı çıktılardan derlenir; okumak ya da derlemek için Docker gerekmez.

### Çıktıları yeniden üretmek

```bash
npm run examples -- 8.5   # tek bir başlığın örneklerini çalıştır
npm run data              # bütün örnekleri çalıştır, görsel verisini üret ve kontrol et
```

`npm run data`, çalışmıyorsa `127.0.0.1:55419` adresine bağlı bir `postgres:19` konteyneri başlatır, her örneği temiz bir veritabanında çalıştırır ve bir sorgu sayfanın beklediğinden farklı davranırsa hata verir. Komut satırı örnekleri aynı imajdan ikinci bir konteynerde (`pg19-guide-shell`) çalışır; başlatıp durdurdukları sunucular ilkine hiç dokunmaz.

### Derlemek

```bash
npm run build        # statik siteyi out/ klasörüne yazar
```

`out/` klasörü herhangi bir statik barındırma hizmetine yüklenebilir.

## Lisans

Muninn, [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/deed.tr) lisansıyla paylaşılır: adını vererek paylaşabilir ve uyarlayabilirsin, ama ticari amaçla kullanamazsın ve uyarladığın içeriği aynı lisansla paylaşmalısın. Tam metin [LICENSE](LICENSE) dosyasında. Muninn, [PostgreSQL License](https://www.postgresql.org/about/licence/) ile yayımlanan resmî PostgreSQL dokümanına dayanır.
