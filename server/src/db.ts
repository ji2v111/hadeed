import type { Env } from './env';
export type Coll = 'workouts' | 'routines' | 'folders' | 'measures' | 'custom';
export const COLLS: Coll[] = ['workouts', 'routines', 'folders', 'measures', 'custom'];
export interface Prefs { name?: string; lang?: 'ar' | 'en'; weightUnit?: 'kg' | 'lb'; distUnit?: string; bodyUnit?: string; firstDay?: number; countWarmups?: boolean; defaultRest?: number; tz?: string }
let ready: Promise<unknown> | null = null;
export const init = (env: Env) => (ready ??= env.DB.batch([
  env.DB.prepare('CREATE TABLE IF NOT EXISTS rec (coll TEXT NOT NULL, id TEXT NOT NULL, data TEXT, rev INTEGER NOT NULL, PRIMARY KEY (coll, id)) WITHOUT ROWID'),
  env.DB.prepare('CREATE INDEX IF NOT EXISTS rec_rev ON rec (rev)'),
  env.DB.prepare('CREATE TABLE IF NOT EXISTS meta (k TEXT PRIMARY KEY, v)'),
  env.DB.prepare("INSERT OR IGNORE INTO meta (k, v) VALUES ('rev', 0)"),
]).catch(e => { ready = null; throw e; }));
export interface Item { c: Coll; i: string; d: unknown }
/** All changes of one call share one revision and land in a single transaction. A null `d` is a deletion. */
export async function write(env: Env, items: Item[], prefs?: Prefs): Promise<number> {
  const q = [env.DB.prepare("UPDATE meta SET v = v + 1 WHERE k = 'rev'")];
  if (items.length) q.push(env.DB.prepare("INSERT INTO rec (coll, id, data, rev) SELECT json_extract(value, '$.c'), json_extract(value, '$.i'), json_extract(value, '$.d'), (SELECT v FROM meta WHERE k = 'rev') FROM json_each(?1) WHERE true ON CONFLICT (coll, id) DO UPDATE SET data = excluded.data, rev = excluded.rev").bind(JSON.stringify(items)));
  if (prefs) q.push(env.DB.prepare("INSERT INTO meta (k, v) VALUES ('prefs', ?1), ('synced', ?2) ON CONFLICT (k) DO UPDATE SET v = excluded.v").bind(JSON.stringify(prefs), Date.now()));
  q.push(env.DB.prepare("SELECT v FROM meta WHERE k = 'rev'")); const r = await env.DB.batch<{ v: number }>(q); return r[r.length - 1].results[0].v;
}
const PAGE = 1000;
export async function changes(env: Env, since: number, skip: Set<string>, now: number) {
  const { results } = await env.DB.prepare('SELECT coll, id, data, rev FROM rec WHERE rev > ?1 ORDER BY rev LIMIT ?2').bind(since, PAGE).all<{ coll: Coll; id: string; data: string | null; rev: number }>();
  let rows = results, rev = now, more = false;
  // One revision holds at most 450 rows, so cutting the last one always leaves progress.
  if (rows.length === PAGE) { const last = rows[rows.length - 1].rev; rows = rows.filter(r => r.rev < last); rev = rows[rows.length - 1].rev; more = true; }
  return { rev, more, items: rows.filter(r => !skip.has(`${r.coll}:${r.id}`)).map(r => ({ c: r.coll, i: r.id, d: r.data ? JSON.parse(r.data) : null })) };
}
export async function all<T>(env: Env, coll: Coll): Promise<T[]> { const { results } = await env.DB.prepare('SELECT data FROM rec WHERE coll = ?1 AND data IS NOT NULL').bind(coll).all<{ data: string }>(); return results.map(r => JSON.parse(r.data) as T); }
export async function meta(env: Env): Promise<{ prefs: Prefs; synced: number | null }> { const { results } = await env.DB.prepare("SELECT k, v FROM meta WHERE k IN ('prefs', 'synced')").all<{ k: string; v: string | number }>(); const m = Object.fromEntries(results.map(r => [r.k, r.v])); return { prefs: m.prefs ? JSON.parse(String(m.prefs)) : {}, synced: m.synced ? Number(m.synced) : null }; }
export const erase = (env: Env) => env.DB.batch([env.DB.prepare('DELETE FROM rec'), env.DB.prepare("DELETE FROM meta WHERE k <> 'rev'")]);
