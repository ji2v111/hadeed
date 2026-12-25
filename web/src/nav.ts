import { create } from 'zustand'; import { flushSync } from 'react-dom';
type How = 'push' | 'pop' | 'tab' | 'up' | 'down' | 'none';
export const useNav = create<{ path: string; n: number }>(() => ({ path: location.pathname, n: history.state?.n ?? 0 }));
const spots: Record<number, number> = {}, paths: Record<number, string> = {}, tabY: Record<string, number> = {}; let top = history.state?.n ?? 0, how: How | null = null; const calm = matchMedia('(prefers-reduced-motion: reduce)');
history.scrollRestoration = 'manual'; if (history.state?.n == null) history.replaceState({ n: 0 }, ''); paths[top] = location.pathname;
const TABS = ['/', '/workout', '/profile']; export const isTab = (p: string) => TABS.includes(p); export const isLive = (p: string) => p === '/live' || p === '/save' || p.startsWith('/done/');
function show(path: string, n: number, k: How, own = false) {
  const prev = useNav.getState(); spots[prev.n] = scrollY; paths[n] = path; if (isTab(prev.path)) tabY[prev.path] = scrollY; const y = isTab(path) ? tabY[path] ?? 0 : k === 'pop' || k === 'down' ? spots[n] ?? 0 : 0;
  const set = () => { document.documentElement.dataset.nav = k; flushSync(() => useNav.setState({ path, n })); scrollTo(0, y); };
  document.activeElement instanceof HTMLElement && document.activeElement.blur();
  if (own || k === 'none' || calm.matches || !document.startViewTransition || document.visibilityState !== 'visible') return set();
  const v = document.startViewTransition(set); v.finished.catch(() => {}); v.ready.catch(() => {}); v.updateCallbackDone.catch(() => {});
}
export function go(path: string, o: { replace?: boolean; how?: How } = {}) {
  const cur = useNav.getState(); if (path === cur.path && !o.replace) { scrollTo({ top: 0, behavior: 'smooth' }); return; } if (isTab(path) && isTab(cur.path)) o.replace = true; const n = o.replace ? cur.n : cur.n + 1, k: How = o.how ?? (isTab(path) && isTab(cur.path) ? 'tab' : path === '/live' ? 'up' : 'push');
  if (o.replace) history.replaceState({ n }, '', path); else { history.pushState({ n }, '', path); top = n; for (const i in spots) if (+i >= n) delete spots[i]; } show(path, n, k);
}
/** One page back; opened from outside there is nothing behind, so the first tab is shown. */
export function back(k?: How) { if (useNav.getState().n > 0) { how = k ?? null; history.back(); } else go('/', { replace: true, how: k ?? 'pop' }); }
/** Leaves everything that is open and lands on a tab. */
export function home(path = '/') { const { n } = useNav.getState(); if (n > 0) { const after = () => { removeEventListener('popstate', after); if (location.pathname !== path) { history.replaceState({ n: 0 }, '', path); show(path, 0, 'none'); } }; how = 'down'; addEventListener('popstate', after); history.go(-n); } else go(path, { replace: true, how: 'down' }); }
/** Minimises the workout: back to whatever was under it. */
export function closeLive() { let { n } = useNav.getState(), d = 0; while (n - d >= 0 && isLive(paths[n - d] ?? '')) d++; if (n - d >= 0) { how = 'down'; history.go(-d); } else go('/', { replace: true, how: 'down' }); }
addEventListener('popstate', e => { const n = (e.state?.n as number) ?? 0, cur = useNav.getState(), k: How = how ?? (n < cur.n ? (isLive(cur.path) && !isLive(location.pathname) ? 'down' : 'pop') : 'push'); how = null; show(location.pathname, n, isTab(cur.path) && isTab(location.pathname) && k === 'pop' ? 'tab' : k, (e as PopStateEvent & { hasUAVisualTransition?: boolean }).hasUAVisualTransition); });
