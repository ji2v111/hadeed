import * as db from './db';
import { create } from 'zustand';
import { useMemo } from 'react';
import type { Active, Exercise, Folder, Measure, Routine, Settings, WEx, Workout } from './types';
import data from '../../../App/Resources/data/exercises.json';
import { computeRecords, lastSets, totals, uid, type ExMap, type Records } from './calc';

export const LIB = data as unknown as Exercise[];
export const defaults: Settings = {
  chosen: false, lang: 'ar', theme: 'dark', name: '', username: '', bio: '', link: '', sex: 'male', birth: '',
  weightUnit: 'kg', distUnit: 'km', bodyUnit: 'cm', firstDay: 6,
  timerSound: 'bell', timerVol: 'normal', checkVol: 'low', prVol: 'normal',
  defaultRest: 90, prev: 'any', warmupCalc: true, warmupSets: [{ pct: 40, reps: 10 }, { pct: 60, reps: 6 }, { pct: 80, reps: 3 }], plateRound: 2.5, dbRound: 2,
  countWarmups: true, keepAwake: true, plateCalc: true, rpe: false, smartSS: true, inlineTimer: true, livePR: true, notifyRest: true,
  publicDefault: true, plates: [25, 20, 15, 10, 5, 2.5, 1.25], platesOn: [25, 20, 15, 10, 5, 2.5, 1.25], bars: [20, 15, 10], bar: 20,
  unitFor: {}, restFor: {}, barFor: {}, pinned: {},
};
/** Editor drafts: a routine being built, or a finished workout being edited. */
export type Draft = { kind: 'routine'; id: string; title: string; notes?: string; folderId?: string; isNew: boolean; exs: WEx[]; trainer?: boolean } | { kind: 'workout'; id: string; title: string; exs: WEx[] };
export interface Rest { end: number; total: number; exId?: string }
type Id<T> = Record<string, T>;
export interface State {
  ready: boolean; workouts: Id<Workout>; routines: Id<Routine>; folders: Id<Folder>; measures: Id<Measure>; custom: Id<Exercise>;
  settings: Settings; active: Active | null; rest: Rest | null; draft: Draft | null;
  set: (p: Partial<State> | ((s: State) => Partial<State>)) => void;
  setS: (p: Partial<Settings>) => void;
  put: <K extends Coll>(k: K, v: State[K][string]) => void;
  putMany: <K extends Coll>(k: K, v: State[K][string][]) => void;
  del: (k: Coll, id: string) => void;
}
const COLLS = ['workouts', 'routines', 'folders', 'measures', 'custom'] as const;
export type Coll = (typeof COLLS)[number];
export const useStore = create<State>((set) => ({
  ready: false, workouts: {}, routines: {}, folders: {}, measures: {}, custom: {}, settings: defaults, active: null, rest: null, draft: null,
  set: p => set(p as never),
  setS: p => set(s => ({ settings: { ...s.settings, ...p } })),
  put: (k, v) => set(s => ({ [k]: { ...s[k], [v.id]: v } }) as never),
  putMany: (k, v) => set(s => ({ [k]: { ...s[k], ...Object.fromEntries(v.map(x => [x.id, x])) } }) as never),
  del: (k, id) => set(s => { const c = { ...s[k] } as Id<unknown>; delete c[id]; return { [k]: c } as never; }),
}));
export const get = () => useStore.getState();
export const S = <T,>(f: (s: State) => T) => useStore(f);
export const useSettings = () => useStore(s => s.settings);

