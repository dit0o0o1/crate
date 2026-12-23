// Minimal pass-through service worker so browsers recognize Crate as an installable PWA
// without ever caching private API responses or stale auth cookies.
self.addEventListener("install", () => {
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(self.clients.claim());
});
