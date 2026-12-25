import type { Exercise, Measure, SetType, Workout, WEx } from './types';
import { MEASURES } from './types';
import { LB, round, uid, dayKey } from './calc';

export function parseCSV(t: string): string[][] {
  const first = t.replace(/^\uFEFF/, ''); const nl = first.indexOf('\n'); const head = nl < 0 ? first : first.slice(0, nl);
  const sep = (head.match(/;/g)?.length ?? 0) > (head.match(/,/g)?.length ?? 0) ? ';' : ',';
  const out: string[][] = []; let row: string[] = [], c = '', q = false;
  for (let i = 0; i < first.length; i++) {
    const ch = first[i];
    if (q) { if (ch === '"') { if (first[i + 1] === '"') { c += '"'; i++; } else q = false; } else c += ch; }
    else if (ch === '"') q = true;
    else if (ch === sep) { row.push(c); c = ''; }
    else if (ch === '\n' || ch === '\r') { if (ch === '\r' && first[i + 1] === '\n') i++; row.push(c); c = ''; if (row.some(x => x !== '')) out.push(row); row = []; }
    else c += ch;
  }
  row.push(c); if (row.some(x => x !== '')) out.push(row);
  return out;
}
const esc = (v: unknown) => { const s = v == null ? '' : String(v); return /[",\n\r;]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; };
const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const p2 = (n: number) => String(n).padStart(2, '0');
const stamp = (t: number) => { const d = new Date(t); return `${d.getDate()} ${MON[d.getMonth()]} ${d.getFullYear()}, ${p2(d.getHours())}:${p2(d.getMinutes())}`; };
export function parseDate(s: string): number {
  const a = s.trim().match(/^(\d{1,2}) ([A-Za-z]{3})[a-z]* (\d{4}),? (\d{1,2}):(\d{2})/);
  if (a) { const m = MON.findIndex(x => x.toLowerCase() === a[2].toLowerCase()); if (m >= 0) return new Date(+a[3], m, +a[1], +a[4], +a[5]).getTime(); }
  const b = s.trim().match(/^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}):(\d{2})(?::(\d{2}))?)?(Z)?/);
  if (b) return b[7] ? Date.parse(s.trim()) : new Date(+b[1], +b[2] - 1, +b[3], +(b[4] ?? 12), +(b[5] ?? 0), +(b[6] ?? 0)).getTime();
  return NaN;
}
const HEAD = ['title', 'start_time', 'end_time', 'description', 'exercise_title', 'superset_id', 'exercise_notes', 'set_index', 'set_type', 'weight_kg', 'reps', 'distance_km', 'duration_seconds', 'rpe'];
export function exportWorkouts(ws: Workout[], name: (id: string) => string): string {
  const rows = [HEAD.join(',')];
  for (const w of [...ws].sort((a, b) => b.start - a.start)) for (const e of w.exs) e.sets.forEach((s, i) => rows.push(
    [w.title, stamp(w.start), stamp(w.start + w.dur * 1000), w.desc, name(e.exId), e.ss, e.note, i, s.type, s.kg, s.reps, s.m == null ? undefined : round(s.m / 1000, 4), s.sec, s.rpe].map(esc).join(',')));
  return rows.join('\n');
}
export const exportMeasures = (ms: Measure[]) => [['date', ...MEASURES].join(','), ...[...ms].sort((a, b) => b.date.localeCompare(a.date)).map(m => [m.date, ...MEASURES.map(k => m.v[k])].map(esc).join(','))].join('\n');

