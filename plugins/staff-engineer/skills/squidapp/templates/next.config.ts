import type { NextConfig } from "next";
import path from "path";

const nextConfig: NextConfig = {
  output: "standalone", // compiled, self-contained server for the prod Dockerfile
  outputFileTracingRoot: path.join(__dirname, "../../"), // monorepo: trace deps from repo root
  // Keep create-next-app's Tailwind loader when replacing its Next configuration.
  turbopack: {
    rules: { "*.css": { loaders: ["@tailwindcss/turbopack"], as: "*.css" } },
  },
  // Dev only. The app is opened on its local HTTPS address, not on localhost, and `next dev`
  // answers 403 to /_next/* requests (hot reload included) from any origin not listed here.
  allowedDevOrigins: ["__APP_NAME__.local", "__APP_NAME__.localhost"],
  // HSTS: production builds only (`next dev` never sends it), and never for localhost or a
  // *.local host (the production compose serves this same build on https://__APP_NAME__.local).
  async headers() {
    if (process.env.NODE_ENV !== "production") return [];
    return [
      {
        source: "/:path*",
        missing: [{ type: "host", value: "(?:localhost|127\\.0\\.0\\.1|.+\\.local(?:host)?)" }],
        headers: [{ key: "Strict-Transport-Security", value: "max-age=31536000; includeSubDomains" }],
      },
    ];
  },
};

export default nextConfig;
