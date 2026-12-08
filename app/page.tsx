import Link from "next/link";
import { PARTS, sectionHref } from "@/lib/toc";
import { PG_VERSION } from "@/components/sql-example";

const HOW = [
  {
    k: "◆",
    t: "Senaryo",
    d: "Her konu gerçek bir durumla açılır: bir hata, bir soru, bir iş isteği.",
  },
  {
    k: "◎",
    t: "Zihnindeki resim",
    d: "Kavram bir benzetmeye ya da görsele bağlanır. Bağ kurulmazsa öğrenme olmaz.",
  },
  {
    k: "●",
    t: "Gerçek çıktı",
    d: `Her sorgu bir PostgreSQL ${"{v}"} sunucusunda çalıştırıldı. Gördüğün sonuç uydurma değil.`,
  },
  {
    k: "⚠",
    t: "Tuzak",
    d: "Herkesin bir kez düştüğü hatalar, hata mesajıyla birlikte.",
  },
];

export default function Home() {
  const readyCount = PARTS.flatMap((p) =>
    p.chapters.flatMap((c) => c.sections ?? []),
  ).filter((s) => s.ready).length;
  return (
    <div className="px-6 py-14 md:px-12">
      <section className="bg-grid relative overflow-hidden rounded-xl border border-rule px-7 py-14 md:px-12 md:py-20">
        <div className="pointer-events-none absolute -top-32 -right-24 h-96 w-96 rounded-full bg-signal/15 blur-3xl" />
        <div className="pointer-events-none absolute -bottom-40 left-10 h-72 w-72 rounded-full bg-rose/[0.07] blur-3xl" />
        <div className="font-mono text-[11px] tracking-[0.2em] text-signal uppercase">
          Muninn · PostgreSQL {PG_VERSION} · Türkçe anlatım
        </div>
        <h1 className="mt-6 max-w-3xl font-serif text-5xl leading-[1.05] text-pale md:text-7xl">
          Dokümanı oku.
          <br />
          <span className="text-rose italic">Resmini</span> zihnine çiz.
        </h1>
        <p className="mt-7 max-w-2xl text-[1.1rem] leading-relaxed text-[#d4d7dc]">
          Resmi PostgreSQL dokümanını bölüm bölüm, aynı sırayla izleyen bir
          anlatım. Her konu senaryo, görsel ve gerçek sorgu çıktılarıyla birkaç
          farklı açıdan ele alınır.
        </p>
        <p className="mt-4 max-w-2xl text-[14px] leading-relaxed text-muted">
          <span className="font-serif text-pale italic">Muninn</span>,
          İskandinav mitolojisinde Odin&apos;in hafızayı temsil eden kuzgunu.
          Her gün dünyayı dolaşır ve gördüklerini geri getirir.
        </p>
        <p className="mt-6 font-serif text-[1.35rem] text-pale italic">
          Just the source.
          <span className="ml-3 font-mono text-[11px] tracking-[0.16em] text-muted not-italic uppercase">
            lxppyter
          </span>
        </p>
        <div className="mt-9 flex flex-wrap gap-3">
          <Link
            href={sectionHref("4.0")}
            className="rounded border border-signal bg-signal px-5 py-2.5 font-mono text-[12px] tracking-[0.14em] text-white uppercase hover:bg-signal-deep"
          >
            4.0'dan başla →
          </Link>
          <span className="rounded border border-rule px-5 py-2.5 font-mono text-[12px] tracking-[0.14em] text-muted uppercase">
            {readyCount} bölüm hazır
          </span>
        </div>
      </section>

      <section className="mt-14 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {HOW.map((h) => (
          <div
            key={h.t}
            className="rounded-lg border border-rule bg-raised p-5"
          >
            <div className="font-mono text-signal">{h.k}</div>
            <div className="mt-2 font-serif text-xl text-pale">{h.t}</div>
            <p className="mt-2 text-[14px] leading-relaxed text-muted">
              {h.d.replace("{v}", PG_VERSION)}
            </p>
          </div>
        ))}
      </section>

      {PARTS.map((part) => (
        <section key={part.id} className="mt-20">
          <div className="flex items-baseline gap-4 border-b border-rule pb-4">
            <span className="font-serif text-4xl text-signal">{part.id}</span>
            <div>
              <h2 className="font-serif text-3xl text-pale">{part.tr}</h2>
              <div className="font-mono text-[11px] tracking-[0.16em] text-muted uppercase">
                {part.title}
              </div>
            </div>
          </div>
          <div className="mt-6 grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
            {part.chapters.map((ch) => {
              const ready = (ch.sections ?? []).filter((s) => s.ready);
              const live = ready.length > 0;
              const inner = (
                <>
                  <div className="flex items-start justify-between gap-3">
                    <span
                      className={`font-mono text-3xl ${live ? "text-signal" : "text-rule"}`}
                    >
                      {String(ch.no).padStart(2, "0")}
                    </span>
                    <span
                      className={`rounded-full border px-2 py-0.5 font-mono text-[10px] tracking-[0.14em] uppercase ${
                        live
                          ? "border-signal/60 text-signal"
                          : "border-rule text-muted"
                      }`}
                    >
                      {live
                        ? `${ready.length} / ${ch.sections?.length} hazır`
                        : "yakında"}
                    </span>
                  </div>
                  <div
                    className={`mt-4 font-serif text-xl leading-snug ${live ? "text-pale" : "text-muted"}`}
                  >
                    {ch.tr}
                  </div>
                  <div className="mt-1 font-mono text-[11px] text-muted">
                    {ch.title}
                  </div>
                </>
              );
              return live ? (
                <Link
                  key={ch.no}
                  href={sectionHref(ready[0].id)}
                  className="group rounded-lg border border-rule bg-raised p-5 transition-colors hover:border-signal"
                >
                  {inner}
                </Link>
              ) : (
                <div
                  key={ch.no}
                  className="rounded-lg border border-dashed border-rule/80 p-5"
                >
                  {inner}
                </div>
              );
            })}
          </div>
        </section>
      ))}

      {/* Only the home page has a footer: on lesson pages it covered the
          bottom of the fixed chapter menu. */}
      <footer className="mt-20 flex flex-wrap items-baseline justify-between gap-x-8 gap-y-3 border-t border-rule pt-8">
        <div className="font-mono text-[11px] tracking-[0.12em] text-muted uppercase">
          İçerik PostgreSQL 19 resmi dokümanını izler · Bütün sorgu çıktıları gerçek bir PostgreSQL 19 sunucusundan alınmıştır
        </div>
        <div lang="en" className="font-serif text-[15px] text-pale italic">
          Just the source. <span className="font-mono text-[11px] tracking-[0.12em] text-muted not-italic uppercase">· lxppyter</span>
        </div>
      </footer>
    </div>
  );
}
