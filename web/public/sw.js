// Only the public, static Crate shell and versioned Next assets go here.
const SHELL = "crate-shell-v1";
const root = new URL("/", self.location.origin).href;
const asset = url => url.origin === self.location.origin &&
  url.pathname.startsWith("/_next/static/") && /\.(js|css|woff2)$/.test(url.pathname);

async function prepare() {
  const cache = await caches.open(SHELL);
  const response = await fetch(root, { cache: "no-cache" });
  if (!response.ok || response.redirected || !response.headers.get("content-type")?.includes("text/html")) return;
  const html = await response.clone().text();
  const urls = [...new Set(Array.from(html.matchAll(/(?:src|href)="([^"]+)"/g),
    m => new URL(m[1].replaceAll("&amp;", "&"), root)).filter(asset).map(u => u.href))];
  if (!urls.some(url => new URL(url).pathname.endsWith(".js"))) return;
  const previous = await cache.match(root);
  if (previous && await previous.text() === html && (await Promise.all(urls.map(url => cache.match(url)))).every(Boolean)) return;
  await Promise.all(urls.map(async url => {
    if (await cache.match(url)) return;
    const file = await fetch(url);
    if (!file.ok || file.redirected || file.headers.get("content-type")?.includes("text/html")) throw Error("Missing asset");
    await cache.put(url, file);
  }));
  await cache.put(root, response);
  const keep = new Set([root, ...urls]);
  for (const request of await cache.keys()) if (!keep.has(request.url)) await cache.delete(request);
}

self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));
self.addEventListener("activate", event => event.waitUntil(self.clients.claim()));
self.addEventListener("message", event => {
  if (event.data === "prepare-shell") event.waitUntil(prepare().catch(() => {}));
});

self.addEventListener("fetch", event => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== "GET" || url.origin !== self.location.origin) return;
  if (asset(url)) {
    event.respondWith(caches.open(SHELL).then(cache => cache.match(request)).catch(() => null)
      .then(hit => hit || fetch(request)));
  } else if (request.mode === "navigate" && url.href === root) {
    event.respondWith(fetch(request).catch(async () => {
      const hit = await (await caches.open(SHELL)).match(root);
      return hit || Response.error();
    }));
  }
});
