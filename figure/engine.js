// Poses one CC0 body by targets (hands, feet, pelvis) and renders it with equipment.
import * as THREE from './lib/three.module.js';
const V3 = THREE.Vector3, Q = THREE.Quaternion, M4 = THREE.Matrix4, D2R = Math.PI / 180;
export const v = (x, y, z) => (Array.isArray(x) ? new V3(...x) : x.isVector3 ? x.clone() : new V3(x, y, z));
const bin = async (f, T) => new T(await (await fetch('build/' + f)).arrayBuffer());
export const lerp = (a, b, t) => (Array.isArray(a) ? a.map((x, i) => lerp(x, b[i], t)) : a + (b - a) * t);
export const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
export const ss = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const frame = (d, n) => { const x = d.clone().normalize(), z = n.clone().addScaledVector(x, -n.dot(x)).normalize(), y = z.clone().cross(x); return new Q().setFromRotationMatrix(new M4().makeBasis(x, y, z)); };
const between = (d0, n0, d, n) => frame(d, n).multiply(frame(d0, n0).invert());
const euler = (p, y, r) => new Q().setFromEuler(new THREE.Euler(p * D2R, y * D2R, r * D2R, 'YXZ'));

export async function load() {
  const [pos, wgt, bon, idx, rig] = await Promise.all([bin('pos.bin', Float32Array), bin('wgt.bin', Float32Array), bin('bon.bin', Uint16Array), bin('idx.bin', Uint32Array), fetch('build/rig.json').then(r => r.json())]);
  const H = Object.fromEntries(Object.entries(rig.joints).map(([k, p]) => [k, v(p)])), g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setIndex(new THREE.BufferAttribute(idx, 1)); g.computeVertexNormals();
  g.setAttribute('skinWeight', new THREE.BufferAttribute(wgt, 4)); g.setAttribute('skinIndex', new THREE.BufferAttribute(bon, 4)); g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(pos.length), 3));
  const B = rig.bones, ix = Object.fromEntries(B.map((b, i) => [b, i]));
  const bones = B.map(() => { const b = new THREE.Bone(); b.matrixAutoUpdate = false; return b; }), inv = B.map(b => new M4().makeTranslation(H[b].clone().negate()));
  const mat = new THREE.MeshPhysicalMaterial({ vertexColors: true, roughness: 0.62, metalness: 0, clearcoat: 0.12, clearcoatRoughness: 0.6 }), mesh = new THREE.SkinnedMesh(g, mat); mesh.frustumCulled = false; mesh.castShadow = true; mesh.receiveShadow = true;
  const root = new THREE.Group(); bones.forEach(b => root.add(b)); root.add(mesh); mesh.bind(new THREE.Skeleton(bones, inv), new M4());
  const rest = { arm: {}, leg: {}, hand: {}, foot: {} };
  for (const s of 'LR') {
    const S = H['ua' + s], E = H['fa' + s], W = H['hand' + s], a = W.clone().sub(S).normalize(), p = E.clone().sub(S); p.addScaledVector(a, -p.dot(a)).normalize();
    const u = E.clone().sub(S), f = W.clone().sub(E); rest.arm[s] = { u, f, l1: u.length(), l2: f.length(), pole: p };
    const d = H['f1' + s].clone().sub(W).normalize(), th = H['idx' + s].clone().sub(H['pin' + s]).normalize(); th.addScaledVector(d, -th.dot(d)).normalize(); rest.hand[s] = { d, th, m: s === 'L' ? d.clone().cross(th) : th.clone().cross(d) };
    const lu = H['sh' + s].clone().sub(H['thi' + s]), lf = H['foot' + s].clone().sub(H['sh' + s]), k = v(H['toe' + s].x - H['foot' + s].x, 0, H['toe' + s].z - H['foot' + s].z).normalize(); rest.leg[s] = { u: lu, f: lf, l1: lu.length(), l2: lf.length(), pole: k }; rest.foot[s] = { d: k, up: v(0, 1, 0) };
  }
  const paint = painter(g, H, rest, ix);
  const M = { r: B.map(() => new Q()), p: B.map(() => new V3()) };
  const put = (b, par, q) => { const i = ix[b], j = ix[par]; M.p[i].copy(H[b]).sub(H[par]).applyQuaternion(M.r[j]).add(M.p[j]); M.r[i].copy(q); };
  const limb = (S, T, R, pole) => { const L = R.l1 + R.l2, to = T.clone().sub(S); let d = to.length(); const over = d - L * 0.999; d = Math.min(d, L * 0.999); const a = to.normalize(), p = pole.clone().addScaledVector(a, -pole.dot(a)); if (p.length() < 1e-3) p.set(0, 0, 1).addScaledVector(a, -a.z); p.normalize(); const c = clamp((R.l1 ** 2 + d * d - R.l2 ** 2) / (2 * R.l1 * d), -1, 1), J = S.clone().addScaledVector(a, R.l1 * c).addScaledVector(p, R.l1 * Math.sqrt(1 - c * c)), E = S.clone().addScaledVector(a, d); const u = J.clone().sub(S), f = E.clone().sub(J); return { J, E, u, f, nu: p.clone().cross(a), over }; };
  const n0 = R => { const a = R.u.clone().add(R.f).normalize(), p = R.pole.clone().addScaledVector(a, -R.pole.dot(a)).normalize(); return p.cross(a); };
  const warn = [];
  /** Solves a pose. Hands and feet may be functions of the solved shoulders and hips. */
  function solve(P) {
    warn.length = 0; const Rp = euler(P.pit ?? 0, P.yaw ?? 0, P.rol ?? 0); M.r[0].copy(Rp); M.p[0].copy(v(P.pel ?? H.pelvis.toArray()));
    const b = P.bend ?? 0, sd = P.side ?? 0, tw = P.tw ?? 0; let q = Rp.clone(); [['sp1', 'pelvis', 0.3], ['sp2', 'sp1', 0.4], ['chest', 'sp2', 0.3]].forEach(([c, par, w]) => { q = q.clone().multiply(euler(b * w, tw * w, sd * w)); put(c, par, q); });
    const nk = P.nk ?? 0, ny = P.ny ?? 0, nr = P.nr ?? 0; const qn = q.clone().multiply(euler(nk * 0.45, ny * 0.4, nr * 0.45)); put('neck', 'chest', qn); put('head', 'neck', qn.clone().multiply(euler(nk * 0.55, ny * 0.6, nr * 0.55)));
    const out = { chest: q, S: {}, G: {}, E: {}, th: {}, d: {}, m: {}, K: {}, A: {}, hip: {} };
    for (const s of 'LR') {
      const sg = s === 'L' ? 1 : -1, mir = x => (sg > 0 ? x : v(-x.x, x.y, x.z)); let sp = P['arm' + s] ?? P.arm ?? {}; const own = !!P['arm' + s];
      let shr = P.shrug ?? 0, pro = P.pro ?? 0; const R = rest.arm[s]; let r = null;
      for (let it = 0; it < 4; it++) {
        const lift = r ? clamp((r.u.clone().normalize().dot(v(0, 1, 0).applyQuaternion(q)) + 0.15) / 1.1) : 0; const qc = q.clone().multiply(euler(0, -sg * pro, sg * (shr + lift * 24))); put('clav' + s, 'chest', qc); put('ua' + s, 'clav' + s, qc);
        const S = M.p[ix['ua' + s]].clone(); let h = typeof sp === 'function' ? sp(own ? S : mir(S.clone()), v => v.clone().applyQuaternion(q)) : sp; const fx = x => (own ? v(x) : mir(v(x)));
        const pole = fx(h.pole ?? [0.35, -0.1, -1]); let G = h.g ? fx(h.g) : S.clone().add(v(sg * 0.1, -0.62, 0.06)); const d = h.d ? fx(h.d).normalize() : r ? r.f.clone().normalize() : G.clone().sub(S).normalize(); const th = fx(h.th ?? [0, 0, 1]); th.addScaledVector(d, -th.dot(d)); if (th.length() < 0.05) th.set(0, 0, 1).addScaledVector(d, -d.z); th.normalize(); const m = sg > 0 ? d.clone().cross(th) : th.clone().cross(d);
        const off = h.flat ? [0.075, 0.018] : [0.082, 0.03]; const W = G.clone().addScaledVector(d, -off[0]).addScaledVector(m, -off[1]); r = limb(S, W, R, pole); r.d = d; r.th = th; r.m = m; r.W = W; r.S = S; r.h = h;
      }
      if (r.over > 0.03) warn.push(`arm${s} +${r.over.toFixed(2)}`);
      const nn = n0(R), full = between(R.u, nn, r.u, r.nu), par = M.r[ix['clav' + s]], u0 = R.u.clone().applyQuaternion(par).normalize(), sw = new Q().setFromUnitVectors(u0, r.u.clone().normalize()).multiply(par); if (sw.dot(full) < 0) full.set(-full.x, -full.y, -full.z, -full.w);
      put('ua' + s, 'clav' + s, sw.clone().slerp(full, 0.45)); put('ub' + s, 'ua' + s, full); const qf = between(R.f, nn, r.f, r.nu); put('fa' + s, 'ub' + s, qf); M.p[ix['fa' + s]].copy(r.J);
      const hr = rest.hand[s], qh = between(hr.d, hr.m, r.d, r.m), al = new Q().setFromUnitVectors(R.f.clone().applyQuaternion(qh).normalize(), r.f.clone().normalize()).multiply(qh); if (al.dot(qf) < 0) al.set(-al.x, -al.y, -al.z, -al.w); put('fb' + s, 'fa' + s, qf.clone().slerp(al, 0.65)); put('hand' + s, 'fb' + s, qh); M.p[ix['hand' + s]].copy(r.E);
      const c = r.h.curl ?? (r.h.flat ? 0 : 1), ax = hr.th.clone().multiplyScalar(s === 'L' ? -1 : 1); let qk = qh.clone(); [['f1', 'hand', 52], ['f2', 'f1', 82], ['f3', 'f2', 48]].forEach(([a, p, g]) => { qk = qk.clone().multiply(new Q().setFromAxisAngle(ax, (g * c - (r.h.flat ? 12 : 0)) * D2R)); put(a + s, p + s, qk); });
      let qt = qh.clone().multiply(new Q().setFromAxisAngle(hr.d, (s === 'L' ? -1 : 1) * -28 * c * D2R)); ['th1', 'th2', 'th3'].forEach((a, i) => { qt = qt.clone().multiply(new Q().setFromAxisAngle(ax, [6, 22, 30][i] * c * D2R)); put(a + s, (i ? 'th' + i : 'hand') + s, qt); });
      const G = M.p[ix['hand' + s]].clone().addScaledVector(r.d, 0.082).addScaledVector(r.m, 0.03); Object.assign(out, { [s]: 1 }); out.S[s] = r.S; out.G[s] = G; out.E[s] = r.J; out.th[s] = r.th; out.d[s] = r.d; out.m[s] = r.m; out['W' + s] = r.E;
    }
    for (const s of 'LR') {
      const sg = s === 'L' ? 1 : -1, own = !!P['leg' + s]; let l = P['leg' + s] ?? P.leg ?? {}; const R = rest.leg[s]; put('thi' + s, 'pelvis', Rp); const S = M.p[ix['thi' + s]].clone(), fx = x => (own || sg > 0 ? v(x) : v(-x[0], x[1], x[2])); if (typeof l === 'function') l = l(own || sg > 0 ? S : v(-S.x, S.y, S.z));
      let A, qF, qT; const f0 = rest.foot[s];
      if (l.a) { A = fx(l.a); const fd = l.fd ? fx(l.fd) : null; qF = fd ? between(f0.d, f0.up, fd.normalize(), fx(l.fu ?? [0, 1, 0])) : null; }
      else { const yaw = (l.yaw ?? 12) * D2R * sg * (own ? sg : 1), dir = v(Math.sin(yaw), 0, Math.cos(yaw)), flat = between(f0.d, f0.up, dir, v(0, 1, 0)), g = fx(l.g ?? [0.13, 0, 0]); const pit = l.pit ?? 0, piv = pit >= 0 ? H['toe' + s] : H['foot' + s].clone().addScaledVector(f0.d, -0.04).setY(0), rel = H['foot' + s].clone().sub(piv.clone().setY(pit >= 0 ? 0.02 : 0)), axis = v(0, 1, 0).cross(dir).normalize(), rq = new Q().setFromAxisAngle(axis, pit * D2R); const pv = piv.clone().sub(H['foot' + s]).setY(0).applyQuaternion(flat).add(g).setY(g.y + (pit >= 0 ? 0.02 : 0)); A = rel.applyQuaternion(flat).applyQuaternion(rq).add(pv); qF = rq.clone().multiply(flat); if (pit > 0 && !l.stiff) qT = flat; }
      const kp = l.pole ? fx(l.pole) : f0.d.clone().applyQuaternion(qF ?? Rp).setY(0).add(v(0, 0.0001, 0)); const r = limb(S, A, R, kp); if (r.over > 0.03) warn.push(`leg${s} +${r.over.toFixed(2)}`);
      const nn = n0(R), full = between(R.u, nn, r.u, r.nu), u0 = R.u.clone().applyQuaternion(Rp).normalize(); put('thi' + s, 'pelvis', full); const qs = between(R.f, nn, r.f, r.nu); put('sh' + s, 'thi' + s, qs); if (!qF) { qF = qs.clone().multiply(new Q().setFromAxisAngle(v(1, 0, 0), (l.pt ?? 0) * D2R)); } put('foot' + s, 'sh' + s, qF); put('toe' + s, 'foot' + s, qT ?? qF); out.K[s] = r.J; out.A[s] = r.E; out.hip[s] = S;
    }
    out.pel = M.p[0].clone(); out.Rp = Rp; out.head = M.p[ix.head].clone().add(v(0, 0.09, 0.02).applyQuaternion(M.r[ix.head])); out.chestP = M.p[ix.chest].clone(); out.up = v(0, 1, 0).applyQuaternion(q); out.fw = v(0, 0, 1).applyQuaternion(q); out.toe = { L: M.p[ix.toeL].clone(), R: M.p[ix.toeR].clone() };
    B.forEach((_, i) => { bones[i].matrix.compose(M.p[i], M.r[i], v(1, 1, 1)); bones[i].matrixWorldNeedsUpdate = true; });
    out.pts = [...B.map((_, i) => M.p[i].clone()), out.head.clone().addScaledVector(v(0, 1, 0).applyQuaternion(M.r[ix.head]), 0.12)]; out.warn = [...warn]; return out;
  }
  return { root, mesh, solve, paint, H, rest };
}

