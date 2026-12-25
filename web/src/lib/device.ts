import type { Media, Vol } from './types'; import { t } from './i18n'; import { uid } from './calc'; import * as db from './db'; import { useEffect, useState } from 'react';
const LV: Record<Vol, number> = { off: 0, low: 0.3, normal: 0.65, high: 1 }; let ac: AudioContext | null = null; const buf: Record<string, Promise<AudioBuffer>> = {};
/** iPhones only allow sound after a tap, so the first touch opens the audio engine. */
export const unlockSound = () => { const f = () => { ac ??= new AudioContext(); if (ac.state !== 'running') void ac.resume(); }; addEventListener('pointerup', f); addEventListener('keydown', f, { once: true }); };
export async function play(n: string, v: Vol) { if (v === 'off') return; try { ac ??= new AudioContext(); const c = ac; buf[n] ??= fetch(`/sounds/${n}.wav`).then(r => r.arrayBuffer()).then(b => c.decodeAudioData(b)); buf[n].catch(() => { delete buf[n]; }); const s = c.createBufferSource(), g = c.createGain(); s.buffer = await buf[n]; g.gain.value = LV[v]; s.connect(g).connect(c.destination); s.start(); } catch { /* sound is optional */ } }
export const buzz = (k: 'light' | 'ok' | 'bad' = 'light') => { try { navigator.vibrate?.(k === 'light' ? 8 : k === 'ok' ? [12, 60, 18] : [30, 50, 30]); } catch { /* not on this device */ } };
/** The browser runs page timers in the background only for a while, so this is a best effort on the web. */
let note = 0; export async function scheduleRest(end: number | null, body: string) {
  clearTimeout(note); if (!end || typeof Notification === 'undefined') return; if (Notification.permission === 'default') await Notification.requestPermission().catch(() => 'denied'); if (Notification.permission !== 'granted') return;
  note = window.setTimeout(async () => { if (document.visibilityState === 'visible') return; const r = await navigator.serviceWorker?.getRegistration(); const o = { body, tag: 'rest', icon: '/icon-192.png' }; r ? r.showNotification(t('انتهت الراحة', 'Rest is over'), o) : new Notification(t('انتهت الراحة', 'Rest is over'), o); }, Math.max(0, end - Date.now()));
}
let lock: WakeLockSentinel | null = null, want = false; const hold = async () => { if (want && !lock && document.visibilityState === 'visible') try { lock = await navigator.wakeLock.request('screen'); lock.onrelease = () => { lock = null; }; } catch { /* low battery or unsupported */ } }; document.addEventListener('visibilitychange', hold);
export const awake = (on: boolean) => { want = on; if (on) void hold(); else { void lock?.release(); lock = null; } };

export const saveFile = async (name: string, data: Blob | string, type = 'text/csv') => {
  const b = typeof data === 'string' ? new Blob(['\ufeff' + data], { type }) : data, f = new File([b], name, { type: b.type }); if (matchMedia('(pointer: coarse)').matches && navigator.canShare?.({ files: [f] })) { try { await navigator.share({ files: [f] }); return; } catch (e) { if ((e as Error).name === 'AbortError') return; } }
  const a = document.createElement('a'); a.href = URL.createObjectURL(b); a.download = name; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 60000);
};
export const pickFile = (accept: string, o: { camera?: boolean; multiple?: boolean } = {}) => new Promise<File[]>(ok => { const i = document.createElement('input'); i.type = 'file'; i.accept = accept; i.multiple = !!o.multiple; if (o.camera) i.capture = 'environment'; i.onchange = () => ok([...(i.files ?? [])]); i.oncancel = () => ok([]); i.click(); });
export const copy = (s: string) => navigator.clipboard.writeText(s); export const paste = () => navigator.clipboard.readText().catch(() => '');
export async function shareText(s: string): Promise<'copied' | 'shared' | null> { if (navigator.share && matchMedia('(pointer: coarse)').matches) try { await navigator.share({ text: s }); return 'shared'; } catch (e) { if ((e as Error).name === 'AbortError') return null; } await copy(s); return 'copied'; }

/* ---------- photos and one video, kept in this browser only ---------- */
async function shrink(f: Blob): Promise<Blob> { const b = await createImageBitmap(f, { imageOrientation: 'from-image' }), k = Math.min(1, 1600 / Math.max(b.width, b.height)), c = document.createElement('canvas'); c.width = Math.round(b.width * k); c.height = Math.round(b.height * k); c.getContext('2d')!.drawImage(b, 0, 0, c.width, c.height); b.close(); return new Promise((ok, no) => c.toBlob(x => (x ? ok(x) : no(new Error('image'))), 'image/jpeg', 0.82)); }
export async function keepMedia(files: File[]): Promise<Media[]> { const o: Media[] = []; for (const f of files) try { const v = f.type.startsWith('video/'), b = v ? f : await shrink(f), k = 'm:' + uid(); await db.write([[k, new Blob([await b.arrayBuffer()], { type: b.type })]]); o.push({ uri: k, type: v ? 'video' : 'image' }); } catch { /* an unreadable file is skipped */ } return o; }
const urls: Record<string, string> = {};
export const mediaUrl = async (u: string) => (urls[u] ??= await db.getItem<Blob>(u).then(b => (b ? URL.createObjectURL(b) : '')));
export const useMedia = (u?: string) => { const [s, set] = useState(u ? urls[u] ?? '' : ''); useEffect(() => { let on = true; if (u) void mediaUrl(u).then(x => on && set(x)); else set(''); return () => { on = false; }; }, [u]); return s; };
