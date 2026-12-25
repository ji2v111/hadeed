import react from '@vitejs/plugin-react'; import { createHash } from 'node:crypto'; import { cpSync, createReadStream, existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'; import { join } from 'node:path'; import { defineConfig, type Plugin } from 'vite';
const res = join(import.meta.dirname, '../App/Resources'), kinds = { '.webp': 'image/webp', '.wav': 'audio/wav' } as Record<string, string>;
/** Pictures and sounds are shared with the iPhone app, and the service worker gets the list of files that must work offline. */
const shared = (): Plugin => ({
  name: 'shared', configureServer(s) { s.middlewares.use((q, r, next) => { const m = /^\/(figures|sounds)\/[\w/-]+(\.\w+)$/.exec((q.url ?? '').split('?')[0]), f = m && join(res, m[0]); if (m && f && existsSync(f)) { r.setHeader('content-type', kinds[m[2]] ?? ''); createReadStream(f).pipe(r); } else next(); }); },
  closeBundle() {
    const out = join(import.meta.dirname, 'dist'); if (!existsSync(join(out, 'index.html'))) return; for (const d of ['figures', 'sounds']) cpSync(join(res, d), join(out, d), { recursive: true });
    const ls = (d: string) => readdirSync(join(out, d)).map(f => `/${d}/${f}`), stills = ls('figures').filter(f => f.endsWith('s.webp'));
    const core = ['/', '/manifest.webmanifest', '/icon-180.png', ...ls('assets').filter(f => !f.endsWith('.map')), ...ls('sounds'), ...ls('figures/body')], v = createHash('sha256').update(core.join()).update(readFileSync(join(out, 'index.html'))).digest('hex').slice(0, 10);
    writeFileSync(join(out, 'sw.js'), readFileSync(join(import.meta.dirname, 'src/sw.js'), 'utf8').replace('__V__', v).replace('__CORE__', JSON.stringify(core)).replace('__STILLS__', JSON.stringify(stills)));
    writeFileSync(join(out, '_headers'), '/assets/*\n  cache-control: public, max-age=31536000, immutable\n/figures/*\n  cache-control: public, max-age=2592000\n/sw.js\n  cache-control: no-cache\n');
  },
});
export default defineConfig({ plugins: [react(), shared()], build: { target: 'es2022', chunkSizeWarningLimit: 2500 }, server: { fs: { allow: ['..'] } } });
