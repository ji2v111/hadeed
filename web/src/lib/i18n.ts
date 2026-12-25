import { useStore } from './store';
import type { Exercise, MeasureKey, PRType, SetType } from './types';
import { LB, round } from './calc';
/** Two-language text: t('عربي', 'English'). The tree remounts when the language changes. */
export const isAr = () => useStore.getState().settings.lang === 'ar';
export const t = (ar: string, en: string) => (isAr() ? ar : en);
const pair = (m: Record<string, [string, string]>) => (k: string) => (m[k] ? t(...m[k]) : k);
export const muscle = pair({ abdominals: ['البطن', 'Abdominals'], shoulders: ['الأكتاف', 'Shoulders'], biceps: ['البايسبس', 'Biceps'], triceps: ['الترايسبس', 'Triceps'], forearms: ['السواعد', 'Forearms'], quadriceps: ['الأفخاذ الأمامية', 'Quadriceps'], hamstrings: ['الأفخاذ الخلفية', 'Hamstrings'], calves: ['السمانة', 'Calves'], glutes: ['الأرداف', 'Glutes'], abductors: ['المبعدات', 'Abductors'], adductors: ['المقربات', 'Adductors'], lats: ['الظهر العريض', 'Lats'], upper_back: ['أعلى الظهر', 'Upper Back'], traps: ['الترابيس', 'Traps'], lower_back: ['أسفل الظهر', 'Lower Back'], chest: ['الصدر', 'Chest'], cardio: ['كارديو', 'Cardio'], neck: ['الرقبة', 'Neck'], full_body: ['الجسم كامل', 'Full Body'], other: ['أخرى', 'Other'] });
export const equip = pair({ none: ['بدون معدات', 'None'], barbell: ['بار', 'Barbell'], dumbbell: ['دمبل', 'Dumbbell'], kettlebell: ['كيتل بل', 'Kettlebell'], machine: ['جهاز', 'Machine'], cable: ['كيبل', 'Cable'], plate: ['صفيحة', 'Plate'], resistance_band: ['حبل مقاومة', 'Resistance Band'], suspension: ['أحزمة تعليق', 'Suspension Band'], other: ['أخرى', 'Other'] });
export const exType = pair({ weight_reps: ['وزن وتكرارات', 'Weight & Reps'], reps_only: ['تكرارات وزن الجسم', 'Bodyweight Reps'], weighted_bodyweight: ['وزن الجسم + وزن', 'Weighted Bodyweight'], assisted_bodyweight: ['وزن الجسم بمساعدة', 'Assisted Bodyweight'], duration: ['وقت', 'Duration'], weight_duration: ['وقت ووزن', 'Duration & Weight'], distance_duration: ['مسافة ووقت', 'Distance & Duration'], short_distance_weight: ['وزن ومسافة', 'Weight & Distance'] });
export const group = pair({ back: ['الظهر', 'Back'], chest: ['الصدر', 'Chest'], core: ['البطن', 'Core'], shoulders: ['الأكتاف', 'Shoulders'], arms: ['الذراع', 'Arms'], legs: ['الأرجل', 'Legs'] });
export const setTypeName = (k: SetType) => pair({ normal: ['مجموعة عادية', 'Normal Set'], warmup: ['إحماء', 'Warm Up Set'], failure: ['حتى الفشل', 'Failure Set'], dropset: ['دروب سيت', 'Drop Set'] })(k);
export const prName = (k: PRType) => pair({ weight: ['أثقل وزن', 'Heaviest Weight'], '1rm': ['أفضل 1RM', 'Best 1RM'], setvol: ['أفضل حجم مجموعة', 'Best Set Volume'], sessvol: ['أفضل حجم جلسة', 'Best Session Volume'], reps: ['أكثر تكرارات (مجموعة)', 'Most Reps (Set)'], sessreps: ['أكثر تكرارات (جلسة)', 'Most Session Reps'], time: ['أطول وقت', 'Longest Time'], dist: ['أطول مسافة', 'Longest Distance'] })(k);
export const measureName = (k: MeasureKey) => pair({ weight: ['وزن الجسم', 'Body Weight'], fat: ['نسبة الدهون', 'Body Fat'], lean: ['الكتلة الصافية', 'Lean Mass'], waist: ['الخصر', 'Waist'], neck: ['الرقبة', 'Neck'], shoulders: ['الأكتاف', 'Shoulders'], chest: ['الصدر', 'Chest'], bicepL: ['باي يسار', 'Left Bicep'], bicepR: ['باي يمين', 'Right Bicep'], forearmL: ['ساعد يسار', 'Left Forearm'], forearmR: ['ساعد يمين', 'Right Forearm'], abdomen: ['البطن', 'Abdomen'], hips: ['الورك', 'Hips'], thighL: ['فخذ يسار', 'Left Thigh'], thighR: ['فخذ يمين', 'Right Thigh'], calfL: ['سمانة يسار', 'Left Calf'], calfR: ['سمانة يمين', 'Right Calf'] })(k);
export const exName = (e?: Exercise) => (!e ? t('تمرين محذوف', 'Deleted exercise') : isAr() && e.ar ? e.ar : e.name);
export const exSub = (e: Exercise) => (isAr() && e.ar ? e.name : muscle(e.m));

