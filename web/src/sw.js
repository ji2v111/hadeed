// Written into dist by vite.config.ts. The app opens and works with no signal; the sync server lives on another address and is never touched.
const V = 'app-__V__', FIG = 'figures-2', CORE = __CORE__, STILLS = __STILLS__;
// The pictures of all exercises (6 MB) follow once the app itself is safe, and pick up where they stopped.
let busy = null; const stills = () => (busy ??= (async () => { const c = await caches.open(FIG), have = new Set((await c.keys()).map(r => new URL(r.url).pathname)), q = STILLS.filter(u => !have.has(u)); let bad = 0; await Promise.all(Array.from({ length: 6 }, async () => { for (let u; bad < 6 && (u = q.shift()); ) await c.add(u).catch(() => { bad++; }); })); })().finally(() => { busy = null; }));
self.addEventListener('install', e => e.waitUntil(caches.open(V).then(c => c.addAll(CORE.map(u => new Request(u, { cache: 'reload' }))))));
self.addEventListener('message', e => { if (e.data === 'go') self.skipWaiting(); if (e.data === 'stills') e.waitUntil(stills()); });
self.addEventListener('activate', e => e.waitUntil((async () => { for (const k of await caches.keys()) if (k !== V && k !== FIG) await caches.delete(k); await self.clients.claim(); })()));
self.addEventListener('fetch', e => {
  const u = new URL(e.request.url); if (e.request.method !== 'GET' || u.origin !== location.origin) return;
  if (e.request.mode === 'navigate') return e.respondWith(caches.match('/', { cacheName: V }).then(h => h || fetch(e.request)));
  e.respondWith((async () => {
    const h = await caches.match(e.request, { ignoreSearch: true, ignoreVary: true }); if (h) return ranged(e.request, h);
    const r = await fetch(e.request); if (r.ok && r.status === 200 && /^\/(figures|assets|sounds)\//.test(u.pathname)) (await caches.open(u.pathname.startsWith('/figures/') ? FIG : V)).put(u.pathname, r.clone()); return r;
  })());
});
// Safari asks for sounds in ranges.
async function ranged(q, r) { const m = /bytes=(\d+)-(\d*)/.exec(q.headers.get('range') ?? ''); if (!m) return r; const b = await r.arrayBuffer(), a = +m[1], z = m[2] ? +m[2] : b.byteLength - 1; return new Response(b.slice(a, z + 1), { status: 206, headers: { 'content-type': r.headers.get('content-type') ?? '', 'content-range': `bytes ${a}-${z}/${b.byteLength}`, 'accept-ranges': 'bytes' } }); }
