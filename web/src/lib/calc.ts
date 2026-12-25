import type { Exercise, ExType, PRType, SetType, Workout, WEx, WSet, Settings } from './types';

export const LB = 0.45359237;
export const uid = () => Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
export const round = (n: number, d = 2) => { const f = 10 ** d; return Math.round((n + Number.EPSILON) * f) / f; };

/** Rep → % of 1RM table (reps 1..30). Above 30 reps it stays at 50%. */
const PCT = [100, 97, 94, 92, 89, 86, 83, 81, 78, 75, 73, 71, 70, 68, 67, 65, 64, 63, 61, 60, 59, 58, 57, 56, 55, 54, 53, 52, 51, 50];
export const oneRM = (kg: number, reps: number) => (reps < 1 || !kg ? 0 : kg / (PCT[Math.min(Math.floor(reps), 30) - 1] / 100));

export const hasWeight = (t: ExType) => t === 'weight_reps' || t === 'weighted_bodyweight' || t === 'assisted_bodyweight' || t === 'weight_duration' || t === 'short_distance_weight';
export const hasReps = (t: ExType) => t === 'weight_reps' || t === 'reps_only' || t === 'weighted_bodyweight' || t === 'assisted_bodyweight';
export const hasTime = (t: ExType) => t === 'duration' || t === 'weight_duration' || t === 'distance_duration';
export const hasDist = (t: ExType) => t === 'distance_duration' || t === 'short_distance_weight';

export type ExMap = Record<string, Exercise | undefined>;
export function setVolume(s: WSet, ex: Exercise | undefined, bw = 0): number {
  if (!ex || !s.reps) return 0;
  switch (ex.type) {
    case 'weight_reps': return (s.kg ?? 0) * s.reps;
    case 'weighted_bodyweight': return ((ex.bw && bw ? bw : 0) + (s.kg ?? 0)) * s.reps;
    case 'assisted_bodyweight': return bw ? Math.max(0, bw - (s.kg ?? 0)) * s.reps : 0;
    default: return 0;
  }
}
export const counted = (s: WSet, warm: boolean) => !!s.done && (warm || s.type !== 'warmup');
export function totals(exs: WEx[], map: ExMap, warm: boolean, bw?: number) {
  let vol = 0, sets = 0, reps = 0;
  for (const e of exs) for (const s of e.sets) if (counted(s, warm)) { sets++; reps += s.reps ?? 0; vol += setVolume(s, map[e.exId], bw); }
  return { vol, sets, reps };
}

/** Which records each exercise type can earn. */
export const PRS: Record<ExType, PRType[]> = {
  weight_reps: ['weight', '1rm', 'setvol', 'sessvol'], assisted_bodyweight: ['reps', 'sessreps'], reps_only: ['reps', 'sessreps'],
  weighted_bodyweight: ['weight', 'setvol'], duration: ['time'], weight_duration: ['weight', 'time'], distance_duration: ['dist', 'time'], short_distance_weight: ['weight', 'dist'],
};
export function setMetric(p: PRType, s: WSet, ex: Exercise, bw?: number): number {
  switch (p) {
    case 'weight': return s.kg ?? 0;
    case '1rm': return oneRM(s.kg ?? 0, s.reps ?? 0);
    case 'setvol': return setVolume(s, ex, bw);
    case 'reps': return s.reps ?? 0;
    case 'time': return s.sec ?? 0;
    case 'dist': return s.m ?? 0;
    default: return 0;
  }
}
export function sessionMetric(p: PRType, sets: WSet[], ex: Exercise, warm: boolean, bw?: number): number {
  const ok = sets.filter(s => counted(s, warm));
  if (p === 'sessvol') return ok.reduce((a, s) => a + setVolume(s, ex, bw), 0);
  if (p === 'sessreps') return ok.reduce((a, s) => a + (s.reps ?? 0), 0);
  return ok.reduce((a, s) => Math.max(a, setMetric(p, s, ex, bw)), 0);
}
const isSess = (p: PRType) => p === 'sessvol' || p === 'sessreps';
export interface PRHit { type: PRType; value: number; exId: string }
export type Best = Partial<Record<PRType, number>>;
export interface Records { bySet: Record<string, PRHit[]>; byWorkout: Record<string, PRHit[]>; best: Record<string, Best> }

