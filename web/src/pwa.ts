import { create } from 'zustand'; import { allSheets } from './ui/figure'; import { t } from './lib/i18n'; import { ask, sheet, toast } from './ui/layers'; import { get } from './lib/store'; import { InstallHelp } from './app/Install';
/** Installing, updating, and keeping every movement on the device. */
type Prompt = Event & { prompt: () => Promise<void>; userChoice: Promise<{ outcome: string }> }; let ev: Prompt | null = null;
const alone = () => matchMedia('(display-mode: standalone)').matches || (navigator as { standalone?: boolean }).standalone === true;
export const usePwa = create<{ installed: boolean; have: number; all: number; on: boolean }>(() => ({ installed: alone(), have: 0, all: allSheets.length, on: false }));
export async function install() { if (!ev) { void sheet(t('ثبّته على جهازك', 'Install on your device'), () => InstallHelp()); return; } const e = ev; ev = null; await e.prompt(); if ((await e.userChoice).outcome === 'accepted') usePwa.setState({ installed: true }); }
let stop = false; export const stopFetch = () => { stop = true; usePwa.setState({ on: false }); try { localStorage.setItem('sheets', 'paused'); } catch { /* private window */ } };
/** The pictures of all exercises come with the app; their movements (SIZE MB) follow quietly, three at a time. */
export async function fetchAll(asked = false) {
  if (usePwa.getState().on || !('caches' in window)) return; const c = await caches.open('figures-2'), have = new Set((await c.keys()).map(r => new URL(r.url).pathname)), left = allSheets.filter(u => !have.has(u)); usePwa.setState({ have: allSheets.length - left.length }); if (!left.length) return;
  const con = (navigator as { connection?: { saveData?: boolean; type?: string } }).connection; if (!asked && (con?.saveData || con?.type === 'cellular' || localStorage.getItem('sheets') === 'paused')) return; if (asked) localStorage.removeItem('sheets');
  stop = false; usePwa.setState({ on: true }); let bad = 0;
  await Promise.all([1, 2, 3].map(async () => { for (let u; !stop && navigator.onLine && bad < 6 && (u = left.shift()); ) try { const r = await fetch(u); if (!r.ok) throw 0; await c.put(u, r); usePwa.setState(s => ({ have: s.have + 1 })); } catch { bad++; } }));
  usePwa.setState({ on: false }); if (asked && !stop) toast(left.length || bad ? t('توقف الحفظ. يكمل لما يتوفر إنترنت.', 'Saving stopped. It continues when there is internet.') : t('كل الحركات محفوظة على الجهاز', 'All movements are saved on this device'), left.length || bad ? 'bad' : undefined);
}
export function startPwa() {
  addEventListener('beforeinstallprompt', e => { e.preventDefault(); ev = e as Prompt; }); addEventListener('appinstalled', () => usePwa.setState({ installed: true })); if (import.meta.env.DEV || !('serviceWorker' in navigator)) return;
  let moved = false; const had = !!navigator.serviceWorker.controller; navigator.serviceWorker.addEventListener('controllerchange', () => { if (had && !moved) { moved = true; location.reload(); } });
  const offer = async (w: ServiceWorker) => { if (get().active) { const off = setInterval(() => { if (!get().active) { clearInterval(off); void offer(w); } }, 5000); return; } if (await ask(t('في تحديث جاهز', 'An update is ready'), t('يفتح التطبيق من جديد بثانية، وبياناتك تبقى.', 'The app reopens in a second. Your data stays.'), t('حدّث الآن', 'Update now'), false, t('بعدين', 'Later'))) w.postMessage('go'); };
  void navigator.serviceWorker.register('/sw.js', { updateViaCache: 'none' }).then(r => { const see = (w: ServiceWorker | null) => w?.addEventListener('statechange', () => { if (w.state === 'installed' && navigator.serviceWorker.controller) void offer(w); }); if (r.waiting && navigator.serviceWorker.controller) void offer(r.waiting); r.addEventListener('updatefound', () => see(r.installing)); document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') r.update().catch(() => {}); }); }).catch(() => {});
  void navigator.serviceWorker.ready.then(r => { const more = () => { r.active?.postMessage('stills'); setTimeout(() => void fetchAll(), 4000); }; more(); addEventListener('online', more); }); void navigator.storage?.persist?.().catch(() => {});
}