const num = (s?: string) => { if (!s) return undefined; const n = parseFloat(s.replace(',', '.')); return Number.isFinite(n) ? n : undefined; };
const strongDur = (s: string) => { const h = s.match(/(\d+)\s*h/), m = s.match(/(\d+)\s*m/), x = s.match(/(\d+)\s*s/); return (h ? +h[1] * 3600 : 0) + (m ? +m[1] * 60 : 0) + (x ? +x[1] : 0); };
export interface ImportResult { workouts: Workout[]; created: Exercise[]; source: 'hevy' | 'strong'; skipped: number }
/** Reads a Strong export or a Hevy-format export (which is also the format this app writes). */
export function importCSV(text: string, all: Exercise[], strongUnit: 'kg' | 'lb' = 'kg'): ImportResult {
  const rows = parseCSV(text); if (rows.length < 2) throw new Error('empty');
  const h = rows[0].map(x => x.trim().toLowerCase()); const at = (r: string[], ...k: string[]) => { for (const x of k) { const i = h.indexOf(x); if (i >= 0) return r[i]?.trim() ?? ''; } return ''; };
  const source: ImportResult['source'] = h.includes('exercise_title') ? 'hevy' : h.includes('exercise name') ? 'strong' : (() => { throw new Error('format'); })();
  const norm = (s: string) => s.toLowerCase().replace(/[^a-z0-9\u0600-\u06ff]/g, '');
  const byName = new Map<string, Exercise>(); for (const e of all) { byName.set(norm(e.name), e); if (e.ar) byName.set(norm(e.ar), e); }
  const created: Exercise[] = [], ws = new Map<string, Workout>(); let skipped = 0;
  for (const r of rows.slice(1)) {
    const hv = source === 'hevy';
    const title = hv ? at(r, 'title') : at(r, 'workout name'), date = hv ? at(r, 'start_time') : at(r, 'date');
    const exName = hv ? at(r, 'exercise_title') : at(r, 'exercise name'); const start = parseDate(date);
    const order = hv ? '' : at(r, 'set order');
    if (!Number.isFinite(start) || !exName || /rest timer|note/i.test(order)) { skipped++; continue; }
    const key = start + title; let w = ws.get(key);
    if (!w) {
      const end = hv ? parseDate(at(r, 'end_time')) : NaN;
      const dur = hv ? (Number.isFinite(end) ? Math.max(0, (end - start) / 1000) : 0) : h.includes('duration (sec)') ? num(at(r, 'duration (sec)')) ?? 0 : strongDur(at(r, 'duration', 'workout duration'));
      ws.set(key, (w = { id: uid(), title: title || 'Workout', start, dur, exs: [], desc: (hv ? at(r, 'description') : at(r, 'workout notes')) || undefined }));
    }
    const kg0 = hv ? num(at(r, 'weight_kg')) ?? (num(at(r, 'weight_lbs')) != null ? num(at(r, 'weight_lbs'))! * LB : undefined)
      : h.includes('weight (kg)') ? num(at(r, 'weight (kg)')) : num(at(r, 'weight')) == null ? undefined : num(at(r, 'weight'))! * ((at(r, 'weight unit') || strongUnit).startsWith('lb') ? LB : 1);
    const reps = num(at(r, 'reps')), sec = hv ? num(at(r, 'duration_seconds')) : num(at(r, 'seconds'));
    const m = hv ? (num(at(r, 'distance_km')) != null ? num(at(r, 'distance_km'))! * 1000 : num(at(r, 'distance_miles')) != null ? num(at(r, 'distance_miles'))! * 1609.344 : undefined)
      : h.includes('distance (meters)') ? num(at(r, 'distance (meters)')) : num(at(r, 'distance')) == null ? undefined : num(at(r, 'distance'))! * (at(r, 'distance unit').startsWith('mi') ? 1609.344 : 1000);
    let ex = byName.get(norm(exName));
    if (!ex) {
      const type = m ? 'distance_duration' : reps ? (kg0 ? 'weight_reps' : 'reps_only') : sec ? (kg0 ? 'weight_duration' : 'duration') : 'weight_reps';
      const eq = (exName.match(/\((Barbell|Dumbbell|Machine|Cable|Kettlebell)\)/i)?.[1] ?? 'other').toLowerCase();
      ex = { id: 'c_' + uid(), name: exName, eq, type, m: 'other', s: [], steps: [], custom: true }; created.push(ex); byName.set(norm(exName), ex);
    } else if (ex.custom && ex.type === 'reps_only' && kg0 && created.includes(ex)) ex.type = 'weight_reps';
    const ssRaw = hv ? num(at(r, 'superset_id')) : undefined; const idx = hv ? num(at(r, 'set_index')) : undefined;
    let e: WEx | undefined = w.exs[w.exs.length - 1];
    if (!e || e.exId !== ex.id || (idx === 0 && e.sets.length > 0)) w.exs.push((e = { id: uid(), exId: ex.id, rest: 0, ss: ssRaw, note: (hv ? at(r, 'exercise_notes') : '') || undefined, sets: [] }));
    const raw = hv ? at(r, 'set_type') : ({ W: 'warmup', D: 'dropset', F: 'failure' } as Record<string, string>)[order] ?? 'normal';
    const type = (['normal', 'warmup', 'dropset', 'failure'].includes(raw) ? raw : 'normal') as SetType;
    const z = (n?: number) => (source === 'strong' && n === 0 ? undefined : n);
    e.sets.push({ id: uid(), type, kg: kg0 == null ? undefined : z(round(kg0, 3)), reps: z(reps), sec: z(sec), m: z(m == null ? undefined : round(m, 1)), rpe: num(at(r, 'rpe')), done: true });
  }
  return { workouts: [...ws.values()], created, source, skipped };
}
export const fileDate = () => dayKey(Date.now());
