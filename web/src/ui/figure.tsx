import { useEffect, useRef, useState, type CSSProperties } from 'react'; import idx from '../../../App/Resources/data/figures.json'; import type { Exercise } from '../lib/types'; import { muscle, sep } from '../lib/i18n'; import { useMedia } from '../lib/device';
const FIG = idx.index as Record<string, string>, LOOPS = new Set(idx.loops), COLS = idx.cols, N = idx.frames;
export const figOf = (id?: string): string | undefined => (id ? FIG[id] : undefined);
export const allSheets = [...new Set(Object.values(FIG))].map(f => `/figures/${f}.webp`);
const calm = matchMedia('(prefers-reduced-motion: reduce)');
const up = Array.from({ length: N }, (_, i) => i), PING = [0, 0, ...up, N - 1, N - 1, N - 1, ...up.slice(1, -1).reverse()];
const frames = (l: number[]): Keyframe[] => [...l, l[l.length - 1]].map((i, k) => ({ transform: `translate(${-(i % COLS) * (100 / COLS)}%,${-Math.floor(i / COLS) * (100 / COLS)}%)`, offset: k / l.length, easing: 'steps(1,end)' }));
const KF = { loop: frames(up), ping: frames(PING) };
/** The drawn person doing the exercise: the still at once, then the 16 moving frames, only while in view. */
export function Fig({ ex, playing = true, style }: { ex?: Exercise; playing?: boolean; style?: CSSProperties }) {
  const f = figOf(ex?.id), box = useRef<HTMLDivElement>(null), img = useRef<HTMLImageElement>(null), [ok, setOk] = useState(false), own = useMedia(!f ? ex?.image : undefined);
  useEffect(() => { setOk(false); }, [f]);
  useEffect(() => {
    const e = img.current, b = box.current; if (!e || !b || !f || !ok) return; const loop = LOOPS.has(f), k = loop ? KF.loop : KF.ping;
    const a = e.animate(k, { duration: (k.length - 1) * (loop ? 55 : 72), iterations: Infinity }); if (!playing || calm.matches) { a.pause(); return () => a.cancel(); }
    const o = new IntersectionObserver(([x]) => (x.isIntersecting ? a.play() : a.pause())); o.observe(b); return () => { o.disconnect(); a.cancel(); };
  }, [f, ok, playing]);
  return <div className="fig" ref={box} style={style} aria-hidden>
    {f ? <>{!ok && <img src={`/figures/${f}s.webp`} alt="" />}<img key={f} ref={img} className="reel" src={`/figures/${f}.webp`} alt="" decoding="async" style={{ opacity: ok ? 1 : 0 }} onLoad={e => { const x = e.currentTarget; x.decode().catch(() => {}).then(() => setOk(true)); }} /></>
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
  return <div className="body" style={style} role="img" aria-label={Object.entries(v).filter(x => x[1] > 0).sort((a, b) => b[1] - a[1]).slice(0, 4).map(x => muscle(x[0])).join(sep())}><img src="/figures/body/base.webp" alt="" />{PARTS.filter(k => (v[k] ?? 0) > 0).map(k => <img key={k} src={`/figures/body/${k}.webp`} alt="" style={{ opacity: 0.25 + 0.75 * (v[k] / top) }} />)}</div>;
}