const st = () => useStore.getState().settings;
export const unitOf = (exId?: string) => (exId && st().unitFor[exId]) || st().weightUnit;
export const uLabel = (u: 'kg' | 'lb') => (u === 'kg' ? t('كغ', 'kg') : t('رطل', 'lbs'));
export const toU = (kg: number, u: 'kg' | 'lb') => round(u === 'kg' ? kg : kg / LB, 2);
export const fromU = (v: number, u: 'kg' | 'lb') => (u === 'kg' ? v : v * LB);
export const nf = (n: number) => { const [a, b] = String(n).split('.'); return a.replace(/\B(?=(\d{3})+(?!\d))/g, ',') + (b ? '.' + b : ''); };
export const wt = (kg: number, exId?: string) => { const u = unitOf(exId); return `${nf(toU(kg, u))} ${uLabel(u)}`; };
export const vol = (kg: number) => { const u = st().weightUnit; return `${nf(Math.round(toU(kg, u)))} ${uLabel(u)}`; };
export const M_MI = 1609.344;
export const toD = (m: number) => round(st().distUnit === 'km' ? m / 1000 : m / M_MI, 2);
export const fromD = (v: number) => v * (st().distUnit === 'km' ? 1000 : M_MI);
export const dLabel = () => (st().distUnit === 'km' ? t('كم', 'km') : t('ميل', 'mi'));
export const mUnit = (k: MeasureKey) => (k === 'weight' || k === 'lean' ? uLabel(st().weightUnit) : k === 'fat' ? '%' : st().bodyUnit === 'cm' ? t('سم', 'cm') : t('إنش', 'in'));
export const toM = (k: MeasureKey, v: number) => (k === 'weight' || k === 'lean' ? toU(v, st().weightUnit) : k === 'fat' || st().bodyUnit === 'cm' ? round(v, 1) : round(v / 2.54, 1));
export const fromM = (k: MeasureKey, v: number) => (k === 'weight' || k === 'lean' ? fromU(v, st().weightUnit) : k === 'fat' || st().bodyUnit === 'cm' ? v : v * 2.54);

