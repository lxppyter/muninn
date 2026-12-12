// The learning roadmap: every lesson on the site, once, in the order a DBA
// learns it (not the order of the docs). Each stage builds on the ones before.
// The build fails (checkRoadmap, called by app/yol-haritasi) if a ready
// lesson is missing here, listed twice, or an id is not a ready lesson.
import { PARTS } from "./toc";

export interface Stage {
  slug: string;
  title: string;
  goal: string; // what the reader can do after this stage
  ids: string[];
}

export const STAGES: Stage[] = [
  {
    slug: "sql",
    title: "SQL ile konuşmak",
    goal: "Sitedeki sorgu kutularını okuyabilir; satır ekleyip güncelleyebilir, silebilir ve sorgulayabilirsin.",
    ids: [
      "4.0", "4.1", "4.2", "4.3",
      "6.1", "6.2", "6.3", "6.4",
      "7.1", "7.2", "7.3", "7.4", "7.5", "7.6", "7.7",
      "8.0", "8.1", "8.2", "8.3", "8.5", "8.6", "8.12",
      "9.0", "9.1", "9.2", "9.3", "9.4", "9.8", "9.9", "9.18", "9.19", "9.22",
    ],
  },
  {
    slug: "tasarim",
    title: "Tablo tasarlamak",
    goal: "Doğru tipleri ve kısıtları seçerek tablo kurabilir, şemaları düzenleyebilir, ilk indeksini ekleyebilirsin.",
    ids: [
      "5.1", "5.2", "5.3", "5.4", "5.5", "5.8", "5.11", "5.15", "5.16",
      "8.4", "8.7", "8.14", "8.15", "8.16", "8.17", "8.18",
      "8.8", "8.9", "8.10", "8.11", "8.13",
      "11.1", "11.6",
    ],
  },
  {
    slug: "sunucu",
    title: "Sunucuyu kurmak ve psql",
    goal: "Bir kümeyi kurup başlatabilir ve durdurabilir, ayar dosyalarını değiştirebilir, psql'de rahatça çalışabilirsin.",
    ids: [
      "18.0", "initdb", "18.2", "pg_ctl", "18.3", "18.5",
      "19.1", "19.2", "19.3",
      "psql.1", "psql.2", "psql.3", "psql.4", "psql.5", "psql.6", "psql.7",
      "pg_isready", "createdb", "22.2", "22.3", "22.5", "22.6",
    ],
  },
  {
    slug: "guvenlik",
    title: "Erişim ve güvenlik",
    goal: "Kimin hangi yoldan bağlanacağını ve hangi veriyi göreceğini rollerle, pg_hba.conf'la ve satır politikalarıyla belirleyebilirsin.",
    ids: [
      "20.1", "20.5", "20.9", "20.2", "20.11", "20.15",
      "21.1", "21.2", "21.3", "21.4", "21.5", "21.6",
      "5.9", "5.10", "18.9",
    ],
  },
  {
    slug: "yedek",
    title: "Yedekleme ve geri yükleme",
    goal: "Mantıksal ve fiziksel yedek alabilir, yedeği doğrulayabilir, bir veritabanını belirli bir ana geri döndürebilirsin.",
    ids: [
      "25.1", "pg_dump",
      "25.3.1", "25.3.2", "pg_basebackup", "pg_verifybackup", "25.3.3",
      "pg_receivewal", "25.3.5", "pg_archivecleanup",
    ],
  },
  {
    slug: "izleme",
    title: "İzleme ve rutin bakım",
    goal: "Sunucuda ne olduğunu görebilir, logları okuyabilir, vacuum ve autovacuum'u izleyip ayarlayabilir, şişmeyi ölçebilirsin.",
    ids: [
      "27.1", "27.2.2", "27.2.3", "27.2.19", "27.2.21", "27.4", "27.6",
      "19.8", "24.3", "19.9",
      "24.1.2", "24.1.3", "24.1.6", "19.10", "vacuumdb", "24.2", "F.35",
      "24.1.4", "24.1.5", "27.2.14",
    ],
  },
  {
    slug: "eszamanlilik",
    title: "Eşzamanlılık ve kilitler",
    goal: "İzolasyon seviyelerinin farkını bilir, bekleyen bir sorgunun kimi beklediğini bulabilir, serileştirme hatalarını ele alabilirsin.",
    ids: ["13.1", "13.2", "13.3", "27.3", "19.12", "13.4", "13.5"],
  },
  {
    slug: "performans",
    title: "Sorgu performansı",
    goal: "EXPLAIN planını okuyabilir, doğru indeksi seçebilir, yavaş sorguları bulup ölçebilir ve bellek ayarlarını yapabilirsin.",
    ids: [
      "14.1", "11.2", "11.3", "11.4", "11.5", "11.7", "11.8", "11.9", "11.12",
      "F.34", "F.3", "14.2", "19.4", "19.7", "19.11", "14.4", "14.5", "pgbench",
      "15.1", "15.2", "15.3", "15.4",
      "30.1", "30.2", "30.3", "30.4",
      "11.10",
    ],
  },
  {
    slug: "ileri-sql",
    title: "İleri SQL",
    goal: "CTE, pencere fonksiyonları, JSON, tam metin arama ve bölümleme gibi araçlarla karmaşık soruları tek sorguda çözebilirsin.",
    ids: [
      "7.8", "9.23", "9.25", "9.26", "9.27", "9.7", "9.17",
      "10.1", "10.3", "10.4", "10.5",
      "12.1", "12.2", "12.3", "12.4", "12.6", "12.8", "12.9",
      "5.6", "5.12", "5.13", "5.7", "5.14",
      "8.19", "8.20", "8.21", "9.28",
    ],
  },
  {
    slug: "programlama",
    title: "Sunucu programlama",
    goal: "Fonksiyon, prosedür, trigger ve view yazabilir; PL/pgSQL'de hata yakalayıp işlem yönetebilirsin.",
    ids: [
      "36.3", "36.4", "36.5", "36.6", "36.7",
      "41.1", "41.2", "41.3", "41.5", "41.6", "41.7", "41.8", "41.9", "41.10", "41.11", "41.12",
      "37.1", "37.2", "38.1", "38.5",
      "39.2", "39.3", "39.7",
      "36.12", "36.17",
    ],
  },
  {
    slug: "ic-yapi",
    title: "WAL, dayanıklılık ve iç yapı",
    goal: "Verinin diske nasıl yazıldığını ve nasıl korunduğunu bilir; WAL'ı, sayfaları ve önbelleği araçlarla inceleyebilirsin.",
    ids: [
      "28.3", "19.5", "28.4", "28.5", "28.6", "pg_waldump",
      "28.2", "pg_checksums", "pg_amcheck", "pg_controldata", "pg_test_fsync", "18.4",
      "66.1", "66.2", "66.3", "66.6", "66.7",
      "F.25", "F.31", "9.29",
    ],
  },
  {
    slug: "replikasyon",
    title: "Replikasyon ve yüksek erişilebilirlik",
    goal: "Streaming replika kurup izleyebilir, failover yapıp eski primary'yi geri katabilir, mantıksal replikasyonla tablo taşıyabilirsin.",
    ids: [
      "26.2.5", "26.2.6", "19.6", "26.4", "27.2.7", "26.2.8", "26.2.9", "26.3", "pg_rewind",
      "29.1", "29.2", "29.4", "29.5", "29.7", "29.8", "29.11", "pg_createsubscriber",
    ],
  },
  {
    slug: "yasam-dongusu",
    title: "Kümenin ömrü: yükseltme ve yerelleştirme",
    goal: "Bir kümeyi yeni ana sürüme taşıyabilir, locale ve collation seçimlerinin sonuçlarını bilerek karar verebilirsin.",
    ids: [
      "18.6", "pg_upgrade",
      "23.1.1", "23.1.2", "23.1.4", "23.2.1", "23.2.2", "23.2.3", "23.3",
    ],
  },
];

/** The stage of a lesson, with its 1-based number. */
export function stageOf(id: string): { stage: Stage; no: number } | undefined {
  const i = STAGES.findIndex((s) => s.ids.includes(id));
  return i < 0 ? undefined : { stage: STAGES[i], no: i + 1 };
}

/** Throws if a ready lesson is missing, listed twice, or not a ready lesson. */
export function checkRoadmap(): void {
  const ready = new Set(
    PARTS.flatMap((p) => p.chapters.flatMap((c) => (c.sections ?? []).filter((s) => s.ready).map((s) => s.id))),
  );
  const seen = new Set<string>();
  const problems: string[] = [];
  for (const st of STAGES)
    for (const id of st.ids) {
      if (seen.has(id)) problems.push(`twice: ${id}`);
      if (!ready.has(id)) problems.push(`not a ready lesson: ${id}`);
      seen.add(id);
    }
  for (const id of ready) if (!seen.has(id)) problems.push(`missing from roadmap: ${id}`);
  if (problems.length) throw new Error("lib/roadmap.ts: " + problems.join(", "));
}
