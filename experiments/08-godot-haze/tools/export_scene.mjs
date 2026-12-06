// Builds experiment 04's Moheda scene with 04's own code and writes it for Godot as scene.json (header) + scene.bin (float32).
// shortcut: reuses 04's JS generator so both builds show the same scene; a real build would generate in-engine or in a pipeline step.
import fs from 'fs'; import zlib from 'zlib'; import path from 'path'; import { createRequire } from 'module';
const require = createRequire(import.meta.url), THREE = require('three');
const here = path.dirname(new URL(import.meta.url).pathname), src = path.join(here, '../../04-haze-look');
const html = fs.readFileSync(path.join(src, 'index.html'), 'utf8'), D = JSON.parse(fs.readFileSync(path.join(src, 'data.json'), 'utf8'));
const cut = (a, b) => { const i = html.indexOf(a), j = html.indexOf(b, i); if (i < 0 || j < 0) throw new Error('marker missing: ' + a); return html.slice(i, j); };
const code = cut('let seed', '// ---------- renderer') + cut('const ID =', '// ---------- the one lighting pass') + cut('// ---------- geometry', '// ---------- presets')
  + '\nreturn {lamps: build(D), solids, obstacles, tailPts, windows, tails, TOD};';
const added = [], scene = {add: o => added.push(o)};
const R = new Function('THREE', 'D', 'scene', 'document', code)(THREE, D, scene, {getElementById: () => ({})});

const floats = [], arrays = {};
const put = (name, arr) => { arrays[name] = [floats.length, arr.length]; for (const v of arr) floats.push(v); return name; };
const cls = op => Math.round(op * 255 / 20);
const tailMeshes = new Map(R.tails.map(t => [t.m, t.list]));
const out = {meshes: [], inst: [], lines: []}; let n = 0;
for (const o of added) {
  const g = o.geometry.index ? o.geometry.toNonIndexed() : o.geometry, P = g.attributes.position.array, id = 'a' + n++;
  if (o.isInstancedMesh) {
    const M = [], C = [], lit = tailMeshes.get(o);
    for (let i = 0; i < o.count; i++) { const m = new THREE.Matrix4(); o.getMatrixAt(i, m); M.push(...m.elements);
      const c = new THREE.Color(); o.getColorAt(i, c); C.push(c.r, c.g, c.b, lit ? +!!lit[i][4] : 1); }
    out.inst.push({cls: lit ? 13 : cls(o.material.opacity), pos: put(id + 'p', P), mat: put(id + 'm', M), col: put(id + 'c', C)});
  } else if (o.isLineSegments) out.lines.push({cls: cls(o.material.opacity), pos: put(id + 'p', P)});
  else {
    const C = g.attributes.color.array, A = [];
    const isWin = cls(o.material.opacity) === 1;
    for (let v = 0; v < C.length / 3; v++) A.push(C[v * 3], C[v * 3 + 1], C[v * 3 + 2], isWin ? R.windows[Math.floor(v / 6)] : 1);  // window glass: alpha = per-window random, lit when < preset share
    out.meshes.push({cls: cls(o.material.opacity), pos: put(id + 'p', P), col: put(id + 'c', A)});
  }
}
let best = null;  // spawn, as in 04
for (const [c, pts] of D.r) if (c === 'tertiary') pts.forEach((p, i) => { const d = Math.hypot(p[0], p[1]); if (i < pts.length - 1 && (!best || d < best.d)) best = {d, p}; });
out.spawn = [best.p[0], best.p[1], R.TOD[0].sunAz * Math.PI / 180 + Math.PI - .3];
out.lamps = R.lamps.map(v => [v.x, v.y, v.z]); out.tails = R.tailPts.map(v => [v.x, v.y, v.z]);
out.solids = R.solids; out.obstacles = R.obstacles; out.arrays = arrays;
fs.writeFileSync(path.join(here, '../scene.json'), JSON.stringify(out));
fs.writeFileSync(path.join(here, '../scene.bin.gz'), zlib.gzipSync(Buffer.from(new Float32Array(floats).buffer), {level: 9}));
console.log('meshes', out.meshes.length, 'inst', out.inst.length, 'lamps', out.lamps.length, 'floats', floats.length);
