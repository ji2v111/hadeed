import { useEffect, useRef, useState, type CSSProperties } from 'react'; import idx from '../../../App/Resources/data/figures.json'; import type { Exercise } from '../lib/types'; import { muscle, sep } from '../lib/i18n'; import { useMedia } from '../lib/device';
const FIG = idx.index as Record<string, string>, LOOPS = idx.loops as Record<string, number[]>, SLOW = new Set<string>(idx.slow), COLS = idx.cols;
export const figOf = (id?: string): string | undefined => (id ? FIG[id] : undefined);
export const allSheets = [...new Set(Object.values(FIG))].map(f => `/figures/${f}.webp`);
const calm = matchMedia('(prefers-reduced-motion: reduce)');
type Step = [frame: number, ms: number];
/** Cycles run straight through; lifts go up with intent, hold, and come down under control. */
export function reel(f: string): { n: number; steps: Step[] } {
  const l = LOOPS[f]; if (l) return { n: l[1], steps: Array.from({ length: l[1] }, (_, i): Step => [i, l[0] * 1000 / l[1]]) };
  const k = SLOW.has(f) ? 1.7 : 1, up = Array.from({ length: 23 }, (_, i) => i);
  return { n: 24, steps: [...up.map((i): Step => [i, 42 * k]), [23, 260 * k], ...up.slice(1).reverse().map((i): Step => [i, 62 * k]), [0, 240]] };
}
const keys = ({ n, steps }: ReturnType<typeof reel>) => { const total = steps.reduce((s, x) => s + x[1], 0), rows = Math.ceil(n / COLS); let t = 0; return { total, frames: [...steps, steps[steps.length - 1]].map(([i, ms]): Keyframe => { const o = Math.min(1, t / total); t += ms; return { transform: `translate(${-(i % COLS) * (100 / COLS)}%,${-Math.floor(i / COLS) * (100 / rows)}%)`, offset: o, easing: 'steps(1,end)' }; }) }; };
/** The drawn person doing the exercise: the still at once, then the moving frames, only while in view. */
export function Fig({ ex, playing = true, style }: { ex?: Exercise; playing?: boolean; style?: CSSProperties }) {
  const f = figOf(ex?.id), box = useRef<HTMLDivElement>(null), img = useRef<HTMLImageElement>(null), [ok, setOk] = useState(false), own = useMedia(!f ? ex?.image : undefined);
  useEffect(() => { setOk(false); }, [f]);
  useEffect(() => {
    const e = img.current, b = box.current; if (!e || !b || !f || !ok) return; const k = keys(reel(f));
    const a = e.animate(k.frames, { duration: k.total, iterations: Infinity }); if (!playing || calm.matches) { a.pause(); return () => a.cancel(); }
    const o = new IntersectionObserver(([x]) => (x.isIntersecting ? a.play() : a.pause())); o.observe(b); return () => { o.disconnect(); a.cancel(); };
  }, [f, ok, playing]);
  return <div className="fig" ref={box} style={style} aria-hidden>
    {f ? <>{!ok && <img src={`/figures/${f}s.webp`} alt="" />}<img key={f} ref={img} className="reel" src={`/figures/${f}.webp`} alt="" decoding="async" style={{ opacity: ok ? 1 : 0, height: `${Math.ceil(reel(f).n / COLS) * 100}%` }} onLoad={e => { const x = e.currentTarget; x.decode().catch(() => {}).then(() => setOk(true)); }} /></>
      : own ? <img src={own} alt="" style={{ borderRadius: 24, objectFit: 'cover' }} /> : ex ? <div style={{ position: 'absolute', inset: 6, display: 'grid', placeItems: 'center' }}><BodyMap m={weights(ex)} /></div> : null}
  </div>;
}
export const weights = (e: Exercise) => ({ ...Object.fromEntries(e.s.map(k => [k, 0.45])), [e.m]: 1 });
/** The signature of the app: the person in front of a weight plate, lit from above. */
export const Stage = ({ ex, h = 300, playing = true }: { ex?: Exercise; h?: number; playing?: boolean }) => <div className="stage" style={{ height: h }}><div className="plate" /><Fig ex={ex} playing={playing} /></div>;
export function Thumb({ ex, size = 54 }: { ex?: Exercise; size?: number }) {
  const f = figOf(ex?.id), own = useMedia(!f ? ex?.image : undefined);
  return <span className="thumb" style={{ width: size, height: size }} aria-hidden>{f ? <img src={`/figures/${f}s.webp`} alt="" loading="lazy" decoding="async" /> : own ? <img className="own" src={own} alt="" /> : ex ? <span style={{ width: '84%' }}><BodyMap m={weights(ex)} /></span> : <span className="d">?</span>}</span>;
}
const PARTS = ['abdominals', 'shoulders', 'biceps', 'triceps', 'forearms', 'quadriceps', 'hamstrings', 'calves', 'glutes', 'adductors', 'abductors', 'lats', 'upper_back', 'traps', 'lower_back', 'chest', 'neck'];
/** Front and back of the same person; the stronger the colour, the more sets, relative to the most trained muscle. */
export function BodyMap({ m, style }: { m: Record<string, number>; style?: CSSProperties }) {
  const v = { ...m }, f = m.full_body ?? 0; if (f > 0) for (const k of ['chest', 'upper_back', 'quadriceps', 'hamstrings', 'shoulders', 'abdominals', 'glutes']) v[k] = Math.max(v[k] ?? 0, f);
  const top = Math.max(0.001, ...PARTS.map(k => v[k] ?? 0));
  return <div className="body" style={style} role="img" aria-label={Object.entries(v).filter(x => x[1] > 0).sort((a, b) => b[1] - a[1]).slice(0, 4).map(x => muscle(x[0])).join(sep())}><img src="/figures/map/base.webp" alt="" />{PARTS.filter(k => (v[k] ?? 0) > 0).map(k => <img key={k} src={`/figures/map/${k}.webp`} alt="" style={{ opacity: 0.25 + 0.75 * (v[k] / top) }} />)}</div>;
}
