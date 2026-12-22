// Runs in the browser page of bake-map.mjs: the minimap and the traffic track mask as PNGs.
// The minimap follows buildMinimap in web/src/play/main.js, the tracks buildTracks in viewer.js.
window.drawMinimap = ({ half, n, block, areas, paths, walks, stairs, districts }) => {
  const S = Math.min(2048, Math.ceil(half * 2 * 1.6)), k = S / (2 * half);
  const cv = document.createElement('canvas');
  cv.width = cv.height = S;
  const ctx = cv.getContext('2d');
  ctx.fillStyle = '#26302a'; ctx.fillRect(0, 0, S, S);
  const X = x => (x + half) * k, Y = y => (half - y) * k;
  for (const { colour, tri } of areas) {
    ctx.fillStyle = colour;
    for (let t0 = 0; t0 < tri.length; t0 += 6 * 2048) {
      ctx.beginPath();
      for (let t = t0; t < Math.min(tri.length, t0 + 6 * 2048); t += 6) {
        ctx.moveTo(X(tri[t]), Y(tri[t + 1])); ctx.lineTo(X(tri[t + 2]), Y(tri[t + 3])); ctx.lineTo(X(tri[t + 4]), Y(tri[t + 5]));
      }
      ctx.fill();
    }
  }
  // Buildings from the blocking grid ('1' cells, south row first).
  const tmp = document.createElement('canvas');
  tmp.width = tmp.height = n;
  const tc = tmp.getContext('2d'), img = tc.createImageData(n, n);
  for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) if (block.charCodeAt(j * n + i) === 49) img.data.set([92, 92, 98, 255], ((n - 1 - j) * n + i) * 4);
  tc.putImageData(img, 0, 0);
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(tmp, 0, 0, S, S);
  const stroke = (list, step) => {
    for (const P of list) { ctx.beginPath(); for (let i = 0; i < P.length; i += step) (i ? ctx.lineTo : ctx.moveTo).call(ctx, X(P[i]), Y(P[i + 1])); ctx.stroke(); }
  };
  ctx.lineCap = 'round'; ctx.lineJoin = 'round';
  ctx.strokeStyle = '#7d858d'; ctx.lineWidth = Math.max(1, 1.4 * k); stroke(walks, 3);
  ctx.strokeStyle = '#cfd3d6'; ctx.lineWidth = Math.max(2, 3.6 * k); stroke(paths, 3);
  ctx.strokeStyle = '#d2b04c'; ctx.lineWidth = Math.max(2, 1.6 * k); stroke(stairs, 2);
  if (districts) {
    ctx.setLineDash([6, 5]);
    for (const L of districts.lines) {
      const coarse = districts.regions[L.id].level < 9;
      ctx.strokeStyle = coarse ? 'rgba(255,210,58,0.8)' : 'rgba(255,79,216,0.7)'; ctx.lineWidth = coarse ? 3 : 2;
      stroke([L.pts], 3);
    }
    ctx.setLineDash([]);
    ctx.font = `700 ${Math.round(18 * Math.max(1, k))}px Arial, sans-serif`; ctx.textAlign = 'center'; ctx.lineWidth = 4;
    for (const r of districts.regions) {
      if (!r.cells) continue;
      ctx.strokeStyle = 'rgba(0,0,0,0.7)'; ctx.strokeText(r.name.toUpperCase(), X(r.label.x), Y(r.label.y));
      ctx.fillStyle = '#f0e6f0'; ctx.fillText(r.name.toUpperCase(), X(r.label.x), Y(r.label.y));
    }
  }
  return cv.toDataURL('image/png');
};
window.drawTracks = ({ half, lanes, walks }) => {
  const S = 2048, k = S / (2 * half);
  const c = document.createElement('canvas');
  c.width = c.height = S;
  const g = c.getContext('2d');
  g.fillStyle = '#000'; g.fillRect(0, 0, S, S);
  g.lineCap = 'round'; g.lineJoin = 'round';
  const draw = (list, style, w) => {
    g.strokeStyle = style; g.lineWidth = w;
    for (const q of list) {
      g.beginPath();
      for (let i = 0; i < q.length; i += 3) { const x = (q[i] + half) * k, y = (half - q[i + 1]) * k; if (i) g.lineTo(x, y); else g.moveTo(x, y); }
      g.stroke();
    }
  };
  g.globalCompositeOperation = 'lighter';
  draw(lanes, 'rgba(255,0,0,0.95)', Math.max(1.5, 2.5 * k));
  draw(walks, 'rgba(0,255,0,0.8)', Math.max(1.2, 1.3 * k));
  g.globalCompositeOperation = 'source-over';
  if (k > 1.5) draw(lanes, 'rgba(0,0,0,0.4)', 0.6 * k);
  return c.toDataURL('image/png');
};