/** Walks history oldest → newest. The first time an exercise is logged sets the baseline and earns no medal. */
export function computeRecords(ws: Workout[], map: ExMap, warm: boolean): Records {
  const r: Records = { bySet: {}, byWorkout: {}, best: {} };
  for (const w of [...ws].sort((a, b) => a.start - b.start)) {
    const byEx = new Map<string, WSet[]>();
    for (const e of w.exs) byEx.set(e.exId, [...(byEx.get(e.exId) ?? []), ...e.sets]);
    const hits: PRHit[] = [];
    for (const [exId, sets] of byEx) {
      const ex = map[exId]; if (!ex) continue;
      const prev = r.best[exId] ?? {}; const next: Best = { ...prev };
      for (const p of PRS[ex.type]) {
        const v = sessionMetric(p, sets, ex, warm, w.bw);
        if (v <= 0) continue;
        if (v > (prev[p] ?? 0) + 1e-6) {
          next[p] = v;
          if (prev[p]) {
            const h = { type: p, value: v, exId }; hits.push(h);
            if (!isSess(p)) { const s = sets.find(x => counted(x, warm) && setMetric(p, x, ex, w.bw) >= v - 1e-6); if (s) (r.bySet[s.id] ??= []).push(h); }
          }
        }
      }
      r.best[exId] = next;
    }
    if (hits.length) r.byWorkout[w.id] = hits;
  }
  return r;
}
/** Best weight for each rep count. */
export function setRecords(ws: Workout[], exId: string): { reps: number; kg: number; wId: string }[] {
  const m = new Map<number, { reps: number; kg: number; wId: string }>();
  for (const w of ws) for (const e of w.exs) if (e.exId === exId) for (const s of e.sets)
    if (s.done && s.reps && s.kg && s.kg > (m.get(s.reps)?.kg ?? 0)) m.set(s.reps, { reps: s.reps, kg: s.kg, wId: w.id });
  return [...m.values()].sort((a, b) => a.reps - b.reps);
}

/** Last logged sets of an exercise; with mode "routine" only sessions of the same routine count. */
export function lastSets(ws: Workout[], exId: string, mode: Settings['prev'], routineId?: string, before = Infinity): WSet[] {
  let best: Workout | undefined;
  for (const w of ws) if (w.start < before && (mode === 'any' || !routineId || w.routineId === routineId) && (!best || w.start > best.start) && w.exs.some(e => e.exId === exId && e.sets.some(s => s.done))) best = w;
  return best ? best.exs.filter(e => e.exId === exId).flatMap(e => e.sets).filter(s => s.done) : [];
}
/** Warm-ups line up with warm-ups, working sets with working sets. */
export function matchPrev(prev: WSet[], sets: WSet[], i: number): WSet | undefined {
  const warm = sets[i].type === 'warmup';
  const n = sets.slice(0, i).filter(s => (s.type === 'warmup') === warm).length;
  return prev.filter(s => (s.type === 'warmup') === warm)[n];
}

const DAY = 864e5;
export const dayKey = (t: number | Date) => { const d = new Date(t); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
export const fromKey = (k: string) => { const [y, m, d] = k.split('-').map(Number); return new Date(y, m - 1, d, 12); };
export function weekStart(t: number | Date, first: number): Date { const d = new Date(t); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - ((d.getDay() - first + 7) % 7)); return d; }
const addDays = (d: Date, n: number) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
/** Consecutive weeks with a workout. The current week does not break the streak until it ends. */
export function streakWeeks(ws: { start: number }[], first: number, now = Date.now()): number {
  const weeks = new Set(ws.filter(w => w.start <= now).map(w => dayKey(weekStart(w.start, first))));
  let c = weekStart(now, first), n = 0;
  if (!weeks.has(dayKey(c))) c = addDays(c, -7);
  while (weeks.has(dayKey(c))) { n++; c = addDays(c, -7); }
  return n;
}
export function restDays(ws: { start: number }[], now = Date.now()): number | null {
  const l = ws.reduce((a, w) => (w.start <= now ? Math.max(a, w.start) : a), 0); if (!l) return null;
  return Math.round((new Date(now).setHours(12, 0, 0, 0) - new Date(l).setHours(12, 0, 0, 0)) / DAY);
}

/** Primary muscle = 1 set, each secondary muscle = 0.5. */
export function muscleSets(ws: { exs: WEx[] }[], map: ExMap, warm = true): Record<string, number> {
  const o: Record<string, number> = {};
  for (const w of ws) for (const e of w.exs) {
    const ex = map[e.exId]; if (!ex) continue;
    const n = e.sets.filter(s => counted(s, warm)).length; if (!n) continue;
    o[ex.m] = (o[ex.m] ?? 0) + n; for (const m of ex.s) o[m] = (o[m] ?? 0) + n / 2;
  }
  return o;
}
export const GROUPS: Record<string, string[]> = {
  back: ['lats', 'upper_back', 'lower_back', 'traps'], chest: ['chest'], core: ['abdominals'], shoulders: ['shoulders', 'neck'], arms: ['biceps', 'triceps', 'forearms'], legs: ['quadriceps', 'hamstrings', 'glutes', 'calves', 'adductors', 'abductors'],
};
export const groupSets = (m: Record<string, number>) => Object.fromEntries(Object.entries(GROUPS).map(([g, ms]) => [g, ms.reduce((a, k) => a + (m[k] ?? 0), 0)]));

