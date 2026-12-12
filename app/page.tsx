import Link from "next/link";
import { PARTS, sectionHref } from "@/lib/toc";
import { PG_VERSION } from "@/components/sql-example";

const HOW = [
  {
    t: "Senaryo",
    d: "Her konu gerçek bir durumla açılır: bir hata, bir soru, bir iş isteği.",
  },
  {
    t: "Zihnindeki resim",
    d: "Kavram bir benzetmeye ya da görsele bağlanır. Bağ kurulmazsa öğrenme olmaz.",
  },
  {
    t: "Gerçek çıktı",
    d: `Her sorgu bir PostgreSQL ${"{v}"} sunucusunda çalıştırıldı. Gördüğün sonuç uydurma değil.`,
  },
  {
    t: "Tuzak",
    d: "Herkesin bir kez düştüğü hatalar, hata mesajıyla birlikte.",
  },
];

export default function Home() {
  const sections = PARTS.flatMap((p) =>
    p.chapters.flatMap((c) => c.sections ?? []),
  );
  const readyCount = sections.filter((s) => s.ready).length;
  const chapterCount = PARTS.reduce((n, p) => n + p.chapters.length, 0);
  const STATS = [
    { n: PG_VERSION, l: "PostgreSQL sürümü" },
    { n: String(PARTS.length), l: "kısım" },
    { n: String(chapterCount), l: "bölüm" },
    { n: String(readyCount), l: "hazır sayfa" },
  ];
  return (
    <div className="px-6 py-10 md:px-12">
      {/* Masthead: a newspaper-style top line, then an asymmetric 12-column
          grid. Swiss rules (hairlines, flush-left type, numbered columns)
          carry the structure instead of boxes and glows. */}
      <section aria-labelledby="hero-title">
        <div className="flex items-baseline justify-between border-t-4 border-pale pt-3 font-mono text-[11px] tracking-[0.2em] text-muted uppercase">
          <span>
            MUNINN <span className="text-signal">·</span>{" "}
            Türkçe POSTGRESQL{" "}
            rehberi
          </span>
          <span>Sayı {PG_VERSION}</span>
        </div>
        <div className="mt-2 border-t border-rule" />

        <div className="mt-12 grid grid-cols-12 gap-x-8 gap-y-10">
          <div className="col-span-12 xl:col-span-8">
            <div className="font-mono text-[11px] tracking-[0.2em] text-signal uppercase">
              01 — Yöntem
            </div>
            <h1
              id="hero-title"
              className="mt-5 font-serif text-[clamp(3rem,6vw,6.5rem)] leading-[0.95] font-medium tracking-[-0.035em] text-pale"
            >
              Dokümanı oku.
              <br />
              <span className="font-accent font-normal tracking-normal text-rose">Resmini</span>
              <br />
              zihnine çiz.
            </h1>
          </div>

          <aside className="col-span-12 flex flex-col border-rule xl:col-span-4 xl:border-l xl:pl-8">
            <p className="text-[1.05rem] leading-relaxed text-pale first-letter:float-left first-letter:mr-2 first-letter:font-serif first-letter:text-[3.4rem] first-letter:leading-[0.85] first-letter:text-sea">
              Resmi PostgreSQL dokümanını bölüm bölüm, aynı sırayla izleyen bir
              anlatım. Her konu senaryo, görsel ve gerçek sorgu çıktılarıyla
              birkaç farklı açıdan ele alınır.
            </p>
            <figure className="mt-8 border-t border-rule pt-5">
              <blockquote className="font-accent text-[1.2rem] leading-snug text-muted">
                <span className="text-pale">Muninn</span>, İskandinav
                mitolojisinde Odin&apos;in hafızayı temsil eden kuzgunu. Her gün
                dünyayı dolaşır ve gördüklerini geri getirir.
              </blockquote>
            </figure>
            <div className="mt-8 flex flex-wrap items-center gap-x-6 gap-y-3 xl:mt-auto xl:pt-8">
              <Link
                href={sectionHref("4.0")}
                className="border-b-2 border-signal pb-1 font-mono text-[12px] tracking-[0.16em] text-pale uppercase hover:text-signal"
              >
                4.0&apos;dan başla →
              </Link>
              <Link
                href="/yol-haritasi/"
                className="border-b-2 border-rule pb-1 font-mono text-[12px] tracking-[0.16em] text-muted uppercase hover:border-signal hover:text-pale"
              >
                Yol haritası →
              </Link>
              <span
                lang="en"
                className="font-accent text-[1.25rem] text-muted"
              >
                Just the source.
              </span>
            </div>
          </aside>
        </div>

        <dl className="mt-14 grid grid-cols-4 border-y border-rule">
          {STATS.map((s, i) => (
            <div
              key={s.l}
              className={`py-5 ${i > 0 ? "border-l border-rule pl-6" : ""}`}
            >
              <dd className="font-serif text-[clamp(2rem,3.6vw,3.25rem)] leading-none text-pale tabular-nums">
                {s.n}
              </dd>
              <dt className="mt-2 font-mono text-[10.5px] tracking-[0.18em] text-muted uppercase">
                {s.l}
              </dt>
            </div>
          ))}
        </dl>
      </section>

      <section aria-labelledby="how-title" className="mt-16">
        <h2
          id="how-title"
          className="font-mono text-[11px] tracking-[0.2em] text-signal uppercase"
        >
          02 — Her sayfada
        </h2>
        <ol className="mt-6 grid grid-cols-2 border-t border-rule xl:grid-cols-4">
          {HOW.map((h, i) => (
            <li
              key={h.t}
              className={`pt-5 pr-6 pb-2 ${i % 2 === 1 ? "border-l border-rule pl-6" : ""} ${i > 0 ? "xl:border-l xl:border-rule xl:pl-6" : ""}`}
            >
              <div className="font-mono text-[11px] text-muted tabular-nums">
                {String(i + 1).padStart(2, "0")}
              </div>
              <div className="mt-3 font-serif text-2xl text-pale">{h.t}</div>
              <p className="mt-2 text-[14px] leading-relaxed text-muted">
                {h.d.replace("{v}", PG_VERSION)}
              </p>
            </li>
          ))}
        </ol>
      </section>

      {PARTS.map((part) => (
        <section key={part.id} className="mt-20">
          <div className="flex items-baseline gap-4 border-b border-rule pb-4">
            <span className="font-serif text-4xl text-signal">{part.id}</span>
            <div>
              <h2 className="font-serif text-3xl text-pale">{part.tr}</h2>
              <div
                lang="en"
                className="font-mono text-[11px] tracking-[0.16em] text-muted"
              >
                {part.title.toUpperCase()}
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
                      {typeof ch.no === "number" ? String(ch.no).padStart(2, "0") : ch.no}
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
                  <div
                    lang="en"
                    className="mt-1 font-mono text-[11px] text-muted"
                  >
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
          İçerik PostgreSQL 19 resmi dokümanını izler · Bütün sorgu çıktıları
          gerçek bir PostgreSQL 19 sunucusundan alınmıştır
        </div>
        <div lang="en" className="font-accent text-[17px] text-pale">
          Just the source.{" "}
          <span className="font-mono text-[11px] tracking-[0.12em] text-muted uppercase">
            · lxppyter
          </span>
        </div>
      </footer>
    </div>
  );
}
