export default function LessonLayout({ children }: { children: React.ReactNode }) {
  return <article data-pagefind-body className="prose-lesson mx-auto max-w-4xl px-6 py-14 md:px-10 xl:px-12">{children}</article>;
}
