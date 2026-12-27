/* Keeps a copy of the site on the device, so it opens without internet. Rooms, friends and accounts still need a connection.
   Every release has its own complete copy, swapped in all at once, so old and new files never mix. */
const COPY = 'rtt-e5f8d79e', FILES = ["./", "data/coaches.js?v=e5f8d79e", "data/def.js?v=e5f8d79e", "data/players.js?v=e5f8d79e", "data/shop.js?v=e5f8d79e", "data/tend.js?v=e5f8d79e", "fonts/barlow-500.woff2", "fonts/barlow-700.woff2", "fonts/barlow-cond.woff2", "fonts/dseg7.woff2", "fonts/sofia-ext.woff2", "fonts/sofia.woff2", "img/grain.png", "img/icon-192.png", "js/calls.js?v=e5f8d79e", "js/card.js?v=e5f8d79e", "js/engine.js?v=e5f8d79e", "js/extra.js?v=e5f8d79e", "js/hoop.js?v=e5f8d79e", "js/looks.js?v=e5f8d79e", "js/online.js?v=e5f8d79e", "js/sound.js?v=e5f8d79e", "js/ui.js?v=e5f8d79e", "lib/supabase.js", "config.js", "manifest.webmanifest", "styles.css?v=e5f8d79e"];
self.addEventListener('install', e => e.waitUntil((async () => {
  const c = await caches.open(COPY);
  await Promise.all(FILES.map(async f => { const r = await fetch(f, { cache: 'reload' }); if (!r.ok) throw Error(f + ' ' + r.status); await c.put(f, r); }));
  await self.skipWaiting();
})()));
self.addEventListener('activate', e => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k.startsWith('rtt-') && k !== COPY) await caches.delete(k);
  await self.clients.claim();
})()));
self.addEventListener('fetch', e => {
  const r = e.request; if (r.method !== 'GET' || !r.url.startsWith(self.registration.scope)) return;
  e.respondWith(r.mode === 'navigate' ? page(r) : file(e, r));
});
async function page(r) { // the newest page if the internet answers within 3 seconds, the saved one if not
  const net = fetch(r), saved = await (await caches.open(COPY)).match('./');
  if (!saved) return net;
  try { const x = await Promise.race([net, new Promise(ok => setTimeout(ok, 3000))]); if (x && x.ok) return x; } catch { }
  net.catch(() => { }); return saved;
}
async function file(e, r) { // the saved file straight away, with a fresh copy fetched in the background for next time
  const c = await caches.open(COPY), hit = await c.match(r), net = fetch(r).then(async x => { if (x.status === 200) await c.put(r, x.clone()); return x; });
  if (!hit) return net;
  e.waitUntil(net.catch(() => { })); return hit;
}
