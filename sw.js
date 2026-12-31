/* Keeps a copy of the site on the device, so it opens without internet. Rooms, friends and accounts still need a connection.
   Every release has its own complete copy, swapped in all at once, so old and new files never mix. */
const COPY = 'rtt-bf823b7a', FILES = ["./", "data/coaches.js?v=bf823b7a", "data/def.js?v=bf823b7a", "data/greats.js?v=bf823b7a", "data/legends.js?v=bf823b7a", "data/players.js?v=bf823b7a", "data/shop.js?v=bf823b7a", "data/tend.js?v=bf823b7a", "fonts/barlow-500.woff2", "fonts/barlow-700.woff2", "fonts/barlow-cond.woff2", "fonts/dseg7.woff2", "fonts/sofia-ext.woff2", "fonts/sofia.woff2", "img/badge.png", "img/grain.png", "img/icon-192.png", "js/calls.js?v=bf823b7a", "js/card.js?v=bf823b7a", "js/career.js?v=bf823b7a", "js/dunk.js?v=bf823b7a", "js/engine.js?v=bf823b7a", "js/extra.js?v=bf823b7a", "js/hoop.js?v=bf823b7a", "js/live.js?v=bf823b7a", "js/looks.js?v=bf823b7a", "js/more.js?v=bf823b7a", "js/online.js?v=bf823b7a", "js/shoe.js?v=bf823b7a", "js/sound.js?v=bf823b7a", "js/ui.js?v=bf823b7a", "lib/supabase.js", "config.js", "manifest.webmanifest", "styles.css?v=bf823b7a"];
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
/* Notifications. A push arrives empty, so ask the database what the news is. The page leaves the address of the database in the "push-conf" copy. */
self.addEventListener('push', e => e.waitUntil(news()));
async function news() {
  let l = [], ok = false;
  try {
    const q = await (await (await caches.open('push-conf')).match('conf')).json(), sub = await self.registration.pushManager.getSubscription();
    const r = await fetch(q.url + '/rest/v1/rpc/push_read', { method: 'POST', headers: { apikey: q.key, 'Content-Type': 'application/json' }, body: JSON.stringify({ e: sub.endpoint }) }); if (r.ok) { l = await r.json(); ok = true; }
  } catch { }
  const apple = /iPhone|iPad|Macintosh/.test(navigator.userAgent) && !/Chrome|Firefox/.test(navigator.userAgent), looking = !apple && (await clients.matchAll({ type: 'window' })).some(c => c.visibilityState === 'visible');
  if (looking) l = l.filter(x => x.kind === 'test');   // somebody who has the game open sees it there. Apple wants every push shown
  else if (!l.length) { if (ok) { const old = (await self.registration.getNotifications()).at(-1); if (old) return show({ title: old.title, body: old.body, url: old.data, tag: old.tag, quiet: true }); } l = [{ id: 0, kind: 'news', title: 'Run The Table', body: 'Something happened while you were away. Tap to look.', url: '' }]; }   // two pushes at once: the first one already showed both
  for (const x of l) await show({ ...x, tag: x.kind === 'invite' || x.kind === 'start' ? 'room' + x.url : x.kind + x.id });
}
const show = x => self.registration.showNotification(x.title, { body: x.body, tag: x.tag, data: x.url || '', icon: 'img/icon-192.png', badge: 'img/badge.png', renotify: !x.quiet, silent: !!x.quiet });
self.addEventListener('notificationclick', e => { e.notification.close(); e.waitUntil(open_(e.notification.data || '')); });
async function open_(u) {
  const c = (await clients.matchAll({ type: 'window', includeUncontrolled: true })).find(c => c.url.startsWith(self.registration.scope));
  if (!c) return clients.openWindow(new URL(u || './', self.registration.scope).href); try { await c.focus(); } catch { } c.postMessage({ go: u });
}
