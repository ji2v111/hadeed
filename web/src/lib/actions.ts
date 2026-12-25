import { go, closeLive, useNav, isLive } from '../nav';
import type { Active, Routine, WEx, Workout, WSet } from './types';
import { cloneExs, exMap, get, latestBW, nextIdx, sorted, useStore } from './store';
import { lastSets, matchPrev, overload, uid, hasWeight, dayKey } from './calc'; import { buzz, play, scheduleRest } from './device'; import { t, exName, num, toU, fromU, uLabel } from './i18n';
import { ask, askText, toast } from '../ui/layers'; import { useEffect } from 'react';

const partOfDay = () => { const h = new Date().getHours(); return h < 5 ? t('تمرين الليل', 'Night Workout') : h < 12 ? t('تمرين الصباح', 'Morning Workout') : h < 17 ? t('تمرين الظهر', 'Afternoon Workout') : t('تمرين المساء', 'Evening Workout'); };
const begin = async (a: Partial<Active> & { exs: WEx[] }) => {
  const s = get();
  if (s.active && !(await ask(t('عندك تمرين شغّال', 'You have a workout in progress'), t('إذا بدأت جديد، ينحذف التمرين الحالي.', 'Starting a new one discards the current workout.'), t('ابدأ جديد', 'Start new'), true))) return;
  stopRest();
  s.set({ active: { title: partOfDay(), start: Date.now(), pausedMs: 0, bw: latestBW(), ...a } }); go('/live');
};
export const startEmpty = (forDate?: number) => begin({ exs: [], forDate });
/** Routine targets win when present; otherwise the last logged values are filled in. */
export function prefill(exs: WEx[], routineId?: string, trainer?: boolean): WEx[] {
  const s = get(), m = exMap(s.custom), ws = sorted(s.workouts);
  return cloneExs(exs).map(e => {
    const p = lastSets(ws, e.exId, s.settings.prev, routineId), ex = m[e.exId];
    const up = trainer && ex ? overload(p, Math.max(...e.sets.map(x => x.repsMax ?? x.reps ?? 0)), ex) : null;
    return { ...e, sets: e.sets.map((x, i) => { const q = matchPrev(p, e.sets, i); const range = !!x.repsMax && x.repsMax !== x.reps; return { ...x, kg: up && x.type === 'normal' ? up.kg : x.kg ?? (ex && hasWeight(ex.type) ? q?.kg : undefined), reps: range ? undefined : x.reps ?? q?.reps, sec: x.sec ?? q?.sec, m: x.m ?? q?.m, ...(range ? { hint: `${x.reps}-${x.repsMax}` } : {}) } as WSet; }) };
  });
}
export const startRoutine = (r: Routine) => begin({ title: r.title, exs: prefill(r.exs, r.id, r.trainer), routineId: r.id });
export const copyWorkout = (w: Workout) => begin({ title: w.title, exs: cloneExs(w.exs) });
export const newRoutine = (folderId?: string) => { get().set({ draft: { kind: 'routine', id: uid(), title: '', folderId, isNew: true, exs: [] } }); go('/editor'); };
export const editRoutine = (r: Routine) => { get().set({ draft: { kind: 'routine', id: r.id, title: r.title, notes: r.notes, folderId: r.folderId, isNew: false, exs: r.exs, trainer: r.trainer } }); go('/editor'); };
export const asRoutine = (w: Workout) => { get().set({ draft: { kind: 'routine', id: uid(), title: w.title, isNew: true, exs: cloneExs(w.exs).map(e => ({ ...e, note: undefined })) } }); go('/editor'); };
export const saveRoutine = (r: Omit<Routine, 'idx'> & { idx?: number }) => get().put('routines', { ...r, idx: r.idx ?? get().routines[r.id]?.idx ?? nextIdx() });
/** A fresh exercise block: same set count as last time, empty when never done. */
export function makeEx(exId: string, mode: 'live' | 'routine' | 'edit'): WEx {
  const s = get(), p = mode === 'edit' ? [] : lastSets(sorted(s.workouts), exId, 'any');
  const sets: WSet[] = p.length ? p.map(x => ({ ...x, id: uid(), done: undefined, rpe: undefined })) : [{ id: uid(), type: 'normal', done: mode === 'edit' || undefined }];
  return { id: uid(), exId, rest: s.settings.restFor[exId] ?? s.settings.defaultRest, sets };
}
export function startRest(sec: number, exId?: string) { const end = Date.now() + sec * 1000, s = get(); s.set({ rest: { end, total: sec, exId } }); notify(end, exId); }
export function addRest(d: number) { const r = get().rest; if (!r) return; const end = r.end + d * 1000; if (end <= Date.now()) return stopRest(); get().set({ rest: { ...r, end, total: Math.max(r.total + d, 1) } }); notify(end, r.exId); }
export function stopRest() { if (get().rest) get().set({ rest: null }); scheduleRest(null, ''); }
const notify = (end: number, exId?: string) => { const s = get(); if (s.settings.notifyRest) scheduleRest(end, exId ? t('المجموعة الجاية: ', 'Next set: ') + exName(exMap(s.custom)[exId]) : t('يلا المجموعة الجاية', 'Time for the next set')); };
export const discard = async () => { if (await ask(t('حذف التمرين؟', 'Discard workout?'), t('ما راح ينحفظ أي شي من هذا التمرين.', 'Nothing from this workout will be saved.'), t('حذف التمرين', 'Discard workout'), true)) { stopRest(); useStore.setState({ active: null }); return true; } return false; };
export const routineCode = (rs: Routine[], title?: string) => 'HADEED1:' + encodeURIComponent(JSON.stringify({ title, r: rs.map(r => ({ t: r.title, n: r.notes, x: r.exs.map(e => { const c = get().custom[e.exId]; return { i: e.exId, c: c ? { ...c, image: undefined } : undefined, r: e.rest, s: e.ss, n: e.note, q: e.sets.map(q => [q.type, q.repsMax ? q.reps : undefined, q.repsMax, q.sec]) }; }) })) }));
export function importCode(code: string): { title?: string; n: number } {
  const m = code.match(/HADEED1:([^\s]+)/); if (!m) throw new Error('format');
  const d = JSON.parse(decodeURIComponent(m[1])); if (!Array.isArray(d.r) || !d.r.length) throw new Error('format');
  let folderId: string | undefined; const s = get();
  const rs: Routine[] = d.r.map((r: any, k: number) => ({ id: uid(), title: String(r.t ?? ''), notes: r.n ? String(r.n) : undefined, idx: nextIdx() + k, exs: r.x.map((e: any) => { if (e.c && !exMap(s.custom)[e.i]) s.put('custom', { ...e.c, id: String(e.i), custom: true }); return { id: uid(), exId: String(e.i), rest: Number(e.r) || 0, ss: e.s ?? undefined, note: e.n ?? undefined, sets: e.q.map((q: any) => ({ id: uid(), type: ['warmup', 'dropset', 'failure'].includes(q[0]) ? q[0] : 'normal', reps: q[1] ?? undefined, repsMax: q[2] ?? undefined, sec: q[3] ?? undefined })) }; }) }));
  if (d.title) { folderId = uid(); s.put('folders', { id: folderId, title: String(d.title), idx: Object.keys(s.folders).length }); }
  s.putMany('routines', rs.map(r => ({ ...r, folderId }))); return { title: d.title, n: rs.length };
}
export async function bodyweight() { const u = get().settings.weightUnit, b = latestBW(), v = num(await askText(`${t('وزن الجسم', 'Body weight')} (${uLabel(u)})`, b ? String(toU(b, u)) : '', { num: true })); if (!v || v <= 0) return; const kg = fromU(v, u), d = dayKey(Date.now()), s = get(); s.put('measures', { ...(s.measures[d] ?? { id: d, date: d }), v: { ...s.measures[d]?.v, weight: kg } }); if (s.active) useStore.setState({ active: { ...get().active!, bw: kg } }); toast(t('تحدّث وزن الجسم', 'Body weight updated')); }
export const editWorkout = (w: Workout) => { get().set({ draft: { kind: 'workout', id: w.id, title: w.title, exs: w.exs } }); go('/editor'); };
/** Rings when the rest ends, whatever page is open. */
export function useRestAlarm() { const r = useStore(s => s.rest); useEffect(() => { if (!r) return; const i = setTimeout(() => { if (Date.now() - r.end < 4000) { const s = get().settings; if (document.visibilityState === 'visible') { void play(s.timerSound, s.timerVol); buzz('ok'); } } get().set({ rest: null }); }, Math.max(0, r.end - Date.now())); return () => clearTimeout(i); }, [r]); }
export const leaveLive = () => { if (isLive(useNav.getState().path)) closeLive(); };
