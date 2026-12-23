// Server-side rendered (SSR) homepage.
// Vercel rewrites "/" to this function, which renders index.html on the server
// and injects host-aware, dynamic SEO tags on every request.
const fs = require("fs");
const path = require("path");

const CANONICAL_HOSTS = new Set([
  "mech-runner.adnantabrezi.me",
  "www.mech-runner.adnantabrezi.me",
]);
const PROD_ORIGIN = "https://mech-runner.adnantabrezi.me";

function firstHeader(value, fallback) {
  if (!value) return fallback;
  return String(value).split(",")[0].trim() || fallback;
}

function safeHost(value) {
  const host = String(value || "").toLowerCase();
  return /^[a-z0-9.-]+(:\d+)?$/.test(host) ? host : "";
}

function escapeAttr(value) {
  return String(value)
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

module.exports = (req, res) => {
  let html;
  const candidates = ["_template.html", "home.html", "index.html"];
  for (const file of candidates) {
    try {
      html = fs.readFileSync(path.join(process.cwd(), file), "utf8");
      break;
    } catch (err) {
      /* try the next candidate */
    }
  }
  if (!html) {
    res.statusCode = 500;
    res.setHeader("Content-Type", "text/plain; charset=utf-8");
    return res.end("SSR template missing");
  }

  const proto = firstHeader(req.headers["x-forwarded-proto"], "https") === "http" ? "http" : "https";
  const host = safeHost(firstHeader(req.headers["x-forwarded-host"] || req.headers.host, "")) ||
    "mech-runner.adnantabrezi.me";

  const isCanonicalHost = CANONICAL_HOSTS.has(host);
  const origin = isCanonicalHost ? `${proto}://${host}` : PROD_ORIGIN;
  const canonical = `${origin}/`;
  const image = `${origin}/TemplateData/og-image.png`;
  const robots = isCanonicalHost
    ? "index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1"
    : "noindex, nofollow";

  const replaceTag = (pattern, markup) => {
    html = html.replace(pattern, markup);
  };

  replaceTag(
    /<link\b[^>]*\bid="seo-canonical"[^>]*>/i,
    `<link rel="canonical" href="${escapeAttr(canonical)}" id="seo-canonical">`
  );
  replaceTag(
    /<meta\b[^>]*\bid="seo-og-url"[^>]*>/i,
    `<meta property="og:url" content="${escapeAttr(canonical)}" id="seo-og-url">`
  );
  replaceTag(
    /<meta\b[^>]*\bid="seo-og-image"[^>]*>/i,
    `<meta property="og:image" content="${escapeAttr(image)}" id="seo-og-image">`
  );
  replaceTag(
    /<meta\b[^>]*\bid="seo-og-image-secure"[^>]*>/i,
    `<meta property="og:image:secure_url" content="${escapeAttr(image)}" id="seo-og-image-secure">`
  );
  replaceTag(
    /<meta\b[^>]*\bid="seo-twitter-image"[^>]*>/i,
    `<meta name="twitter:image" content="${escapeAttr(image)}" id="seo-twitter-image">`
  );
  // Dynamic robots directive for preview / non-canonical hosts.
  replaceTag(
    /<meta\b[^>]*\bname="robots"[^>]*>/i,
    `<meta name="robots" content="${robots}">`
  );

  res.statusCode = 200;
  res.setHeader("Content-Type", "text/html; charset=utf-8");
  res.setHeader("Cache-Control", "public, max-age=0, s-maxage=300, stale-while-revalidate=86400");
  res.setHeader("X-Robots-Tag", robots);
  res.setHeader("Link", `<${canonical}>; rel="canonical"`);
  res.setHeader("Vary", "X-Forwarded-Host");
  res.end(html);
};
