export type ExType = 'weight_reps' | 'reps_only' | 'weighted_bodyweight' | 'assisted_bodyweight' | 'duration' | 'weight_duration' | 'distance_duration' | 'short_distance_weight';
export type SetType = 'normal' | 'warmup' | 'dropset' | 'failure';
export interface Exercise { id: string; name: string; ar?: string; eq: string; type: ExType; m: string; s: string[]; steps: string[]; pop?: number; bw?: number; custom?: boolean; image?: string }
/** Weights are always stored in kg, distances in meters, durations in seconds. */
export interface WSet { id: string; type: SetType; kg?: number; reps?: number; repsMax?: number; sec?: number; m?: number; rpe?: number; done?: boolean; hint?: string }
export interface WEx { id: string; exId: string; note?: string; rest: number; ss?: number; sets: WSet[] }
export interface Media { uri: string; type: 'image' | 'video' }
export interface Workout { id: string; title: string; desc?: string; start: number; dur: number; exs: WEx[]; private?: boolean; routineId?: string; media?: Media[]; bw?: number }
export interface Routine { id: string; title: string; notes?: string; folderId?: string; idx: number; exs: WEx[]; trainer?: boolean }
export interface Folder { id: string; title: string; idx: number; closed?: boolean }
export const MEASURES = ['weight', 'fat', 'lean', 'waist', 'neck', 'shoulders', 'chest', 'bicepL', 'bicepR', 'forearmL', 'forearmR', 'abdomen', 'hips', 'thighL', 'thighR', 'calfL', 'calfR'] as const;
export type MeasureKey = (typeof MEASURES)[number];
export interface Measure { id: string; date: string; v: Partial<Record<MeasureKey, number>>; photo?: string }
export interface Active { title: string; start: number; exs: WEx[]; routineId?: string; pausedAt?: number; pausedMs: number; forDate?: number; bw?: number }
export type Vol = 'off' | 'low' | 'normal' | 'high';
export interface Settings {
  chosen: boolean; lang: 'ar' | 'en'; theme: 'system' | 'dark' | 'light';
  name: string; username: string; bio: string; link: string; avatar?: string; sex: 'male' | 'female'; birth: string;
  weightUnit: 'kg' | 'lb'; distUnit: 'km' | 'mi'; bodyUnit: 'cm' | 'in'; firstDay: number;
  timerSound: 'bell' | 'beep' | 'chime' | 'gong' | 'whistle'; timerVol: Vol; checkVol: Vol; prVol: Vol;
  defaultRest: number; prev: 'any' | 'routine'; warmupCalc: boolean; warmupSets: { pct: number; reps: number }[]; plateRound: number; dbRound: number;
  countWarmups: boolean; keepAwake: boolean; plateCalc: boolean; rpe: boolean; smartSS: boolean; inlineTimer: boolean; livePR: boolean; notifyRest: boolean;
  publicDefault: boolean; plates: number[]; platesOn: number[]; bars: number[]; bar: number;
  unitFor: Record<string, 'kg' | 'lb'>; restFor: Record<string, number>; barFor: Record<string, number>; pinned: Record<string, string>;
}
export type PRType = 'weight' | '1rm' | 'setvol' | 'sessvol' | 'reps' | 'sessreps' | 'time' | 'dist';
