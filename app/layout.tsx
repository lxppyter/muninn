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
