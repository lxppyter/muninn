// Level of every lesson, in the spirit of the three interview questions on
// each page: junior (needed from day one), mid (everyday DBA work and
// tuning), senior (internals, high availability design, rare but critical).
// Shown as a badge in the lesson header, the sidebar and search results.
export type Level = "junior" | "mid" | "senior";

export const LEVEL_LABEL: Record<Level, string> = { junior: "Junior", mid: "Mid", senior: "Senior" };
export const LEVEL_HINT: Record<Level, string> = {
  junior: "Junior: ilk günden bilinmesi gereken temel konu",
  mid: "Mid: günlük DBA işi ve ayar",
  senior: "Senior: iç yapı, yüksek erişilebilirlik ya da nadir ama kritik konu",
};

const J = "junior", M = "mid", S = "senior";
const LIST: Record<string, string> = {
  // 4 SQL Sözdizimi
  "4.0": J, "4.1": J, "4.2": J, "4.3": J,
  // 5 Veri Tanımlama
  "5.1": J, "5.2": J, "5.3": J, "5.4": M, "5.5": J, "5.6": M, "5.7": S, "5.8": J,
  "5.9": M, "5.10": S, "5.11": J, "5.12": M, "5.13": M, "5.14": S, "5.15": M, "5.16": M,
  // 6 Veri İşleme
  "6.1": J, "6.2": J, "6.3": J, "6.4": J,
  // 7 Sorgular
  "7.1": J, "7.2": J, "7.3": J, "7.4": J, "7.5": J, "7.6": J, "7.7": J, "7.8": M,
  // 8 Veri Tipleri
  "8.0": J, "8.1": J, "8.2": J, "8.3": J, "8.4": M, "8.5": J, "8.6": J, "8.7": M,
  "8.8": M, "8.9": M, "8.10": M, "8.11": M, "8.12": J, "8.13": M, "8.14": M, "8.15": M,
  "8.16": M, "8.17": M, "8.18": M, "8.19": S, "8.20": S, "8.21": S,
  // 9 Fonksiyonlar ve Operatörler
  "9.0": J, "9.1": J, "9.2": J, "9.3": J, "9.4": J, "9.7": M, "9.8": J, "9.9": J,
  "9.17": M, "9.18": J, "9.19": J, "9.22": J, "9.23": M, "9.25": M, "9.26": M, "9.27": M,
  "9.28": M, "9.29": S,
  // 10 Tip Dönüşümü
  "10.1": M, "10.3": S, "10.4": M, "10.5": M,
  // 11 İndeksler
  "11.1": J, "11.2": M, "11.3": M, "11.4": M, "11.5": M, "11.6": J, "11.7": M, "11.8": M,
  "11.9": M, "11.10": S, "11.12": M,
  // 12 Tam Metin Arama
  "12.1": M, "12.2": M, "12.3": M, "12.4": S, "12.6": S, "12.8": S, "12.9": M,
  // 13 Eşzamanlılık Kontrolü
  "13.1": J, "13.2": M, "13.3": M, "13.4": S, "13.5": S,
  // 14 Performans İpuçları
  "14.1": M, "14.2": S, "14.4": M, "14.5": M,
  // 15 Paralel Sorgu
  "15.1": M, "15.2": M, "15.3": S, "15.4": S,
  // 18 Sunucu Kurulumu ve İşletimi
  "18.0": J, "18.2": J, "18.3": J, "18.4": S, "18.5": J, "18.6": M, "18.9": M,
  // 19 Sunucu Yapılandırması
  "19.1": J, "19.2": J, "19.3": J, "19.4": M, "19.5": M, "19.6": S, "19.7": S, "19.8": M,
  "19.9": M, "19.10": M, "19.11": M, "19.12": S,
  // 20 İstemci Kimlik Doğrulama
  "20.1": J, "20.2": M, "20.5": J, "20.9": J, "20.11": S, "20.15": J,
  // 21 Veritabanı Rolleri
  "21.1": J, "21.2": J, "21.3": M, "21.4": M, "21.5": M, "21.6": S,
  // 22 Veritabanlarını Yönetmek
  "22.2": J, "22.3": M, "22.5": J, "22.6": M,
  // 23 Yerelleştirme
  "23.1.1": M, "23.1.2": M, "23.1.4": S, "23.2.1": M, "23.2.2": S, "23.2.3": S, "23.3": M,
  // 24 Rutin Bakım İşleri
  "24.1.2": M, "24.1.3": M, "24.1.4": S, "24.1.5": S, "24.1.6": M, "24.2": M, "24.3": J,
  // 25 Yedekleme ve Geri Yükleme
  "25.1": J, "25.3.1": M, "25.3.2": M, "25.3.3": S, "25.3.5": S,
  // 26 Yüksek Erişilebilirlik
  "26.2.5": M, "26.2.6": M, "26.2.8": S, "26.2.9": S, "26.3": S, "26.4": M,
  // 27 İzleme
  "27.1": J, "27.2.2": J, "27.2.3": J, "27.2.7": S, "27.2.14": S, "27.2.19": M, "27.2.21": M,
  "27.3": M, "27.4": M, "27.6": J,
  // 28 Güvenilirlik ve WAL
  "28.2": M, "28.3": M, "28.4": M, "28.5": S, "28.6": S,
  // 29 Mantıksal Replikasyon
  "29.1": M, "29.2": M, "29.4": M, "29.5": M, "29.7": S, "29.8": S, "29.11": S,
  // 30 JIT
  "30.1": M, "30.2": S, "30.3": S, "30.4": S,
  // 36-41 Sunucu Programlama
  "36.3": J, "36.4": J, "36.5": J, "36.6": M, "36.7": M, "36.12": S, "36.17": M,
  "37.1": M, "37.2": S, "38.1": S, "38.5": S, "39.2": J, "39.3": M, "39.7": S,
  "41.1": J, "41.2": J, "41.3": J, "41.5": J, "41.6": J, "41.7": M, "41.8": M, "41.9": M,
  "41.10": M, "41.11": S, "41.12": M,
  // İstemci uygulamaları
  "psql.1": J, "psql.2": J, "psql.3": J, "psql.4": J, "psql.5": M, "psql.6": M, "psql.7": M,
  pg_dump: J, pgbench: M, vacuumdb: M, pg_amcheck: S, pg_basebackup: M, pg_verifybackup: S,
  pg_receivewal: S, pg_isready: J, createdb: J,
  // Sunucu uygulamaları
  initdb: J, pg_ctl: J, pg_controldata: S, pg_waldump: S, pg_archivecleanup: M, pg_rewind: S,
  pg_upgrade: M, pg_checksums: S, pg_test_fsync: M, pg_createsubscriber: S,
  // 66 Fiziksel Depolama
  "66.1": M, "66.2": S, "66.3": S, "66.6": S, "66.7": S,
  // Ek F
  "F.3": M, "F.25": S, "F.31": M, "F.34": M, "F.35": M,
};

export const LEVELS = LIST as Record<string, Level>;
export function levelOf(id: string): Level | undefined {
  return LEVELS[id];
}
