import type { Exercise, Routine, WEx } from './types';
import { uid } from './calc';
export interface TrainerInput { goal: 'muscle' | 'strength' | 'fitness'; level: 'beginner' | 'intermediate' | 'advanced'; gear: 'gym' | 'dumbbell' | 'none'; days: number; mins: number; focus: string; cardio: boolean }
type Slot = 'squat' | 'hinge' | 'press' | 'incline' | 'fly' | 'row' | 'pull' | 'ohp' | 'lateral' | 'rear' | 'curl' | 'tri' | 'quad' | 'ham' | 'glute' | 'calf' | 'core';
/** Options per slot in order of preference: gym, dumbbell, bodyweight. */
const POOL: Record<Slot, Record<TrainerInput['gear'], string[]>> = {
  squat: { gym: ['Squat (Barbell)', 'Leg Press (Machine)', 'Hack Squat (Machine)'], dumbbell: ['Goblet Squat (Dumbbell)', 'Bulgarian Split Squat (Dumbbell)'], none: ['Squat (Bodyweight)', 'Walking Lunge (Bodyweight)'] },
  hinge: { gym: ['Romanian Deadlift (Barbell)', 'Deadlift (Barbell)'], dumbbell: ['Romanian Deadlift (Dumbbell)', 'Hip Thrust (Dumbbell)'], none: ['Glute Bridge', 'Single Leg Glute Bridge'] },
  press: { gym: ['Bench Press (Barbell)', 'Chest Press (Machine)', 'Bench Press (Dumbbell)'], dumbbell: ['Bench Press (Dumbbell)', 'Push Up'], none: ['Push Up', 'Decline Push-Up'] },
  incline: { gym: ['Incline Bench Press (Dumbbell)', 'Incline Bench Press (Barbell)'], dumbbell: ['Incline Bench Press (Dumbbell)'], none: ['Decline Push-Up', 'Push-Up Wide'] },
  fly: { gym: ['Chest Fly (Machine)', 'Cable Crossover'], dumbbell: ['Chest Fly (Dumbbell)'], none: ['Push-Up Wide'] },
  row: { gym: ['Seated Row (Cable)', 'Bent Over Row (Barbell)', 'T-Bar Row (Machine)'], dumbbell: ['Single Arm Row (Dumbbell)', 'Chest Supported Row (Dumbbell)'], none: ['Inverted Row'] },
  pull: { gym: ['Lat Pulldown (Cable)', 'Pull Up', 'Close Grip Lat Pulldown (Cable)'], dumbbell: ['Bent Over Row (Dumbbell)'], none: ['Pull Up', 'Chin Up'] },
  ohp: { gym: ['Shoulder Press (Dumbbell)', 'Overhead Press (Barbell)', 'Shoulder Press (Machine)'], dumbbell: ['Shoulder Press (Dumbbell)', 'Arnold Press (Dumbbell)'], none: ['Handstand Push-Ups', 'Decline Push-Up'] },
  lateral: { gym: ['Lateral Raise (Dumbbell)', 'Lateral Raise (Cable)'], dumbbell: ['Lateral Raise (Dumbbell)'], none: [] },
  rear: { gym: ['Face Pull (Cable)', 'Rear Delt Fly (Machine)'], dumbbell: ['Rear Delt Fly (Dumbbell)'], none: [] },
  curl: { gym: ['Bicep Curl (Dumbbell)', 'Bicep Curl (Cable)', 'Hammer Curl (Dumbbell)'], dumbbell: ['Bicep Curl (Dumbbell)', 'Hammer Curl (Dumbbell)'], none: ['Chin Up'] },
  tri: { gym: ['Triceps Rope Pushdown (Cable)', 'Overhead Triceps Extension (Cable)'], dumbbell: ['Overhead Triceps Extension (Dumbbell)', 'Triceps Kickback (Dumbbell)'], none: ['Bench Dip'] },
  quad: { gym: ['Leg Extension (Machine)', 'Leg Press (Machine)'], dumbbell: ['Lunge (Dumbbell)', 'Step Up (Dumbbell)'], none: ['Walking Lunge (Bodyweight)'] },
  ham: { gym: ['Seated Leg Curl (Machine)', 'Lying Leg Curl (Machine)'], dumbbell: ['Romanian Deadlift (Dumbbell)'], none: ['Single Leg Glute Bridge'] },
  glute: { gym: ['Hip Thrust (Barbell)', 'Hip Abduction (Machine)'], dumbbell: ['Hip Thrust (Dumbbell)'], none: ['Glute Bridge'] },
  calf: { gym: ['Standing Calf Raise (Machine)', 'Seated Calf Raise (Machine)'], dumbbell: ['Standing Calf Raise (Dumbbell)'], none: [] },
  core: { gym: ['Cable Crunch', 'Hanging Leg Raise', 'Plank'], dumbbell: ['Plank', 'Crunch'], none: ['Plank', 'Crunch', 'Lying Leg Raise'] },
};
const FULL: Slot[][] = [['squat', 'press', 'row', 'ohp', 'ham', 'curl', 'core'], ['hinge', 'incline', 'pull', 'lateral', 'quad', 'tri', 'core'], ['squat', 'row', 'press', 'glute', 'rear', 'calf', 'core']];
const UP: Slot[][] = [['press', 'row', 'ohp', 'pull', 'lateral', 'curl', 'tri'], ['incline', 'pull', 'fly', 'row', 'rear', 'tri', 'curl']];
const LO: Slot[][] = [['squat', 'hinge', 'quad', 'ham', 'calf', 'core'], ['hinge', 'squat', 'glute', 'quad', 'calf', 'core']];
const PUSH: Slot[] = ['press', 'ohp', 'incline', 'lateral', 'fly', 'tri'], PULL: Slot[] = ['pull', 'row', 'rear', 'curl', 'core'], LEGS: Slot[] = ['squat', 'hinge', 'quad', 'ham', 'calf', 'core'];
export const FOCUS: Record<string, Slot | null> = { balanced: null, chest: 'fly', back: 'row', shoulders: 'lateral', arms: 'curl', legs: 'quad', glutes: 'glute', core: 'core' };
const COMPOUND: Slot[] = ['squat', 'hinge', 'press', 'incline', 'row', 'pull', 'ohp'];
export function plan(days: number): { ar: string; en: string; slots: Slot[] }[] {
  const F = (i: number) => ({ ar: `جسم كامل ${'أبج'[i % 3]}`, en: `Full Body ${'ABC'[i % 3]}`, slots: FULL[i % 3] });
  const U = (i: number) => ({ ar: `علوي ${i + 1}`, en: `Upper ${i + 1}`, slots: UP[i] }), L = (i: number) => ({ ar: `سفلي ${i + 1}`, en: `Lower ${i + 1}`, slots: LO[i] });
  const P = [{ ar: 'دفع', en: 'Push', slots: PUSH }, { ar: 'سحب', en: 'Pull', slots: PULL }, { ar: 'أرجل', en: 'Legs', slots: LEGS }];
  if (days <= 3) return Array.from({ length: Math.max(1, days) }, (_, i) => F(i));
  if (days === 4) return [U(0), L(0), U(1), L(1)];
  if (days === 5) return [...P, U(1), L(1)];
  return [...P, ...P.map(p => ({ ar: p.ar + ' 2', en: p.en + ' 2', slots: p.slots }))];
}
export function generate(inp: TrainerInput, all: Exercise[], ar: boolean): Omit<Routine, 'idx' | 'folderId'>[] {
  const by = new Map(all.map(e => [e.name, e]));
  const sets = inp.level === 'beginner' ? 3 : inp.level === 'intermediate' ? 3 : 4;
  const [cLo, cHi] = inp.goal === 'strength' ? [4, 6] : inp.goal === 'muscle' ? [6, 10] : [10, 15];
  const [iLo, iHi] = inp.goal === 'strength' ? [8, 12] : inp.goal === 'muscle' ? [10, 15] : [12, 20];
  const restC = inp.goal === 'strength' ? 180 : inp.goal === 'muscle' ? 120 : 60, restI = inp.goal === 'fitness' ? 45 : 75;
  const uses: Record<string, number> = {};
  return plan(inp.days).map(d => {
    const f = FOCUS[inp.focus]; const slots = [...d.slots];
    if (f && (inp.days <= 3 || slots.some(s => s === f) || (f === 'curl' && slots.includes('tri')))) slots.splice(Math.min(3, slots.length), 0, f);
    let left = inp.mins * 60 - 300 - (inp.cardio ? 600 : 0); const exs: WEx[] = [], used = new Set<string>();
    for (const s of slots) {
      const opts = POOL[s][inp.gear].map(n => by.get(n)).filter((e): e is Exercise => !!e && !used.has(e.id)); if (!opts.length) continue;
      const k = uses[s] ?? 0; uses[s] = k + 1; const ex = opts[k % opts.length]; const comp = COMPOUND.includes(s), rest = comp ? restC : restI;
      const cost = sets * (45 + rest); if (exs.length >= 3 && cost > left) continue; left -= cost; used.add(ex.id);
      exs.push({ id: uid(), exId: ex.id, rest, sets: Array.from({ length: sets }, () => ({ id: uid(), type: 'normal' as const, ...(ex.type === 'duration' ? { sec: 40 } : { reps: comp ? cLo : iLo, repsMax: comp ? cHi : iHi }) })) });
    }
    const c = by.get(inp.gear === 'gym' ? 'Treadmill' : 'Running'); if (inp.cardio && c) exs.push({ id: uid(), exId: c.id, rest: 0, sets: [{ id: uid(), type: 'normal', sec: 600 }] });
    return { id: uid(), title: ar ? d.ar : d.en, exs, trainer: true };
  });
}
