/* Front and back of the same figure, plus one transparent layer per muscle, for the muscle maps. node bodymap.cjs */
const { chromium } = require('playwright'), fs = require('fs'), path = require('path'), out = path.join(__dirname, 'out');
const M = ['abdominals', 'shoulders', 'biceps', 'triceps', 'forearms', 'quadriceps', 'hamstrings', 'calves', 'glutes', 'adductors', 'abductors', 'lats', 'upper_back', 'traps', 'lower_back', 'chest', 'neck'];
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), p = await b.newPage(); await p.goto('http://localhost:8123/stage.html'); await p.waitForFunction('window.ready', null, { timeout: 60000 });
  const r = await p.evaluate(async M => {
    const S = 760, W = 330, Y = 78, H = 640, pose = az => ({ az, el: 2, f: () => ({ pel: [0, 0.92, 0], pit: 0, nk: 0, leg: { g: [0.13, 0, 0] }, arm: s => ({ g: [0.36, s.y - 0.5, s.z + 0.03], th: [0, 0, 1], d: [0.25, -1, 0], pole: [0.6, 0, -1] }) }) });
    let floor; window.F.root.parent.traverse(o => { if (o.material?.type === 'ShadowMaterial') floor = o; }); if (floor) floor.visible = false;
    const shot = prim => { const c = document.createElement('canvas'); c.width = W * 2; c.height = H; const g = c.getContext('2d', { willReadFrequently: true }); [0, 180].forEach((a, i) => { const m = pose(a); m.prim = prim; m.sec = []; const s = sprite(m, { size: S, still: 0, bg: 'rgba(0,0,0,0)' }).cv; g.drawImage(s, (S - W) / 2, Y, W, H, i * W, 0, W, H); }); return c; };
    const base = shot([]), A = base.getContext('2d').getImageData(0, 0, W * 2, H), o = { base: await enc(base, 'image/webp', 0.86) }, cover = {};
    for (const m of M) { const c = shot([m]), g = c.getContext('2d'), d = g.getImageData(0, 0, W * 2, H); let n = 0; for (let i = 0; i < d.data.length; i += 4) { const k = Math.min(1, (Math.abs(d.data[i] - A.data[i]) + Math.abs(d.data[i + 1] - A.data[i + 1]) + Math.abs(d.data[i + 2] - A.data[i + 2])) / 150); d.data[i + 3] *= k < 0.06 ? 0 : k; if (k > 0.3) n++; } g.putImageData(d, 0, 0); cover[m] = n; o[m] = await enc(c, 'image/webp', 0.8); }
    return { o, cover };
  }, M); console.log(r.cover); fs.mkdirSync(out + '/body', { recursive: true }); for (const k in r.o) fs.writeFileSync(`${out}/body/${k}.webp`, Buffer.from(r.o[k], 'base64')); await b.close();
})();
