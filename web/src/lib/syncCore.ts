import type { Coll, State } from './store';
/** What leaves the phone: every collection except private workouts, and never a photo or a local file path. */
export const SYNCED: Coll[] = ['workouts', 'routines', 'folders', 'measures', 'custom'];
type Rec = Record<string, unknown>;
export const clean = (c: Coll, v: unknown): Rec | null => {
  const { media, photo, image, ...r } = v as Rec; if (c === 'workouts' && r.private) return null; return r;
};
export const hash = (s: string) => { let a = 0x811c9dc5, b = 5381; for (let i = 0; i < s.length; i++) { const x = s.charCodeAt(i); a = Math.imul(a ^ x, 0x01000193); b = (Math.imul(b, 33) + x) | 0; } return (a >>> 0).toString(36) + (b >>> 0).toString(36); };
/** Key order must not matter, because the server sends JSON back. */
export const stable = (v: unknown): string => JSON.stringify(v, (_, x) => (x && typeof x === 'object' && !Array.isArray(x) ? Object.fromEntries(Object.entries(x).filter(([, y]) => y !== undefined).sort(([p], [q]) => (p < q ? -1 : 1))) : x));
export interface Up { c: Coll; i: string; d: Rec }
export function diff(s: Pick<State, Coll>, sent: Record<string, string>) {
  const up: Up[] = [], del: { c: Coll; i: string }[] = [], now: Record<string, string> = {};
  for (const c of SYNCED) for (const i in s[c]) { const d = clean(c, s[c][i]); if (!d) continue; const k = `${c}:${i}`, h = hash(stable(d)); now[k] = h; if (sent[k] !== h) up.push({ c, i, d }); }
  for (const k in sent) if (!(k in now)) { const n = k.indexOf(':'); del.push({ c: k.slice(0, n) as Coll, i: k.slice(n + 1) }); }
  return { up, del, now };
}
/** Applies what came from the server. A record edited on the phone meanwhile is left alone and wins on the next round. */
export function merge(s: Pick<State, Coll>, sent: Record<string, string>, items: { c: Coll; i: string; d: Rec | null }[]) {
  const next = { ...s } as Record<Coll, Record<string, unknown>>, out = { ...sent }; let n = 0;
  for (const { c, i, d } of items) {
    if (!SYNCED.includes(c)) continue; const k = `${c}:${i}`, cur = next[c][i], cl = cur ? clean(c, cur) : null;
    if (cur && (!cl || hash(stable(cl)) !== sent[k])) continue;
    if (!cur && sent[k]) continue;
    const col = { ...next[c] }; if (d) { const o = (cur ?? {}) as Rec; col[i] = { ...d, id: i, ...(o.media ? { media: o.media } : {}), ...(o.photo ? { photo: o.photo } : {}), ...(o.image ? { image: o.image } : {}) }; out[k] = hash(stable(clean(c, col[i])!)); } else { delete col[i]; delete out[k]; }
    next[c] = col; n++;
  }
  return { next: next as unknown as Pick<State, Coll>, sent: out, n };
}
