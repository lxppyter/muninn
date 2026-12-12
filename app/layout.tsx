import type { Metadata, Viewport } from "next";
import Link from "next/link";
import { Familjen_Grotesk, Instrument_Serif, JetBrains_Mono, Noto_Sans_Runic } from "next/font/google";
import "./globals.css";
import { Sidebar } from "@/components/sidebar";
import { MobileNav } from "@/components/mobile-nav";
import { ThemeToggle } from "@/components/theme-toggle";
import { Search } from "@/components/search";

// Familjen Grotesk (Familjen, Stockholm) for all text; Instrument Serif, upright,
// marks emphasis in place of italics.
const familjen = Familjen_Grotesk({ subsets: ["latin", "latin-ext"], variable: "--font-familjen" });
const instrument = Instrument_Serif({ subsets: ["latin", "latin-ext"], weight: "400", variable: "--font-instrument" });
// Only for the ᛗ (Mannaz, M) rune next to the name.
const runic = Noto_Sans_Runic({ subsets: ["runic"], weight: "400", variable: "--font-runic" });
const mono = JetBrains_Mono({ subsets: ["latin", "latin-ext"], variable: "--font-jetbrains" });

export const metadata: Metadata = {
  title: { default: "Muninn · PostgreSQL 19", template: "%s · Muninn" },
  description:
    "PostgreSQL 19 resmi dokümanını görsellerle, senaryolarla ve gerçek sorgu çıktılarıyla anlatan Türkçe rehber.",
};

// The site is built for screens at least 768px wide; phones get a scaled-down 768px page.
export const viewport: Viewport = { width: 768, initialScale: undefined };

const THEME_INIT = `try{if(localStorage.getItem("theme")==="light")document.documentElement.dataset.theme="light"}catch(e){}`;
const SIDEBAR_INIT = `try{if(localStorage.getItem("sidebar")==="closed")document.documentElement.dataset.sidebar="closed"}catch(e){}`;

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="tr" className={`${familjen.variable} ${instrument.variable} ${runic.variable} ${mono.variable}`} suppressHydrationWarning>
      <body className="min-h-screen">
        {/* Run before the first paint, so a chosen light theme or a hidden sidebar does not flash. */}
        <script dangerouslySetInnerHTML={{ __html: THEME_INIT }} />
        <script dangerouslySetInnerHTML={{ __html: SIDEBAR_INIT }} />
          <header className="sticky top-0 z-40 border-b border-rule bg-ground/75 backdrop-blur-md">
            <div className="flex h-16 items-center gap-4 px-5">
              <MobileNav />
              <Link href="/" className="flex items-baseline gap-2 font-serif text-xl font-semibold tracking-tight text-pale">
                <span aria-hidden="true" className="font-rune text-[1.35rem] leading-none font-normal text-signal">ᛗ</span>
                Muninn
              </Link>
              <span className="hidden rounded border border-signal/50 bg-tint px-2 py-0.5 font-mono text-[10.5px] tracking-[0.16em] text-signal sm:inline">
                POSTGRESQL 19
              </span>
              <div className="ml-auto flex items-center gap-4">
                <Search />
                <Link
                  href="/yol-haritasi/"
                  className="font-mono text-[10.5px] tracking-[0.16em] text-muted uppercase hover:text-pale"
                >
                  Yol haritası
                </Link>
                <a
                  href="https://www.postgresql.org/docs/current/"
                  target="_blank"
                  rel="noreferrer"
                  className="hidden font-mono text-[10.5px] tracking-[0.16em] text-muted uppercase hover:text-pale md:inline"
                >
                  Resmi doküman ↗
                </a>
                <ThemeToggle />
              </div>
            </div>
          </header>

          {/* The sidebar is fixed on the left and the content leaves room for it.
              When the reader hides it, that room goes too (see globals.css), so
              the centered content moves to the middle of the screen. */}
          <aside className="site-sidebar fixed top-16 bottom-0 left-0 z-30 hidden w-72 overflow-y-auto border-r border-rule bg-ground px-5 pb-8 lg:block">
            <Sidebar />
          </aside>
          <main className="site-main min-w-0 lg:pl-72">{children}</main>
      </body>
    </html>
  );
}