/** Closest loadable weight: every plate type is available in unlimited pairs. Values share one unit. */
export function plateLoad(target: number, bar: number, plates: number[]): { perSide: number[]; total: number } {
  const K = 1000, ps = [...new Set(plates)].filter(p => p > 0).sort((a, b) => b - a);
  const side = Math.max(0, (target - bar) / 2);
  if (!ps.length || side <= 0) return { perSide: [], total: bar };
  const g = (a: number, b: number): number => (b ? g(b, a % b) : a);
  const unit = ps.map(p => Math.round(p * K)).reduce(g);
  const max = Math.ceil((side * K + ps[0] * K) / unit);
  const cnt = new Array<number>(max + 1).fill(Infinity), from = new Array<number>(max + 1).fill(0); cnt[0] = 0;
  for (let i = 1; i <= max; i++) for (const p of ps) { const u = Math.round((p * K) / unit); if (u <= i && cnt[i - u] + 1 < cnt[i]) { cnt[i] = cnt[i - u] + 1; from[i] = p; } }
  let bi = 0; const want = (side * K) / unit;
  for (let i = 1; i <= max; i++) if (cnt[i] < Infinity && Math.abs(i - want) < Math.abs(bi - want) - 1e-9) bi = i;
  const perSide: number[] = []; let i = bi; while (i > 0) { perSide.push(from[i]); i -= Math.round((from[i] * K) / unit); }
  perSide.sort((a, b) => b - a);
  return { perSide, total: round(bar + 2 * perSide.reduce((a, b) => a + b, 0), 3) };
}
export const roundTo = (v: number, step: number) => (step > 0 ? round(Math.round(v / step) * step, 3) : v);
export const warmups = (target: number, method: { pct: number; reps: number }[], step: number, bar: number) => method.map(m => ({ w: Math.max(bar, roundTo((target * m.pct) / 100, step)), reps: m.reps }));

export const elapsed = (a: { start: number; pausedAt?: number; pausedMs: number }, now = Date.now()) => Math.max(0, Math.floor(((a.pausedAt ?? now) - a.start - a.pausedMs) / 1000));

/** After ticking a set: where a superset continues. Returns the index of the next exercise in the group. */
export function nextInSuperset(exs: WEx[], i: number): number | null {
  const ss = exs[i].ss; if (ss == null) return null;
  const idx = exs.map((e, k) => (e.ss === ss ? k : -1)).filter(k => k >= 0);
  const at = idx.indexOf(i);
  for (let n = 1; n <= idx.length; n++) { const k = idx[(at + n) % idx.length]; if (k !== i && exs[k].sets.some(s => !s.done)) return k; }
  return null;
}
/** Groups with one member are not supersets. */
export function cleanSupersets(exs: WEx[]): WEx[] {
  const c = new Map<number, number>(); exs.forEach(e => e.ss != null && c.set(e.ss, (c.get(e.ss) ?? 0) + 1));
  return exs.map(e => (e.ss != null && c.get(e.ss)! < 2 ? { ...e, ss: undefined } : e));
}
/** Rest starts after a set unless the next set is a drop set. */
export const shouldRest = (e: WEx, setIdx: number) => e.rest > 0 && e.sets[setIdx + 1]?.type !== 'dropset';
/** The "update routine?" question only appears for structural changes. */
export function structureChanged(r: WEx[], w: WEx[]): boolean {
  const sig = (x: WEx[]) => JSON.stringify(x.map(e => [e.exId, e.sets.map(s => s.type)]));
  return sig(r) !== sig(w);
}
export const isEmptySet = (s: WSet) => s.kg == null && s.reps == null && s.sec == null && s.m == null;
export function setValid(s: WSet, t: ExType): boolean {
  if (hasReps(t)) return !!s.reps && s.reps > 0;
  if (t === 'distance_duration') return !!s.m || !!s.sec;
  if (t === 'short_distance_weight') return !!s.m;
  return !!s.sec;
}
/** Progressive overload: when every working set reached the top of the range, add weight. */
export function overload(prev: WSet[], repsMax: number, ex: Exercise): { kg: number; up: boolean } | null {
  const work = prev.filter(s => s.type === 'normal' && s.kg && s.reps); if (!work.length) return null;
  const kg = Math.max(...work.map(s => s.kg!));
  const up = work.every(s => s.reps! >= repsMax && s.kg! >= kg);
  const lower = GROUPS.legs.includes(ex.m) || ex.m === 'lower_back';
  const step = ex.eq === 'dumbbell' ? 2 : lower ? 5 : 2.5;
  return { kg: up ? round(kg + step) : kg, up };
}
export const setLabel = (t: SetType, n: number) => (t === 'warmup' ? 'W' : t === 'dropset' ? 'D' : t === 'failure' ? 'F' : String(n));
export const workNumber = (sets: WSet[], i: number) => sets.slice(0, i + 1).filter(s => s.type === 'normal' || s.type === 'failure').length;
/** What gets stored: only ticked sets, and only exercises that still have some. Ids are kept. */
export const cloneExsSafe = (exs: WEx[]): WEx[] => exs.map(e => ({ ...e, sets: e.sets.filter(s => s.done).map(({ hint: _h, ...s }) => s) })).filter(e => e.sets.length);
export const toUnit = (kg: number, u: 'kg' | 'lb') => (u === 'kg' ? kg : kg / LB);
