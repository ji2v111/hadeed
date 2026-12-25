import * as db from './db'; import { create } from 'zustand';
import { get, useStore, type Coll } from './store'; import { diff, merge, SYNCED } from './syncCore';
export type SyncErr = 'net' | 'key' | 'url' | 'server';
interface Link { url: string | null; busy: boolean; last: number | null; err: SyncErr | null; pulled: number; pending: number; online: boolean }
export const useLink = create<Link>(() => ({ url: null, busy: false, last: null, err: null, pulled: 0, pending: 0, online: navigator.onLine }));
export type SyncState = 'unlinked' | 'offline' | 'busy' | 'failed' | 'waiting' | 'synced';
export const syncState = (l: Link): SyncState => (!l.url ? 'unlinked' : !l.online ? 'offline' : l.busy ? 'busy' : l.err ? 'failed' : l.pending ? 'waiting' : 'synced');
const META = 's:meta', KEY = 's:key'; let meta: { url: string; since: number; sent: Record<string, string>; last?: number } | null = null, key = '', epoch = 0;
const sec = { get: () => db.getItem<string>(KEY), set: (v: string) => db.write([[KEY, v]]), del: () => db.write([], [KEY]) };
const save = () => (meta ? db.write([[META, meta]]) : db.write([], [META]));
const count = () => { const n = meta ? diff(get(), meta.sent) : null; useLink.setState({ pending: n ? n.up.length + n.del.length : 0 }); };
export const cleanUrl = (u: string) => { let x = u.trim().replace(/\/+$/, '').replace(/\/mcp$/, ''); if (!/^https?:\/\//.test(x)) x = 'https://' + x; try { const p = new URL(x); return p.protocol === 'https:' || ['localhost', '127.0.0.1'].includes(p.hostname) ? p.origin : null; } catch { return null; } };
async function call(url: string, k: string, body: unknown, method = 'POST') {
  const c = new AbortController(), x = setTimeout(() => c.abort(), 25000);
  try { const r = await fetch(url + '/sync', { method, signal: c.signal, headers: { authorization: `Bearer ${k}`, 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined }).catch(() => { throw 'net' as SyncErr; }); if (r.status === 401) throw 'key' as SyncErr; if (r.status === 404) throw 'url' as SyncErr; if (!r.ok) throw 'server' as SyncErr; return await r.json().catch(() => { throw 'url' as SyncErr; }); } finally { clearTimeout(x); }
}
const prefs = () => { const s = get().settings; return { name: s.name, lang: s.lang, weightUnit: s.weightUnit, distUnit: s.distUnit, bodyUnit: s.bodyUnit, firstDay: s.firstDay, countWarmups: s.countWarmups, defaultRest: s.defaultRest, tz: Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC' }; };
const SETTLE = 2000, WAIT = [5, 15, 45, 120, 300]; let running: Promise<boolean> | null = null, again = false, timer = 0, attempt = 0, applying = false;
const later = (ms: number) => { clearTimeout(timer); timer = window.setTimeout(() => void syncNow(), ms); };
export function syncNow(): Promise<boolean> {
  if (running) { again = true; return running; } if (!meta || !key) return Promise.resolve(false); clearTimeout(timer);
  running = go().then(ok => { running = null; count(); const { online, err } = useLink.getState(); if (ok) { attempt = 0; if (again) later(SETTLE); } else if (online && (err === 'net' || err === 'server')) later(WAIT[Math.min(attempt++, WAIT.length - 1)] * 1000); again = false; return ok; }); return running;
}
async function go(): Promise<boolean> {
  if (!meta || !key) return false; const me = epoch, m = meta; useLink.setState({ busy: true, err: null });
  try {
    let pulled = 0;
    for (let more = true; more;) {
      const d = diff(get(), m.sent), up = d.up.slice(0, 150), del = d.del.slice(0, 300);
      const r = await call(m.url, key, { since: m.since, up, del, prefs: prefs() }); if (me !== epoch) return false; if (typeof r?.rev !== 'number' || !Array.isArray(r.items)) throw 'url' as SyncErr;
      const sent = { ...m.sent }; up.forEach(u => { sent[`${u.c}:${u.i}`] = d.now[`${u.c}:${u.i}`]; }); del.forEach(u => { delete sent[`${u.c}:${u.i}`]; });
      const x = merge(get(), sent, r.items); m.sent = x.sent; m.since = r.rev; pulled += x.n;
      if (x.n) { applying = true; useStore.setState(Object.fromEntries(SYNCED.map(c => [c, x.next[c as Coll]])) as never); applying = false; }
      more = !!r.more || d.up.length > up.length || d.del.length > del.length;
    }
    m.last = Date.now(); await save(); useLink.setState({ busy: false, last: m.last, pulled }); return true;
  } catch (e) { if (me === epoch) { await save(); useLink.setState({ busy: false, err: typeof e === 'string' ? (e as SyncErr) : 'server' }); } return false; }
}
export async function link(u: string, k: string): Promise<SyncErr | null> {
  const url = cleanUrl(u); if (!url) return 'url'; try { const r = await call(url, k.trim(), null, 'GET'); if (r?.app !== 'hadeed') return 'url'; } catch (e) { return typeof e === 'string' ? (e as SyncErr) : 'server'; }
  epoch++; key = k.trim(); meta = { url, since: 0, sent: {} }; await sec.set(key); await save(); useLink.setState({ url, last: null, err: null }); again = false; if (running) await running.catch(() => 0); count(); void syncNow(); return null;
}
export async function unlink() { epoch++; meta = null; key = ''; await sec.del(); await save(); useLink.setState({ url: null, busy: false, last: null, err: null, pulled: 0, pending: 0 }); clearTimeout(timer); }
/** Removes everything on the server, then disconnects. The phone keeps its data. */
export async function eraseServer(): Promise<boolean> { if (!meta) return false; try { await call(meta.url, key, null, 'DELETE'); } catch { return false; } await unlink(); return true; }
export async function autoSync() {
  const m = await db.getItem<NonNullable<typeof meta>>(META); if (m) { meta = m; key = (await sec.get()) ?? ''; useLink.setState({ url: m.url, last: m.last ?? null, err: key ? null : 'key' }); count(); void syncNow(); }
  let x = 0; useStore.subscribe((s, o) => { if (meta && !applying && (s.settings !== o.settings || SYNCED.some(c => s[c] !== o[c]))) { clearTimeout(x); x = window.setTimeout(count, 60); if (running) again = true; else later(SETTLE); } });
  const net = () => { useLink.setState({ online: navigator.onLine }); if (navigator.onLine && meta) { attempt = 0; void syncNow(); } }; addEventListener('online', net); addEventListener('offline', net);
  document.addEventListener('visibilitychange', () => { if (meta && (document.visibilityState === 'visible' || useLink.getState().pending)) void syncNow(); });
}
