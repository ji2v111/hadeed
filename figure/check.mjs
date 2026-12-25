import { MAP } from './map.js'; import fs from 'fs';
const X = JSON.parse(fs.readFileSync(process.argv[2])), seen = new Map(), U = new Set(), S = new Set();
for (const [m, o, ids] of MAP) for (const i of ids.split(' ').map(Number)) { if (seen.has(i)) console.log('twice', i, X[i]?.name, m, seen.get(i)); seen.set(i, m); U.add(m + JSON.stringify(o)); S.add(m + JSON.stringify(o) + X[i].m + [...X[i].s].sort()); }
const miss = X.map((x, i) => i).filter(i => !seen.has(i)); console.log('missing', miss.length, miss.map(i => i + ':' + X[i].name).join('|')); console.log('movements', U.size, 'sheets', S.size);
