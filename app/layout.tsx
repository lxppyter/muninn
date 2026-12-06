import type { Metadata, Viewport } from "next";
import Link from "next/link";
import { Inter, JetBrains_Mono, Playfair_Display } from "next/font/google";
import "./globals.css";
import { Sidebar } from "@/components/sidebar";
import { MobileNav } from "@/components/mobile-nav";

const inter = Inter({ subsets: ["latin", "latin-ext"], variable: "--font-inter" });
const playfair = Playfair_Display({ subsets: ["latin", "latin-ext"], variable: "--font-playfair", style: ["normal", "italic"] });
const mono = JetBrains_Mono({ subsets: ["latin", "latin-ext"], variable: "--font-jetbrains" });

export const metadata: Metadata = {
  title: { default: "Muninn · PostgreSQL 19", template: "%s · Muninn" },
  description:
    "PostgreSQL 19 resmi dokümanını görsellerle, senaryolarla ve gerçek sorgu çıktılarıyla anlatan Türkçe rehber.",
};

// The site is built for screens at least 768px wide; phones get a scaled-down 768px page.
export const viewport: Viewport = { width: 768, initialScale: undefined };

const SIDEBAR_INIT = `try{if(localStorage.getItem("sidebar")==="closed")document.documentElement.dataset.sidebar="closed"}catch(e){}`;

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="tr" className={`${inter.variable} ${playfair.variable} ${mono.variable}`} suppressHydrationWarning>
      <body className="min-h-screen">
        {/* Runs before the first paint, so a sidebar the reader hid does not flash open. */}
        <script dangerouslySetInnerHTML={{ __html: SIDEBAR_INIT }} />
          <header className="sticky top-0 z-40 border-b border-rule bg-ground/75 backdrop-blur-md">
            <div className="flex h-16 items-center gap-4 px-5">
              <MobileNav />
              <Link href="/" className="font-serif text-xl font-semibold tracking-tight text-pale">
                Muninn<span className="text-rose">.</span>
              </Link>
              <span className="hidden rounded border border-signal/50 bg-tint px-2 py-0.5 font-mono text-[10.5px] tracking-[0.16em] text-signal sm:inline">
                POSTGRESQL 19
              </span>
              <div className="ml-auto flex items-center gap-4">
                <a
                  href="https://www.postgresql.org/docs/current/"
                  target="_blank"
                  rel="noreferrer"
                  className="hidden font-mono text-[10.5px] tracking-[0.16em] text-muted uppercase hover:text-pale md:inline"
                >
                  Resmi doküman ↗
                </a>
              </div>
            </div>
          </header>

          {/* The sidebar floats over a fixed strip on the left. The content keeps
              that strip free whether the sidebar is open or not, so opening or
              closing it never moves the text. */}
          <aside className="site-sidebar fixed top-16 bottom-0 left-0 z-30 hidden w-72 overflow-y-auto border-r border-rule bg-ground px-5 py-8 lg:block">
            <Sidebar />
          </aside>
          <main className="min-w-0 lg:pl-72">{children}</main>

          <footer className="relative z-40 border-t border-rule bg-ground lg:pl-72">
            <div className="flex flex-wrap items-baseline justify-between gap-x-8 gap-y-3 px-5 py-8">
              <div className="font-mono text-[11px] tracking-[0.12em] text-muted uppercase">
                İçerik PostgreSQL 19 resmi dokümanını izler · Bütün sorgu çıktıları gerçek bir PostgreSQL 19 sunucusundan alınmıştır
              </div>
              <div className="font-serif text-[15px] text-pale italic">
                Just the source. <span className="font-mono text-[11px] tracking-[0.12em] text-muted not-italic uppercase">· lxppyter</span>
              </div>
            </div>
          </footer>
      </body>
    </html>
  );
}