/** Vertex colours: skin, shorts, shoes, hair and a soft mask for each muscle. */
function painter(g, H, rest, ix) {
  const P = g.attributes.position.array, N = g.attributes.normal.array, W = g.attributes.skinWeight.array, I = g.attributes.skinIndex.array, C = g.attributes.color, n = P.length / 3, masks = {}, base = new Uint8Array(n); const add = (k, i, w) => { if (w > 0.01) (masks[k] ??= new Float32Array(n))[i] = Math.max(masks[k][i], w); };
  const bw = (i, ...b) => { let s = 0; for (let k = 0; k < 4; k++) if (b.includes(I[i * 4 + k])) s += W[i * 4 + k]; return s; }, box = (x, a, b, f = 0.02) => ss(a - f, a + f, x) * (1 - ss(b - f, b + f, x));
  const cloth = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const x = P[i * 3], y = P[i * 3 + 1], z = P[i * 3 + 2], nx = N[i * 3], ny = N[i * 3 + 1], nz = N[i * 3 + 2], s = x >= 0 ? 'L' : 'R', ax = Math.abs(x), j = b => ix[b + s], ox = nx * Math.sign(x || 1);
    const arm = bw(i, j('ua'), j('ub')), fore = bw(i, j('fa'), j('fb')), hand = bw(i, j('hand'), j('f1'), j('f2'), j('f3'), j('th1'), j('th2'), j('th3')), torso = bw(i, ix.sp1, ix.sp2, ix.chest, j('clav'), ix.pelvis, ix.neck), thigh = bw(i, j('thi')), shin = bw(i, j('sh')), foot = bw(i, j('foot'), j('toe')), head = bw(i, ix.head);
    const R = rest.arm[s], S = H['ua' + s], ud = R.u.clone().normalize(), rel = v(x, y, z).sub(S), al = rel.dot(ud), side = nx * R.pole.x + ny * R.pole.y + nz * R.pole.z, on = clamp(arm * 1.4);
    if (head < 0.5 && hand < 0.5) {
      add('shoulders', i, clamp((arm + bw(i, j('clav'))) * 1.5) * box(al, -0.07, 0.115, 0.018) * ss(0.135, 0.165, ax) * ss(-0.75, -0.2, ny + ox * 0.8));
      add('biceps', i, on * box(al, 0.1, 0.245, 0.02) * ss(-0.1, -0.4, side)); add('triceps', i, on * box(al, 0.075, 0.25, 0.02) * ss(-0.02, 0.3, side)); add('forearms', i, ss(0.45, 0.8, fore) * ss(0.36, 0.42, ax));
      const tr = clamp(torso + bw(i, j('clav')) * 0.3 + arm * 0.5), front = ss(0.05, 0.4, nz), rear = ss(0.0, -0.35, nz);
      add('chest', i, tr * front * box(y, 1.225 + ax * 0.12, 1.4 - ax * 0.05, 0.014) * ss(0.004, 0.014, ax) * (1 - ss(0.165, 0.185, ax)));
      add('abdominals', i, tr * ss(-0.1, 0.25, nz) * box(y, 0.93, 1.205 - ax * 0.35, 0.016) * (1 - 0.0 * ax));
      add('lats', i, tr * ss(0.28, 0.0, nz) * box(y, 1.07, 1.315, 0.02) * ss(0.035 + (y - 1.07) * 0.12, 0.06 + (y - 1.07) * 0.12, ax)); add('upper_back', i, tr * rear * box(y, 1.21, 1.4, 0.02) * (1 - ss(0.13, 0.16, ax)));
      add('traps', i, clamp(tr + bw(i, ix.neck)) * ss(0.35, 0.0, nz) * box(y, 1.375 - (0.13 - Math.min(ax, 0.13)) * 1.1, 1.54, 0.015) * (1 - ss(0.12, 0.15, ax))); add('lower_back', i, tr * rear * box(y, 0.96, 1.12, 0.02) * (1 - ss(0.075, 0.1, ax)));
      add('neck', i, bw(i, ix.neck) * box(y, 1.46, 1.57, 0.02));
      const leg = clamp((thigh + bw(i, ix.pelvis)) * 1.3); add('glutes', i, leg * ss(0.15, -0.25, nz) * box(y, 0.795, 0.985, 0.02)); add('quadriceps', i, leg * ss(-0.15, 0.25, nz + ox * 0.35) * box(y, 0.535, 0.87, 0.025)); add('hamstrings', i, leg * ss(0.0, -0.35, nz) * box(y, 0.53, 0.8, 0.02));
      add('adductors', i, leg * ss(-0.1, -0.5, ox) * box(y, 0.66, 0.88, 0.02)); add('abductors', i, leg * ss(0.45, 0.8, ox) * box(y, 0.8, 0.98, 0.025)); add('calves', i, ss(0.5, 0.8, shin) * box(y, 0.17, 0.47, 0.025) * ss(0.35, -0.05, nz));
    }
    if (foot > 0.5 && y < 0.105) { base[i] = 2; cloth[i] = 0.007; } else if ((thigh + bw(i, ix.pelvis) > 0.5 || (torso > 0.5 && y < 1)) && y > 0.70 && y < 0.985) { base[i] = 1; cloth[i] = 0.006; } else if (head > 0.5 && (y > 1.655 - Math.max(0, z - 0.03) * -0.35 && !(z > 0.12 && y < 1.668) || (z < 0.03 && y > 1.6))) { base[i] = 3; cloth[i] = 0.008; }
  }
  // sole: flatten; shoes: smooth the toes away
  const nb = Array.from({ length: n }, () => []); const id = g.index.array; for (let i = 0; i < id.length; i += 3) for (let k = 0; k < 3; k++) nb[id[i + k]].push(id[i + (k + 1) % 3]);
  const sm = (test, it, w) => { const list = []; for (let i = 0; i < n; i++) if (test(i)) list.push(i); for (let t = 0; t < it; t++) { const o = list.map(i => { let a = 0, b = 0, c = 0; for (const j of nb[i]) { a += P[j * 3]; b += P[j * 3 + 1]; c += P[j * 3 + 2]; } const m = nb[i].length; return [a / m, b / m, c / m]; }); list.forEach((i, q) => { for (let k = 0; k < 3; k++) P[i * 3 + k] += (o[q][k] - P[i * 3 + k]) * w; }); } };
  sm(i => base[i] === 2, 60, 0.6); sm(i => base[i] === 1, 5, 0.5); sm(i => base[i] === 3, 8, 0.5); g.computeVertexNormals(); const NN = g.attributes.normal.array; for (let i = 0; i < n; i++) if (cloth[i]) for (let k = 0; k < 3; k++) P[i * 3 + k] += NN[i * 3 + k] * cloth[i] * (base[i] === 2 ? 1.8 : 1); for (let i = 0; i < n; i++) if (base[i] === 2) P[i * 3 + 1] = Math.max(0, P[i * 3 + 1]); g.computeVertexNormals(); g.attributes.position.needsUpdate = true;
  const col = h => { const c = new THREE.Color(h); return [c.r, c.g, c.b]; }, skin = col('#c9beb4'), shorts = col('#2f4a4f'), shoe = col('#eef2f1'), hair = col('#3a3431'), hot = col('#ff5a36'), warm = col('#ffab84');
  return (prim = [], sec = []) => { for (let i = 0; i < n; i++) { const b = [skin, shorts, shoe, hair][base[i]]; let a = 0, w = 0; for (const m of prim) a = Math.max(a, masks[m]?.[i] ?? 0); for (const m of sec) w = Math.max(w, masks[m]?.[i] ?? 0); for (let k = 0; k < 3; k++) { let c = b[k]; c += (warm[k] - c) * w * 0.8; c += (hot[k] - c) * a; C.array[i * 3 + k] = c; } } C.needsUpdate = true; };
}