/* ---------- persistence: one key per record, only changed records are written ---------- */
let queue: Promise<unknown> = Promise.resolve(), onError: (e: unknown) => void = () => {};
export const onStorageError = (f: typeof onError) => { onError = f; };
const write = (sets: [string, unknown][], dels: string[]) => { queue = queue.then(() => db.write(sets, dels)).catch(e => onError(e)); };
export const flush = () => queue;
/** Another open tab writes too; it is told which records changed. */
const wire = typeof BroadcastChannel === 'undefined' ? null : new BroadcastChannel('hadeed'); let quiet = false;
const place = (p: Record<string, unknown>, k: string, o: unknown) => { const [, c, ...r] = k.split(':'), id = r.join(':'); if (id && (COLLS as readonly string[]).includes(c)) (p[c] as Id<unknown>)[id] = o; else if (c === 'settings') p.settings = { ...defaults, ...(o as object) }; else if (c === 'active' || c === 'rest') p[c] = o; };
export async function load() {
  const p: Record<string, unknown> = Object.fromEntries(COLLS.map(c => [c, {}])); for (const [k, v] of await db.entries('h:')) place(p, k, v);
  useStore.setState({ ...p, ready: true });
  useStore.subscribe((s, o) => {
    if (s.settings !== o.settings) look(s.settings); if (quiet) return;
    const sets: [string, unknown][] = [], dels: string[] = [];
    for (const c of COLLS) if (s[c] !== o[c]) {
      for (const id in s[c]) if (s[c][id] !== o[c][id]) sets.push([`h:${c}:${id}`, s[c][id]]);
      for (const id in o[c]) if (!(id in s[c])) dels.push(`h:${c}:${id}`);
    }
    for (const k of ['settings', 'active', 'rest'] as const) if (s[k] !== o[k]) { if (s[k]) sets.push([`h:${k}`, s[k]]); else dels.push(`h:${k}`); }
    if (sets.length || dels.length) { write(sets, dels); wire?.postMessage({ sets, dels }); }
  });
  wire?.addEventListener('message', e => {
    const { sets, dels } = e.data as { sets: [string, unknown][]; dels: string[] }, s = get(), p: Record<string, unknown> = Object.fromEntries(COLLS.map(c => [c, { ...s[c] }]));
    for (const [k, v] of sets) place(p, k, v); for (const k of dels) { const [, c, ...r] = k.split(':'); if (r.length) delete (p[c] as Id<unknown>)[r.join(':')]; else p[c] = null; }
    quiet = true; try { useStore.setState(p); } finally { quiet = false; }
  });
  look(get().settings); navigator.storage?.persist?.().catch(() => {});
}
/** Remembered outside the database so the first paint already has the right colours and direction. */
const look = (s: Settings) => { try { localStorage.setItem('look', JSON.stringify({ theme: s.theme, lang: s.lang })); } catch { /* private mode */ } };
export const wipe = async () => { const { lang, theme } = get().settings; useStore.setState({ workouts: {}, routines: {}, folders: {}, measures: {}, custom: {}, settings: { ...defaults, lang, theme, chosen: true }, active: null, rest: null, draft: null }); await flush(); const m = await db.entries('m:'); await db.write([], m.map(x => x[0])); };

/* ---------- selectors ---------- */
const memo1 = <A, R>(f: (a: A) => R) => { let a: A, r: R, has = false; return (x: A): R => { if (!has || x !== a) { a = x; r = f(x); has = true; } return r; }; };
const base: ExMap = Object.fromEntries(LIB.map(e => [e.id, e]));
export const exMap = memo1((c: Id<Exercise>): ExMap => ({ ...base, ...c }));
export const sorted = memo1((w: Id<Workout>) => Object.values(w).sort((a, b) => b.start - a.start));
export const useExMap = () => exMap(useStore(s => s.custom));
export const useWorkouts = () => sorted(useStore(s => s.workouts));
let rk: unknown[] = [], rv: Records;
export function records(s: State = get()): Records {
  const k = [s.workouts, s.custom, s.settings.countWarmups];
  if (k.some((x, i) => x !== rk[i])) { rk = k; rv = computeRecords(Object.values(s.workouts), exMap(s.custom), s.settings.countWarmups); }
  return rv;
}
export const useRecords = () => { const a = useStore(s => s.workouts), b = useStore(s => s.custom), c = useStore(s => s.settings.countWarmups); return useMemo(() => records(), [a, b, c]); };
export const latestBW = (s: State = get(), before = Infinity) => Object.values(s.measures).filter(m => m.v.weight && new Date(m.date + 'T00:00').getTime() <= before).sort((a, b) => b.date.localeCompare(a.date))[0]?.v.weight;
export const cloneExs = (exs: WEx[], keepDone = false): WEx[] => exs.map(e => ({ ...e, id: uid(), sets: e.sets.map(s => ({ ...s, id: uid(), done: keepDone ? s.done : undefined, ...(keepDone ? {} : { rpe: undefined }) })) }));

export const total = (w: Pick<Workout, 'exs' | 'bw'>) => { const s = get(); return totals(w.exs, exMap(s.custom), s.settings.countWarmups, w.bw); };
export const last = (exId: string, routineId?: string) => { const s = get(); return lastSets(sorted(s.workouts), exId, s.settings.prev, routineId); };
export const exOf = (id: string): Exercise | undefined => get().custom[id] ?? base[id];
export const byName: Record<string, Exercise> = Object.fromEntries(LIB.map(e => [e.name, e]));
const byIdx = memo1((m: Id<{ id: string; idx: number }>) => Object.values(m).sort((a, b) => a.idx - b.idx || (a.id < b.id ? -1 : 1)));
export const routineList = () => byIdx(get().routines) as Routine[];
const byIdxF = memo1((m: Id<Folder>) => Object.values(m).sort((a, b) => a.idx - b.idx || (a.id < b.id ? -1 : 1))); export const folderList = () => byIdxF(get().folders);
export const measureList = () => Object.values(get().measures).sort((a, b) => b.date.localeCompare(a.date));
export const nextIdx = () => Math.max(-1, ...Object.values(get().routines).map(r => r.idx)) + 1;
/** The routine to do next: the one waiting longest, trainer program first. */
export function nextRoutine(): Routine | undefined { const l = routineList(), tr = l.filter(r => r.trainer), p = tr.length ? tr : l, at: Record<string, number> = {}; for (const w of sorted(get().workouts)) if (w.routineId) at[w.routineId] ??= w.start; return [...p].sort((a, b) => (at[a.id] ?? 0) - (at[b.id] ?? 0) || a.idx - b.idx)[0]; }
