import type { NextConfig } from "next";
import path from "path";

const nextConfig: NextConfig = {
  output: "standalone", // compiled, self-contained server for the prod Dockerfile
  outputFileTracingRoot: path.join(__dirname, "../../"), // monorepo: trace deps from repo root
  // Dev only. The app is opened on its OrbStack domain, not on localhost, and `next dev`
  // answers 403 to /_next/* requests (hot reload included) from any origin not listed here.
  allowedDevOrigins: ["__APP_NAME__.local"],
};

export default nextConfig;
