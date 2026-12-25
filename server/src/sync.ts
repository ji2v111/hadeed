import { changes, COLLS, erase, init, write, type Coll, type Item, type Prefs } from './db'; import { keyOk, type Env } from './env';
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'authorization, content-type', 'access-control-allow-methods': 'GET, POST, DELETE', 'cache-control': 'no-store' };
const json = (x: unknown, status = 200) => Response.json(x, { status, headers: CORS });
const okId = (x: unknown): x is string => typeof x === 'string' && x.length > 0 && x.length < 200;
/** The phone's side: it sends its own changes and gets back what changed here. */
export async function sync(req: Request, env: Env): Promise<Response> {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (!(await keyOk(env, req.headers.get('authorization')?.replace(/^Bearer /i, '')))) return json({ error: 'key' }, 401);
  await init(env); if (req.method === 'GET') return json({ app: 'hadeed', v: 1 }); if (req.method === 'DELETE') { await erase(env); return json({ ok: true }); } if (req.method !== 'POST') return json({ error: 'method' }, 405);
  if (Number(req.headers.get('content-length') ?? 0) > 4e6) return json({ error: 'size' }, 413);
  const b = (await req.json().catch(() => null)) as { since?: number; up?: { c: Coll; i: string; d: Record<string, unknown> }[]; del?: { c: Coll; i: string }[]; prefs?: Prefs } | null; if (!b || !Array.isArray(b.up) || !Array.isArray(b.del) || b.up.length > 150 || b.del.length > 300) return json({ error: 'body' }, 400);
  const good = (x: { c: Coll; i: string }) => COLLS.includes(x?.c) && okId(x?.i);
  // The app never sends private workouts; this is the second lock on that door.
  const items: Item[] = [...b.up.filter(x => good(x) && x.d && typeof x.d === 'object' && !(x.c === 'workouts' && x.d.private)).map(({ c, i, d }) => ({ c, i, d })), ...b.del.filter(good).map(({ c, i }) => ({ c, i, d: null }))];
  const rev = await write(env, items, b.prefs); return json(await changes(env, Number(b.since) || 0, new Set(items.map(x => `${x.c}:${x.i}`)), rev));
}
