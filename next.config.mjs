import createMDX from "@next/mdx";

/** @type {import('next').NextConfig} */
const nextConfig = {
  // Static site: `next build` writes plain HTML/CSS/JS to `out/`.
  output: "export",
  // Published on GitHub Pages at lxppyter.github.io/muninn, so every link
  // and asset path starts with /muninn.
  basePath: "/muninn",
  // The search box needs the base path to load the Pagefind index.
  env: { NEXT_PUBLIC_BASE_PATH: "/muninn" },
  trailingSlash: true,
  images: { unoptimized: true },
  // Do not write AGENTS.md (editor-assistant instructions) into the project.
  agentRules: false,
  experimental: { agentUpgrade: false, agentFeedback: false },
  // MDX files can be pages.
  pageExtensions: ["ts", "tsx", "md", "mdx"],
  // Not supported together with `output: "export"` in this Next.js version.
  cacheComponents: false,
  partialPrefetching: false,
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

// remark-gfm: Markdown tables (| a | b |). Turbopack needs the plugin name as a string.
const withMDX = createMDX({
  options: { remarkPlugins: ["remark-gfm"] },
});

export default withMDX(nextConfig);
