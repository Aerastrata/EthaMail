/* The old React client registered a service worker at /sw.js that cached the
 * app shell. The site is now the Flutter build, so this replacement clears
 * those caches and unregisters itself; browsers pick it up on their next
 * update check and then load the new site straight from the server. */
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(keys.filter((k) => k.startsWith("ethamail-")).map((k) => caches.delete(k)));
      await self.registration.unregister();
      const clients = await self.clients.matchAll({ type: "window" });
      clients.forEach((c) => c.navigate(c.url));
    })(),
  );
});
