/* Renders every exercise to figure/out: a 4x4 sheet of the movement, a small still, and the index the app reads.
   node render.cjs <exercises.json> [shard/of] [only,ids]   (serve this folder on :8123 first) */
const { chromium } = require('playwright'), fs = require('fs'), path = require('path'), crypto = require('crypto');
const X = JSON.parse(fs.readFileSync(process.argv[2])), [s, of] = (process.argv[3] ?? '0/1').split('/').map(Number), only = process.argv[4]?.split(',').map(Number), out = path.join(__dirname, 'out');
const N = 16, SIZE = 512;
(async () => {
  const { MAP } = await import('./map.js'); fs.mkdirSync(out, { recursive: true }); const sheets = new Map(), index = {};
  for (const [m, o, ids] of MAP) for (const i of ids.split(' ').map(Number)) { const x = X[i], key = JSON.stringify([m, o, x.m, [...x.s].sort()]); if (!sheets.has(key)) sheets.set(key, { id: 'f' + crypto.createHash('sha1').update(key).digest('hex').slice(0, 7), m, o, prim: [x.m], sec: x.s, first: i }); index[x.id] = sheets.get(key).id; }
  const list = [...sheets.values()].filter((q, i) => (only ? only.includes(q.first) : i % of === s)), b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), p = await b.newPage();
  await p.goto('http://localhost:8123/stage.html'); await p.waitForFunction('window.ready', null, { timeout: 60000 }); const loops = {}; let n = 0;
  for (const q of list) { const f = path.join(out, q.id); if (!only && fs.existsSync(f + '.json')) { loops[q.id] = JSON.parse(fs.readFileSync(f + '.json')).loop; continue; }
    const r = await p.evaluate(async ({ q, N, SIZE }) => { const x = moves.M[q.m](q.o); Object.assign(x, { prim: q.prim, sec: q.sec }); const big = sprite(x, { size: SIZE, n: N, cols: 4 }).cv, k = x.loop ? 0.25 : ['st', 'neck'].includes(q.m) ? 1 : 0.72, t = sprite(x, { size: 440, still: k }).cv, c = document.createElement('canvas'); c.width = c.height = 192; const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(t, 0, 0, 192, 192); return { a: await enc(big, 'image/webp', 0.64), b: await enc(c, 'image/webp', 0.8), loop: !!x.loop }; }, { q, N, SIZE });
    fs.writeFileSync(f + '.webp', Buffer.from(r.a, 'base64')); fs.writeFileSync(f + 's.webp', Buffer.from(r.b, 'base64')); fs.writeFileSync(f + '.json', JSON.stringify({ loop: r.loop })); if (++n % 25 === 0) console.log(s, n, '/', list.length); }
  if (s === 0) fs.writeFileSync(path.join(out, 'index.json'), JSON.stringify({ index }));
  console.log('done', s, list.length); await b.close();
})();