/* ---------- equipment ---------- */
const MAT = {}; const mat = (c, r = 0.5, m = 0.1) => (MAT[c + r + m] ??= new THREE.MeshStandardMaterial({ color: c, roughness: r, metalness: m }));
const IRON = '#4f6066', STEEL = '#b9c6c9', PAD = '#25666d', FRAME = '#6f8389', RUB = '#3c4b50', HOT = '#e8b04a';
const mk = (geo, m) => { const o = new THREE.Mesh(geo, m); o.castShadow = true; o.receiveShadow = true; return o; };
const rod = (a, b, r, m) => { const d = b.clone().sub(a), o = mk(new THREE.CylinderGeometry(r, r, d.length(), 14), m); o.position.copy(a).addScaledVector(d, 0.5); o.quaternion.setFromUnitVectors(v(0, 1, 0), d.normalize()); return o; };
const disc = (c, ax, r, w, m) => { const o = mk(new THREE.CylinderGeometry(r, r, w, 36), m); o.position.copy(c); o.quaternion.setFromUnitVectors(v(0, 1, 0), ax.clone().normalize()); return o; };
const rbox = (w, h, d, r = 0.025) => { const s = new THREE.Shape(), a = w / 2 - r, b = h / 2 - r; s.absarc(a, b, r, 0, Math.PI / 2); s.absarc(-a, b, r, Math.PI / 2, Math.PI); s.absarc(-a, -b, r, Math.PI, 1.5 * Math.PI); s.absarc(a, -b, r, 1.5 * Math.PI, 2 * Math.PI); const g = new THREE.ExtrudeGeometry(s, { depth: d - 2 * r * 0.6, bevelThickness: r * 0.6, bevelSize: 0, bevelSegments: 2, curveSegments: 5 }); g.translate(0, 0, -(d - 2 * r * 0.6) / 2); return g; };
const box = (c, w, h, d, m, q) => { const o = mk(rbox(w, h, d, Math.min(0.03, w / 3, h / 3, d / 2)), m); o.position.copy(v(c)); if (q) o.quaternion.copy(q); return o; };
/** Each prop: (options, solved body) => meshes. `fit` points are used for framing. */
export const PROP = {
  bar({ c, ax = [1, 0, 0], load = 0.21, len = 1.7, ez, r = 0.013, grip = 0 }, o) { const C = v(c ?? o.G.L.clone().add(o.G.R).multiplyScalar(0.5)), A = v(ax).normalize(), at = k => C.clone().addScaledVector(A, k), g = [rod(at(-len / 2), at(len / 2), r, mat(STEEL, 0.3, 0.6))]; if (ez) { const u = v(0, 1, 0); } const h = len / 2; if (load) for (const s of [-1, 1]) { g.push(disc(at(s * (h - 0.2)), A, load, 0.045, mat(IRON, 0.6)), disc(at(s * (h - 0.2)), A, load * 0.45, 0.052, mat(HOT, 0.5)), disc(at(s * (h - 0.155)), A, load * 0.72, 0.035, mat(IRON, 0.6)), disc(at(s * (h - 0.1)), A, 0.026, 0.2, mat(STEEL, 0.3, 0.6)), disc(at(s * (h - 0.24)), A, 0.032, 0.025, mat(STEEL, 0.3, 0.6))); } g.fit = [at(-h * (load ? 0.9 : 1)), at(h * (load ? 0.9 : 1))].flatMap(p => [p.clone().add(v(0, load, 0)), p.clone().add(v(0, -load, 0))]); return g; },
  db({ hand = 'LR', k = 1, w }, o) { const g = []; for (const s of hand) { const C = o.G[s], A = o.th[s]; g.push(rod(C.clone().addScaledVector(A, -0.075), C.clone().addScaledVector(A, 0.075), 0.014, mat(STEEL, 0.3, 0.6))); for (const e of [-1, 1]) g.push(disc(C.clone().addScaledVector(A, e * 0.095 * 1), A, 0.052 * k, 0.05, mat(IRON, 0.55)), disc(C.clone().addScaledVector(A, e * 0.128), A, 0.04 * k, 0.022, mat(HOT, 0.5))); } return g; },
  /** One dumbbell held by both hands: upright or by its top plate. */
  onedb({ c, ax = [0, 1, 0], k = 1.25 }, o) { const C = c ? v(c) : o.G.L.clone().add(o.G.R).multiplyScalar(0.5), A = v(ax).normalize(), g = [rod(C.clone().addScaledVector(A, -0.09), C.clone().addScaledVector(A, 0.09), 0.016, mat(STEEL, 0.3, 0.6))]; for (const e of [-1, 1]) g.push(disc(C.clone().addScaledVector(A, e * 0.11), A, 0.056 * k, 0.06, mat(IRON, 0.55)), disc(C.clone().addScaledVector(A, e * 0.148), A, 0.043 * k, 0.02, mat(HOT, 0.5))); return g; },
  kb({ hand = 'LR', both, dir, up }, o) { const g = []; const one = (C, A, D) => { const t = new THREE.TorusGeometry(0.052, 0.013, 10, 24), h = mk(t, mat(IRON, 0.5)); const z = A.clone().cross(D).normalize(); h.quaternion.setFromRotationMatrix(new M4().makeBasis(A.clone().normalize(), z.clone().cross(A).normalize(), z)); h.position.copy(C).addScaledVector(D, 0.045); const s = mk(new THREE.SphereGeometry(0.088, 28, 20), mat(IRON, 0.5)); s.position.copy(C).addScaledVector(D, 0.155); const b = mk(new THREE.TorusGeometry(0.0885, 0.006, 8, 36), mat(HOT, 0.5)); b.position.copy(s.position); b.quaternion.setFromUnitVectors(v(0, 0, 1), D.clone().normalize()); g.push(h, s, b); }; if (both) { const C = o.G.L.clone().add(o.G.R).multiplyScalar(0.5); one(C, v(1, 0, 0), v(dir ?? [0, -1, 0]).normalize()); } else for (const s of hand) { let D = dir ? v(dir) : o.m[s].clone().multiplyScalar(-1).lerp(v(0, -1, 0), up ? 0.15 : 1); one(o.G[s], o.th[s].clone(), D.addScaledVector(o.th[s], -D.dot(o.th[s])).normalize()); } return g; },
  plate({ c, ax = [0, 0, 1], r = 0.19 }, o) { const C = c ? v(c) : o.G.L.clone().add(o.G.R).multiplyScalar(0.5), A = v(ax).normalize(); return [disc(C, A, r, 0.035, mat(IRON, 0.6)), disc(C, A, r * 0.62, 0.041, mat(HOT, 0.5)), disc(C, A, r * 0.55, 0.045, mat(IRON, 0.6)), disc(C, A, 0.028, 0.05, mat(STEEL, 0.4, 0.5))]; },
  ball({ c, r = 0.14, col = PAD }, o) { const s = mk(new THREE.SphereGeometry(r, 36, 26), mat(col, 0.55)); s.position.copy(c ? v(c) : o.G.L.clone().add(o.G.R).multiplyScalar(0.5)); const g = [s]; g.fit = [s.position.clone().add(v(r, r, 0)), s.position.clone().add(v(-r, -r, 0))]; return g; },
  /** Bench: seat surface at y, back pad raised by `inc` degrees from the hinge at z. Head side is -z. */
  bench({ inc = 0, y = 0.44, z = 0, len = 0.8, seat = 0.36, w = 0.29, x = 0, dir = 1, noseat }) { const g = [], q = new Q().setFromAxisAngle(v(1, 0, 0), inc * D2R * dir), hinge = v(x, y - 0.035, z), c = v(0, 0, -dir * len / 2).applyQuaternion(q).add(hinge); g.push(box(c, w, 0.07, len, mat(PAD, 0.7), q)); if (!noseat) g.push(box([x, y - 0.035, z + dir * (seat / 2 + 0.01)], w, 0.07, seat, mat(PAD, 0.7))); const F = mat(FRAME, 0.45, 0.4); const back = v(0, -0.05, -dir * len * 0.72).applyQuaternion(q).add(hinge), front = v(x, y - 0.07, z + (noseat ? 0 : dir * seat * 0.7)); g.push(rod(v(x, 0.03, z - dir * len * 0.75), v(x, 0.03, front.z), 0.022, F), rod(front, front.clone().setY(0.03), 0.022, F), rod(back, v(x, 0.03, z - dir * len * 0.72), 0.022, F)); for (const e of [z - dir * len * 0.75, front.z]) g.push(rod(v(x - 0.2, 0.022, e), v(x + 0.2, 0.022, e), 0.022, F)); g.fit = [v(x, 0, z - dir * len * 0.75), v(0, 0, -dir * len).applyQuaternion(q).add(hinge), front.clone().setY(0)]; return g; },
  box({ c = [0, 0.2, 0], s = [0.5, 0.4, 0.4], col = PAD, rot }) { const g = [box(c, ...s, mat(col, 0.7), rot ? euler(...rot) : undefined)]; const [x, y, z] = s.map(q => q / 2); g.fit = [v(c[0] - x, c[1] - y, c[2] - z), v(c[0] + x, c[1] + y, c[2] + z)]; return g; },
  pad({ c, s, rot = [0, 0, 0] }) { return [box(c, ...s, mat(PAD, 0.65), euler(...rot))]; },
  rod({ a, b, r = 0.02, col = FRAME }) { return [rod(v(a), v(b), r, mat(col, 0.45, 0.4))]; },
  roll({ c, len = 0.34, r = 0.05, col = PAD, ax = [1, 0, 0] }) { return [disc(v(c), v(ax), r, len, mat(col, 0.65))]; },
  mat({ z = 0, x = 0, len = 1.8, w = 0.62, rot = 0 }) { const g = [box([x, 0.008, z], w, 0.016, len, mat('#2c7078', 0.9), euler(0, rot, 0))]; g.forEach(m => { m.castShadow = false; }); g.fit = []; return g; },
  /** Cable from a pulley point to a point on the body; the stack column is drawn behind. */
  cable({ from, to, tower = true, x, z }, o) { const F = v(from), T = v(typeof to === 'function' ? to(o) : to ?? o.G.L.clone().add(o.G.R).multiplyScalar(0.5)), g = [rod(F, T, 0.0055, mat('#93a3a7', 0.5))]; g.push(disc(F, v(1, 0, 0).cross(v(0, 1, 0)), 0.0001, 0.001, mat(IRON)), disc(F, v(1, 0, 0), 0.045, 0.024, mat(IRON, 0.5))); if (tower) { const tx = x ?? F.x, tz = z ?? F.z, sx = Math.sign(tx), o2 = Math.abs(tx) > 0.3 ? v(tx + sx * 0.05, 0, tz) : v(tx, 0, tz + Math.sign(tz || 1) * 0.05), m = mat(FRAME, 0.45, 0.4); g.push(rod(o2.clone().setY(0), o2.clone().setY(2.05), 0.028, m)); g.push(box([o2.x, 0.02, o2.z], Math.abs(tx) > 0.3 ? 0.16 : 0.4, 0.04, Math.abs(tx) > 0.3 ? 0.4 : 0.16, m)); } g.fit = [F.clone()]; return g; },
  handle({ hand = 'LR' }, o) { return [...hand].map(s => rod(o.G[s].clone().addScaledVector(o.th[s], -0.065), o.G[s].clone().addScaledVector(o.th[s], 0.065), 0.015, mat(IRON, 0.5))); },
  rope({ a }, o) { const g = []; const A = a ? v(typeof a === 'function' ? a(o) : a) : null; for (const s of 'LR') { const e = o.G[s].clone().addScaledVector(o.th[s], -0.05), t = o.G[s].clone().addScaledVector(o.th[s], 0.05); g.push(rod(e, t, 0.017, mat('#d8cbb0', 0.9)), disc(e, o.th[s], 0.026, 0.03, mat('#d8cbb0', 0.9))); if (A) g.push(rod(t, A, 0.014, mat('#d8cbb0', 0.9))); } return g; },
  band({ a, b, r = 0.009, col = '#e8b04a' }, o) { const f = p => v(typeof p === 'function' ? p(o) : p); return [rod(f(a), f(b), r, mat(col, 0.7))]; },
  pullbar({ y = 2.15, w = 1.3, z = 0, posts = true }) { const F = mat(FRAME, 0.45, 0.4), g = [rod(v(-w / 2, y, z), v(w / 2, y, z), 0.016, mat(STEEL, 0.3, 0.6))]; if (posts) for (const s of [-1, 1]) g.push(rod(v(s * w / 2, 0, z), v(s * w / 2, y + 0.02, z), 0.026, F), rod(v(s * w / 2, 0.025, z - 0.28), v(s * w / 2, 0.025, z + 0.28), 0.026, F)); g.fit = [v(-w / 2, y, z), v(w / 2, y, z), v(-w / 2, 0, z), v(w / 2, 0, z)]; return g; },
  dipbars({ y = 1.12, x = 0.3, z0 = -0.28, z1 = 0.3 }) { const F = mat(FRAME, 0.45, 0.4), g = []; for (const s of [-1, 1]) g.push(rod(v(s * x, y, z0), v(s * x, y, z1), 0.018, mat(STEEL, 0.3, 0.6)), rod(v(s * x, 0, z0), v(s * x, y, z0), 0.024, F), rod(v(s * x, 0, z1), v(s * x, y, z1), 0.024, F), rod(v(s * x, 0.022, z0 - 0.12), v(s * x, 0.022, z1 + 0.12), 0.022, F)); g.fit = [v(-x, 0, z0), v(x, 0, z1), v(x, y, z0)]; return g; },
  wheel({ c, r = 0.09 }) { const C = v(c); return [disc(C, v(1, 0, 0), r, 0.05, mat(IRON, 0.7)), disc(C, v(1, 0, 0), r * 0.55, 0.056, mat(HOT, 0.5)), rod(C.clone().add(v(-0.16, 0, 0)), C.clone().add(v(0.16, 0, 0)), 0.014, mat(RUB, 0.7))]; },
  spin({ c, r = 0.24, a = 0, x = 0, col = IRON }) { const C = v(c), g = [mk(new THREE.TorusGeometry(r, 0.022, 10, 48), mat(col, 0.5))]; g[0].position.copy(C); g[0].rotation.y = Math.PI / 2; for (let i = 0; i < 3; i++) { const t = a + i * Math.PI / 3, d = v(0, Math.cos(t), Math.sin(t)).multiplyScalar(r); g.push(rod(C.clone().add(d), C.clone().sub(d), 0.006, mat(STEEL, 0.4, 0.5))); } g.fit = [C.clone().add(v(0, r, r)), C.clone().add(v(0, -r, -r))]; return g; },
};
export function shadowPlane() { const m = new THREE.Mesh(new THREE.PlaneGeometry(12, 12), new THREE.ShadowMaterial({ opacity: 0.3 })); m.rotation.x = -Math.PI / 2; m.receiveShadow = true; return m; }
export { THREE };
