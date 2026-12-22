// Map tiles as glTF binaries. One mesh per group and material, named group__material, in the
// tile's own frame (the node carries the offset). Vertices hold POSITION (float), NORMAL
// (signed bytes, KHR_mesh_quantization), TEXCOORD_0 (float, metres) and _FEATURE_ID (float,
// one per vertex; vertices are split where features meet).

// Area-weighted vertex normals over shared indices, as three.js computes them.
export function vertexNormals(P, I) {
  const N = new Float32Array(P.length);
  for (let t = 0; t < I.length; t += 3) {
    const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3;
    const cx = P[c] - P[b], cy = P[c + 1] - P[b + 1], cz = P[c + 2] - P[b + 2], ax = P[a] - P[b], ay = P[a + 1] - P[b + 1], az = P[a + 2] - P[b + 2];
    const nx = cy * az - cz * ay, ny = cz * ax - cx * az, nz = cx * ay - cy * ax;
    for (const v of [a, b, c]) { N[v] += nx; N[v + 1] += ny; N[v + 2] += nz; }
  }
  for (let i = 0; i < N.length; i += 3) { const l = Math.hypot(N[i], N[i + 1], N[i + 2]) || 1; N[i] /= l; N[i + 1] /= l; N[i + 2] /= l; }
  return N;
}

// Splits meshes ([{ group, material, positions, uvs, indices, triFeature }]) into square tiles
// by triangle centre. Returns Map key "i_j" -> { i, j, parts: [{ group, material, pos, nrm, uv, feat, idx }] }.
export function tileMeshes(meshes, half, size) {
  const n = Math.max(1, Math.ceil((2 * half) / size)), tiles = new Map();
  for (const m of meshes) {
    const P = m.positions, I = m.indices, N = vertexNormals(P, I), F = m.triFeature, per = new Map();
    for (let t = 0; t < I.length; t += 3) {
      const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3;
      const clamp = v => Math.min(n - 1, Math.max(0, Math.floor((v + half) / size)));
      const k = clamp((P[a] + P[b] + P[c]) / 3) + '_' + clamp((P[a + 2] + P[b + 2] + P[c + 2]) / 3);
      let o = per.get(k);
      if (!o) per.set(k, o = { map: new Map(), v: [], f: [], idx: [] });
      const f = F ? F[t / 3] : 0;
      for (let q = 0; q < 3; q++) {
        const v = I[t + q], key = v * 65536 + f;
        let w = o.map.get(key);
        if (w === undefined) { o.map.set(key, w = o.v.length); o.v.push(v); o.f.push(f); }
        o.idx.push(w);
      }
    }
    for (const [k, o] of per) {
      let T = tiles.get(k);
      if (!T) { const [i, j] = k.split('_').map(Number); tiles.set(k, T = { i, j, parts: [] }); }
      const cnt = o.v.length, pos = new Float32Array(cnt * 3), nrm = new Int8Array(cnt * 4), uv = new Float32Array(cnt * 2);
      for (let w = 0; w < cnt; w++) {
        const v = o.v[w];
        for (let q = 0; q < 3; q++) { pos[w * 3 + q] = P[v * 3 + q]; nrm[w * 4 + q] = Math.round(N[v * 3 + q] * 127); }
        uv[w * 2] = m.uvs[v * 2]; uv[w * 2 + 1] = m.uvs[v * 2 + 1];
      }
      T.parts.push({ group: m.group, material: m.material, pos, nrm, uv, feat: Float32Array.from(o.f), idx: cnt < 65536 ? Uint16Array.from(o.idx) : Uint32Array.from(o.idx) });
    }
  }
  return tiles;
}

export function writeGLB(parts, extras = {}) {
  const views = [], accessors = [], meshes = [], nodes = [], materials = [], mat = new Map(), bufs = [];
  let at = 0;
  const box = [[Infinity, Infinity, Infinity], [-Infinity, -Infinity, -Infinity]];
  const add = (arr, type, comp, extra, target, stride) => {
    const b = new Uint8Array(arr.buffer, arr.byteOffset, arr.byteLength), pad = (4 - (b.length % 4)) % 4;
    views.push({ buffer: 0, byteOffset: at, byteLength: b.length, target, ...(stride ? { byteStride: stride } : {}) });
    bufs.push([at, b]); at += b.length + pad;
    accessors.push({ bufferView: views.length - 1, componentType: comp, type, ...extra });
    return accessors.length - 1;
  };
  for (const p of parts) {
    const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity], n = p.pos.length / 3;
    for (let i = 0; i < p.pos.length; i++) { const q = i % 3; if (p.pos[i] < lo[q]) lo[q] = p.pos[i]; if (p.pos[i] > hi[q]) hi[q] = p.pos[i]; }
    for (let q = 0; q < 3; q++) { box[0][q] = Math.min(box[0][q], lo[q]); box[1][q] = Math.max(box[1][q], hi[q]); }
    if (!mat.has(p.material)) { mat.set(p.material, materials.length); materials.push({ name: p.material }); }
    const attributes = {
      POSITION: add(p.pos, 'VEC3', 5126, { count: n, min: lo, max: hi }, 34962),
      NORMAL: add(p.nrm, 'VEC3', 5120, { count: n, normalized: true }, 34962, 4),
      TEXCOORD_0: add(p.uv, 'VEC2', 5126, { count: n }, 34962),
      _FEATURE_ID: add(p.feat, 'SCALAR', 5126, { count: n }, 34962),
    };
    const indices = add(p.idx, 'SCALAR', p.idx instanceof Uint16Array ? 5123 : 5125, { count: p.idx.length }, 34963);
    nodes.push({ mesh: meshes.length, name: `${p.group}__${p.material}` });
    meshes.push({ name: `${p.group}__${p.material}`, primitives: [{ attributes, indices, material: mat.get(p.material) }] });
  }
  const json = { asset: { version: '2.0', generator: 'felony-atlas bake-map', copyright: 'Map data (c) OpenStreetMap contributors, ODbL 1.0' },
    extensionsUsed: ['KHR_mesh_quantization'], extensionsRequired: ['KHR_mesh_quantization'], extras,
    scene: 0, scenes: [{ nodes: nodes.map((_, i) => i) }], nodes, meshes, materials, accessors, bufferViews: views, buffers: [{ byteLength: at }] };
  let J = JSON.stringify(json);         // ASCII only: names of groups and materials
  J += ' '.repeat((4 - (J.length % 4)) % 4);
  const glb = new Uint8Array(28 + J.length + at), v = new DataView(glb.buffer);
  [0x46546c67, 2, glb.length, J.length, 0x4e4f534a].forEach((x, i) => v.setUint32(i * 4, x, true));
  for (let i = 0; i < J.length; i++) glb[20 + i] = J.charCodeAt(i);
  v.setUint32(20 + J.length, at, true); v.setUint32(24 + J.length, 0x004e4942, true);
  for (const [o, b] of bufs) glb.set(b, 28 + J.length + o);
  return { glb, box };
}
