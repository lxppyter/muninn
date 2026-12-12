import { Roadmap, type RoadmapStage } from "@/components/roadmap";
import { levelOf } from "@/lib/levels";
import { STAGES, checkRoadmap } from "@/lib/roadmap";
import { findSection, sectionHref } from "@/lib/toc";

export const metadata = {
  title: "Yol haritası",
  description:
    "Muninn'deki bütün sayfalar, bir DBA'nın öğrenme sırasıyla 13 aşamada: SQL'den sunucu kurulumuna, yedeklemeden izlemeye, performanstan replikasyona.",
};

export default function RoadmapPage() {
  // Fails the build when a lesson is missing from the roadmap or listed twice.
  checkRoadmap();
  const stages: RoadmapStage[] = STAGES.map((st) => ({
    slug: st.slug,
    title: st.title,
    goal: st.goal,
    lessons: st.ids.map((id) => ({
      id,
      tr: findSection(id)!.section.tr,
      href: sectionHref(id),
      level: levelOf(id),
    })),
  }));
  const total = stages.reduce((n, s) => n + s.lessons.length, 0);

  return (
    <div className="mx-auto max-w-6xl px-6 py-14 md:px-10 xl:px-12">
      <div className="font-mono text-[11px] tracking-[0.2em] text-signal uppercase">Yol haritası</div>
      <h1 className="mt-5 font-serif text-5xl leading-[1.05] text-pale md:text-6xl">
        Nereden başlamalı, <span className="font-accent text-muted">sırada ne var?</span>
      </h1>
      <p className="mt-6 max-w-2xl text-[1.08rem] leading-relaxed text-prose">
        Menü resmi dokümanın sırasını izler. Bu sayfa ise aynı {total} sayfayı bir DBA&apos;nın öğrenme sırasıyla{" "}
        {stages.length} aşamaya dizer: her aşama öncekilerin üstüne kurulur. Bir aşamadaki sayfaları sırayla
        okuyabilir ya da yalnızca ihtiyacın olanı seçebilirsin.
      </p>
      <nav aria-label="Aşamalar" className="mt-8 flex flex-wrap gap-2">
        {stages.map((st, i) => (
          <a
            key={st.slug}
            href={`#${st.slug}`}
            className="rounded border border-rule px-2.5 py-1 text-[12.5px] text-muted hover:border-signal hover:text-pale"
          >
            <span className="font-mono text-signal">{String(i + 1).padStart(2, "0")}</span> {st.title}
          </a>
        ))}
      </nav>
      <Roadmap stages={stages} />
    </div>
  );
}