export const clock = (s: number) => { const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), x = Math.floor(s % 60); return (h ? `${h}:${String(m).padStart(2, '0')}` : `${m}`) + `:${String(x).padStart(2, '0')}`; };
export const human = (s: number) => { const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60); return h && !m ? `${h}${t('س', 'h')}` : h ? `${h}${t('س', 'h')} ${m}${t('د', 'min')}` : m ? `${m}${t('د', 'min')}`  : s >= 1 ? `${Math.floor(s)}${t('ث', 's')}` : `0${t('د', 'min')}`; };
export const restText = (s: number) => (!s ? t('مطفأ', 'Off') : clock(s));
const MA = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'], ME = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const DA = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'], DE = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
export const monthName = (m: number) => t(MA[m], ME[m]); export const dayName = (d: number) => t(DA[d], DE[d]);
export const dayShort = (d: number) => t(['أحد', 'اثن', 'ثلا', 'أرب', 'خمي', 'جمع', 'سبت'][d], DE[d].slice(0, 3));
export const date = (x: number | Date) => { const d = new Date(x); return `${d.getDate()} ${t(MA[d.getMonth()], ME[d.getMonth()].slice(0, 3))} ${d.getFullYear()}`; };
export const time = (x: number) => { const d = new Date(x); return `${d.getHours()}:${String(d.getMinutes()).padStart(2, '0')}`; };
/** Counted nouns with Arabic number agreement: 1, 2, 3-10, 11+. */
const NOUN = { workout: ['تمرين', 'تمرينين', 'تمارين', 'workout', 'workouts'], ex: ['تمرين', 'تمرينين', 'تمارين', 'exercise', 'exercises'], set: ['مجموعة', 'مجموعتين', 'مجموعات', 'set', 'sets'], rep: ['تكرار', 'تكرارين', 'تكرارات', 'rep', 'reps'], rec: ['رقم قياسي', 'رقمين قياسيين', 'أرقام قياسية', 'record', 'records'], time: ['مرة', 'مرتين', 'مرات', 'time', 'times'], day: ['يوم', 'يومين', 'أيام', 'day', 'days'], min: ['دقيقة', 'دقيقتين', 'دقايق', 'minute', 'minutes'], hour: ['ساعة', 'ساعتين', 'ساعات', 'hour', 'hours'], routine: ['روتين', 'روتينين', 'روتينات', 'routine', 'routines'], update: ['تحديث', 'تحديثين', 'تحديثات', 'update', 'updates'], week: ['أسبوع', 'أسبوعين', 'أسابيع', 'week', 'weeks'], change: ['تعديل', 'تعديلين', 'تعديلات', 'change', 'changes'] } as const;
export const cnt = (n: number, k: keyof typeof NOUN) => { const w = NOUN[k]; return isAr() ? (n === 1 ? w[0] : n === 2 ? w[1] : `${nf(n)} ${n % 100 >= 3 && n % 100 <= 10 ? w[2] : w[0]}`) : `${nf(n)} ${n === 1 ? w[3] : w[4]}`; };
export const streakWord = (n: number) => (n === 1 ? t('أسبوع متواصل', 'week streak') : n === 2 ? t('أسبوعين متتاليين', 'week streak') : n >= 3 && n <= 10 ? t('أسابيع متتالية', 'week streak') : t('أسبوع متتالي', 'week streak'));
export const ago = (x: number) => { const m = Math.floor((Date.now() - x) / 6e4); return m < 1 ? t('الآن', 'just now') : m < 60 ? t(`قبل ${cnt(m, 'min')}`, `${m} min ago`) : m < 1440 ? t(`قبل ${cnt(Math.floor(m / 60), 'hour')}`, `${Math.floor(m / 60)} h ago`) : m < 10080 ? t(`قبل ${cnt(Math.floor(m / 1440), 'day')}`, `${Math.floor(m / 1440)} d ago`) : date(x); };
export const setText = (s: { kg?: number; reps?: number; sec?: number; m?: number; repsMax?: number }, ex: Exercise) => {
  const w = s.kg != null && s.kg !== 0 ? (ex.type === 'weighted_bodyweight' ? '\u200e+' : ex.type === 'assisted_bodyweight' ? '\u200e-' : '') + wt(s.kg, ex.id) : '';
  const r = s.reps != null ? (s.repsMax && s.repsMax !== s.reps ? `${s.reps}-${s.repsMax}` : `${s.reps}`) : '';
  const p: string[] = []; if (w && r) p.push(`${w} × ${r}`); else if (w) p.push(w); else if (r) p.push(`${r} ${t('تكرار', 'reps')}`);
  if (s.m) p.push(ex.type === 'short_distance_weight' ? `${s.m} ${t('م', 'm')}` : `${toD(s.m)} ${dLabel()}`); if (s.sec) p.push(clock(s.sec));
  return p.join(' · ') || '-';
};

export const levelName = pair({ beginner: ['مبتدئ', 'Beginner'], intermediate: ['متوسط', 'Intermediate'], advanced: ['متقدم', 'Advanced'] });
export const goalName = pair({ muscle: ['بناء عضل', 'Build muscle'], strength: ['قوة', 'Strength'], fitness: ['لياقة', 'Fitness'] });
export const gearName = pair({ gym: ['نادي كامل', 'Full gym'], dumbbell: ['دمبل', 'Dumbbells'], none: ['بدون معدات', 'No equipment'] });
export const focusName = (k: string) => (k === 'balanced' ? t('متوازن', 'Balanced') : k === 'glutes' ? muscle(k) : group(k));
export const volNum = (kg: number) => nf(Math.round(toU(kg, st().weightUnit))); export const sep = () => (isAr() ? '، ' : ', ');
export const prValue = (p: PRType, v: number, exId: string) => (p === 'time' ? clock(v) : p === 'dist' ? `${toD(v)} ${dLabel()}` : p === 'reps' || p === 'sessreps' ? cnt(v, 'rep') : p === 'setvol' || p === 'sessvol' ? vol(v) : wt(round(v, 1), exId));
export const signed = (n: number) => `\u200e${n > 0 ? '+' : ''}${n}`;
export const latin = (s: string) => s.replace(/[٠-٩]/g, d => String(d.charCodeAt(0) - 0x660)).replace(/[۰-۹]/g, d => String(d.charCodeAt(0) - 0x6f0)).replace(/[٫,،]/g, '.');
export const num = (s?: string | null) => { const x = latin(s ?? '').trim(); if (!x) return null; const n = Number(x); return Number.isFinite(n) ? n : null; };
export const parseClock = (s: string) => { const p = latin(s).trim().split(/[:.]/).map(Number); return p.some(n => !Number.isFinite(n) || n < 0) || !p.length ? null : p.reduce((a, b) => a * 60 + b, 0) * (p.length === 1 ? 1 : 1); };
