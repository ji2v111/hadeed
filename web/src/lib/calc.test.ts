import test from 'node:test'; import assert from 'node:assert/strict'; import fs from 'node:fs';
import { oneRM, setVolume, computeRecords, streakWeeks, plateLoad, warmups, lastSets, matchPrev, nextInSuperset, shouldRest, structureChanged, muscleSets, cleanSupersets, overload, restDays, setRecords } from './calc';
import { exportWorkouts, importCSV, parseCSV } from './csv'; import { generate } from './trainer'; import PROGRAMS from '../../../App/Resources/data/programs.json' with { type: 'json' };
import type { Exercise, Workout, WSet } from './types';
const all: Exercise[] = JSON.parse(fs.readFileSync(new URL('../../../App/Resources/data/exercises.json', import.meta.url), 'utf8'));
const map = Object.fromEntries(all.map(e => [e.id, e])); const by = (n: string) => all.find(e => e.name === n)!;
const bench = by('Bench Press (Barbell)'); let n = 0;
const S = (kg?: number, reps?: number, x: Partial<WSet> = {}): WSet => ({ id: 's' + n++, type: 'normal', kg, reps, done: true, ...x });
const W = (start: number, sets: WSet[], x: Partial<Workout> = {}, ex = bench.id): Workout => ({ id: 'w' + n++, title: 'A', start, dur: 3600, exs: [{ id: 'e' + n++, exId: ex, rest: 90, sets }], ...x });
const T = (y: number, m: number, d: number) => new Date(y, m - 1, d, 18).getTime();
test('1RM follows the published table', () => { assert.equal(oneRM(75, 10), 100); assert.equal(oneRM(20, 30), 40); assert.equal(oneRM(20, 35), 40); assert.equal(oneRM(100, 1), 100); assert.equal(oneRM(100, 0), 0); });
test('volume by exercise type', () => {
  assert.equal(setVolume(S(80, 5), bench), 400);
  assert.equal(setVolume(S(20, 5), by('Pull Up (Weighted)'), 80), 500);
  assert.equal(setVolume(S(30, 10), by('Pull Up (Assisted)'), 80), 500);
  assert.equal(setVolume(S(30, 10), by('Pull Up (Assisted)')), 0);
  assert.equal(setVolume(S(undefined, 10), by('Push Up'), 80), 0);
});
test('records: baseline earns nothing, later bests do, unticked sets never count', () => {
  const a = W(T(2026, 1, 1), [S(80, 5)]), b = W(T(2026, 1, 8), [S(85, 5), S(200, 5, { done: false })]), c = W(T(2026, 1, 9), [S(60, 5, { type: 'warmup' }), S(60, 5)]);
  const r = computeRecords([c, b, a], map, true);
  assert.equal(r.byWorkout[a.id], undefined); assert.deepEqual(r.byWorkout[b.id].map(h => h.type), ['weight', '1rm', 'setvol', 'sessvol']);
  assert.deepEqual(r.byWorkout[c.id].map(h => h.type), ['sessvol']); assert.equal(r.best[bench.id].weight, 85); assert.equal(r.bySet[b.exs[0].sets[0].id].length, 3);
  assert.equal(computeRecords([c, b, a], map, false).byWorkout[c.id], undefined);
  assert.deepEqual(setRecords([a, b, c], bench.id).map(x => [x.reps, x.kg]), [[5, 85]]);
});
test('streak survives an unfinished week and breaks on a gap', () => {
  const now = T(2026, 3, 18); // Wednesday
  const ws = [T(2026, 3, 10), T(2026, 3, 3), T(2026, 2, 24), T(2026, 2, 10)].map(start => ({ start }));
  assert.equal(streakWeeks(ws, 0, now), 3); assert.equal(streakWeeks([...ws, { start: now }], 0, now), 4); assert.equal(streakWeeks([], 0, now), 0); assert.equal(restDays(ws, now), 8);
});
test('plates: exact, minimal, and closest when impossible', () => {
  assert.deepEqual(plateLoad(100, 20, [25, 20, 15, 10, 5, 2.5, 1.25]), { perSide: [25, 15], total: 100 });
  assert.deepEqual(plateLoad(100, 20, [20]).perSide, [20, 20]); assert.equal(plateLoad(101, 20, [25, 20, 15, 10, 5, 2.5, 1.25]).total, 100);
  assert.deepEqual(plateLoad(10, 20, [5]), { perSide: [], total: 20 }); assert.equal(plateLoad(70, 20, [20, 15]).total, 60);
});
test('warm-ups round and never go under the bar', () => assert.deepEqual(warmups(100, [{ pct: 10, reps: 10 }, { pct: 52, reps: 5 }], 2.5, 20), [{ w: 20, reps: 10 }, { w: 52.5, reps: 5 }]));
test('previous values: any vs same routine, warm-ups matched apart', () => {
  const a = W(1, [S(50, 5, { type: 'warmup' }), S(80, 5)], { routineId: 'r1' }), b = W(2, [S(90, 5)], { routineId: 'r2' });
  assert.equal(lastSets([a, b], bench.id, 'any', 'r1')[0].kg, 90); const p = lastSets([a, b], bench.id, 'routine', 'r1'); assert.equal(p.length, 2);
  const cur = [S(), S(), S()]; assert.equal(matchPrev(p, cur, 0)!.kg, 80); assert.equal(matchPrev(p, cur, 1), undefined);
});
test('supersets loop to the next unfinished exercise, including id 0', () => {
  const e = (ss: number | undefined, done: boolean) => ({ id: 'x' + n++, exId: 'q', rest: 60, ss, sets: [S(1, 1, { done })] });
  const x = [e(0, true), e(undefined, false), e(0, false), e(0, true)];
  assert.equal(nextInSuperset(x, 0), 2); assert.equal(nextInSuperset(x, 2), null); assert.equal(nextInSuperset(x, 1), null);
  assert.equal(cleanSupersets([e(1, true), e(undefined, true)])[0].ss, undefined); assert.equal(cleanSupersets(x)[0].ss, 0);
});
test('no rest before a drop set; only structure triggers the routine question', () => {
  const ex = { id: 'x', exId: 'q', rest: 60, sets: [S(1, 1), S(1, 1, { type: 'dropset' }), S(1, 1)] };
  assert.equal(shouldRest(ex, 0), false); assert.equal(shouldRest(ex, 1), true); assert.equal(shouldRest({ ...ex, rest: 0 }, 1), false);
  assert.equal(structureChanged([ex], [{ ...ex, sets: ex.sets.map(s => ({ ...s, kg: 99 })) }]), false); assert.equal(structureChanged([ex], [{ ...ex, sets: ex.sets.slice(1) }]), true);
});
test('muscle sets: 1 primary, 0.5 secondary', () => { const m = muscleSets([W(1, [S(1, 1), S(1, 1), S(1, 1), S(1, 1)])], map); assert.equal(m.chest, 4); assert.equal(m.triceps, 2); });
test('overload raises only when every set hits the top', () => { assert.deepEqual(overload([S(80, 10), S(80, 10)], 10, bench), { kg: 82.5, up: true }); assert.deepEqual(overload([S(80, 10), S(80, 9)], 10, bench), { kg: 80, up: false }); });
test('CSV round trip keeps everything', () => {
  const w = W(T(2026, 5, 5), [S(80, 5, { rpe: 8.5 }), S(70, 8, { type: 'dropset' })], { title: 'Push, "A"', desc: 'line1\nline2' }); w.exs[0].ss = 0;
  const r = importCSV(exportWorkouts([w], id => map[id]!.name), all); assert.equal(r.workouts.length, 1); const x = r.workouts[0];
  assert.deepEqual([x.title, x.desc, x.start, x.dur, x.exs[0].ss, x.exs[0].exId], [w.title, w.desc, w.start, 3600, 0, bench.id]);
  assert.deepEqual(x.exs[0].sets.map(s => [s.type, s.kg, s.reps, s.rpe]), [['normal', 80, 5, 8.5], ['dropset', 70, 8, undefined]]); assert.equal(r.created.length, 0);
});
test('Strong import: semicolons, units, unknown exercises, rest rows', () => {
  const t = 'Date;Workout Name;Duration;Exercise Name;Set Order;Weight;Reps;Distance;Seconds;Notes\n2024-01-05 18:30:00;Leg Day;1h 5m;Bench Press (Barbell);1;225;5;0;0;\n2024-01-05 18:30:00;Leg Day;1h 5m;Zorp Curl (Cable);W;50;12;0;0;\n2024-01-05 18:30:00;Leg Day;1h 5m;Zorp Curl (Cable);Rest Timer;0;0;0;90;';
  const r = importCSV(t, all, 'lb'); assert.equal(r.source, 'strong'); assert.equal(r.skipped, 1); const w = r.workouts[0]; assert.equal(w.dur, 3900); assert.equal(w.exs[0].sets[0].kg, 102.058); assert.equal(r.created[0].eq, 'cable'); assert.equal(w.exs[1].sets[0].type, 'warmup');
  assert.throws(() => importCSV('a,b\n1,2', all)); assert.deepEqual(parseCSV('a,"b ""x"""\r\n1,2'), [['a', 'b "x"'], ['1', '2']]);
});
test('trainer: valid for every combination', () => {
  for (const goal of ['muscle', 'strength', 'fitness'] as const) for (const level of ['beginner', 'intermediate', 'advanced'] as const) for (const gear of ['gym', 'dumbbell', 'none'] as const) for (let days = 1; days <= 6; days++) for (const mins of [30, 60, 90]) for (const focus of ['balanced', 'arms', 'glutes']) {
    const r = generate({ goal, level, gear, days, mins, focus, cardio: days % 2 === 0 }, all, false); assert.equal(r.length, days);
    for (const x of r) { assert.ok(x.exs.length >= 3, `${gear} ${days} ${x.title}`); assert.equal(new Set(x.exs.map(e => e.exId)).size, x.exs.length); if (gear === 'none') for (const e of x.exs) assert.ok(['reps_only', 'duration', 'distance_duration'].includes(map[e.exId]!.type), map[e.exId]!.name); }
  }
});
test('every library program points at real exercises', () => { for (const p of PROGRAMS) for (const r of p.routines) for (const [name] of r.x) assert.ok(by(String(name)), String(name)); });
