const rig = require('./points.cjs');
const W = 1448,
  H = 1086,
  clamp = (x) => Math.max(0, Math.min(x, 1)),
  mix = (a, b, t) => a + (b - a) * t,
  sq = (x) => x * x;
function smooth(x) {
  x = clamp(x);
  return x * x * (3 - 2 * x);
}
const ease = (a, b, t) => smooth((t - a) / (b - a));
// Piecewise cubic interpolation through the upper or lower contour.
function spline(p, x, axis) {
  let n = p.length - 1,
    i = 0;
  if (x <= p[0][0]) return p[0][axis];
  if (x >= p[n][0]) return p[n][axis];
  while (i < n - 1 && x > p[i + 1][0]) i++;
  let a = p[i],
    b = p[i + 1],
    h = b[0] - a[0],
    t = (x - a[0]) / h;
  function slope(k) {
    let A = p[Math.max(0, k - 1)],
      B = p[k],
      C = p[Math.min(n, k + 1)];
    if (k > 0 && k < n && (B[axis] - A[axis]) * (C[axis] - B[axis]) <= 0) return 0;
    return (C[axis] - A[axis]) / (C[0] - A[0]);
  }
  return mix(a[axis], b[axis], smooth(t)) + t * (1 - t) * h * ((1 - t) * slope(i) - t * slope(i + 1));
}
function makeEye(eye, idx, side, open, base) {
  let { p, shut, w, tail, ink = [19, 8, 4] } = eye;
  let [x0, y0, x1, y1, bow] = shut;
  let left = p[0][0],
    right = p[p.length - 1][0],
    span = right - left;
  const L = Math.floor(left) - 18,
    R = Math.ceil(right) + 18,
    T = Math.floor(Math.min(...p.map((a) => a[1]))) - 10,
    B = Math.ceil(Math.max(...p.map((a) => a[2]))) + 10;
  const rw = R - L,
    rh = B - T,
    dim = rw * rh,
    mask = new Float32Array(dim),
    col = new Float32Array(dim * 3),
    region = [];
  function openAt(x) {
    let v = clamp((x - left) / span);
    return spline(p, x, 1) + w * 0.45 * (0.66 + 0.34 * Math.sin(v * Math.PI));
  }
  function shutAt(x) {
    let u = clamp((x - x0) / (x1 - x0));
    return mix(y0, y1, u) + 4 * u * (1 - u) * bow;
  }
  function edge(x, t) {
    if (tail && (side ? x > right : x < left)) {
      let d = side ? right : left;
      let v = Math.abs(x - d) / Math.abs(tail[0]);
      return mix(openAt(d), shutAt(d), t) + mix(tail[1] - openAt(d), -tail[2], t) * v * (0.55 + 0.45 * v);
    }
    return mix(openAt(x), shutAt(x), t);
  }
  function softEdge(x, t) {
    let h = tail ? 2.45 : 1.55;
    return (
      edge(x, t) * 0.35 +
      0.24 * (edge(x - h * 0.5, t) + edge(x + h * 0.5, t)) +
      0.085 * (edge(x - h, t) + edge(x + h, t))
    );
  }
  // Cover the tips of individual lashes beyond the traced eye contours.
  const footprint = [];
  if (idx === 0 && side === 1) footprint.push([249, 162, 165, 3.8]);
  if (idx === 8 && side === 0) footprint.push([137, 902, 905, 3.4], [143.5, 896, 903, 3.1]);
  if (idx === 8 && side === 1) footprint.push([255, 868, 871, 3.2]);
  if (idx === 10 && side === 1) footprint.push([976, 889, 891, 3.2]);
  for (let x = left; x < right + 0.125; x += 0.25) {
    let a = spline(p, x, 1),
      b = spline(p, x, 2);
    footprint.push([x, a, b, idx === 3 ? 2.45 : 2.55]);
  }
  if (tail) {
    let sign = Math.sign(tail[0]),
      end = sign > 0 ? right : left;
    let [len, ty] = tail;
    for (let i = 0; i < Math.abs(len) + 6; i += 0.25) {
      let x = end + len - sign * i;
      let y = mix(ty, openAt(end), smooth(i / Math.abs(len)));
      let wing = Math.min(1, i / Math.abs(len)) * (idx === 8 && side === 1 ? 2.4 : 4.2);
      footprint.push([x, y - wing, y + wing, 2.4]);
    }
  }
  for (let y = T, k = 0; y < B; y++)
    for (let x = L; x < R; x++, k++) {
      const i = 3 * (W * y + x);
      let alpha = 0;
      for (let [X, a, b, r] of footprint) {
        let dx = x + 0.5 - X;
        if (Math.abs(dx) > r + 1) continue;
        let d = Math.hypot(dx, Math.max(a - y - 0.5, y + 0.5 - b, 0));
        alpha = Math.max(alpha, smooth((r + 0.75 - d) / 1.6));
        if (alpha >= 1) break;
      }
      mask[k] = alpha;
      for (let c = 0; c < 3; c++) col[3 * k + c] = open[i + c];
      if (alpha > 0) region.push(k);
    }
  // Diffuse the surrounding skin tones onto a 2D eyelid surface.
  let pitch = 3 * rw;
  for (let iteration = 0; iteration < 110; iteration++) {
    for (let k of region)
      for (let c = 0; c < 3; c++) {
        let i = 3 * k + c;
        col[i] += 1.77 * (0.25 * (col[i - 3] + col[i + 3] + col[i - pitch] + col[i + pitch]) - col[i]);
      }
  }
  const height = Math.max(...p.map((a) => a[2] - a[1]));
  function render(frame, t) {
    if (t <= 0) return;
    const amt = ease(0, 0.15, t);
    const shift = idx === 4 ? ease(0.7, 1, t) : 0;
    for (let ix = L; ix < R; ix++) {
      let x = ix + 0.5,
        u = clamp((x - left) / span);
      let across = side ? u : 1 - u;
      let s = Math.max(0, Math.sin(Math.PI * u)),
        z = Math.pow(s, 0.58);
      let a = spline(p, x, 1),
        b = spline(p, x, 2);
      // The upper lid sweeps down while the lower lid rises slightly.
      let top = softEdge(x, t);
      let bottom = Math.max(top, mix(b - 0.15, shutAt(x), t * (0.76 + 0.24 * t)));
      let distance = Math.min(x - left, right - x);
      let thin = w * (0.12 + 0.92 * Math.pow(s, 0.6)) * (0.87 + 0.23 * across);
      if (tail)
        thin =
          w *
          Math.min(1.07, 0.08 + 0.93 * Math.pow(s, 0.72) + 0.66 * Math.pow(across, 4)) *
          (0.85 + 0.22 * across);
      let slope = softEdge(x + 0.5, t) - softEdge(x - 0.5, t),
        normal = Math.hypot(1, slope);
      let width = thin * (1 + 0.05 * (1 - t)) * Math.min(normal, 1.48);
      if (tail && (side ? x > right : x < left)) {
        let len = Math.abs(tail[0]),
          v = clamp(-distance / len);
        width *= 1 - Math.pow(v, 1.13);
        bottom = top;
      } else if (distance < 0) width = 0;
      let opening = ease(0.1, 2.4, distance) * ease(0.1, 1.8, bottom - top - width * 0.4);
      let inner = clamp((x - x0) / (x1 - x0));
      let curved = Math.max(0, 4 * inner * (1 - inner));
      for (let iy = T; iy < B; iy++) {
        let y = iy + 0.5,
          k = (iy - T) * rw + ix - L,
          i = (iy * W + ix) * 3;
        let delta = y - top,
          alpha = mask[k];
        if (alpha < 0.001 && Math.abs(delta) > width + 2 && !shift) continue;
        let keep = opening * ease(-0.4, 0.75, delta) * ease(-0.7, 0.5, bottom - y);
        let lid = alpha * (1 - keep) * amt;
        let line =
          width > 0
            ? Math.min(1, width * 1.16) *
              ease(0.75, -0.75, (Math.abs(delta) - width * 0.5) / Math.min(normal, 1.6)) *
              amt
            : 0;
        if (!lid && !line && !shift) continue;
        // Model the lid, lash shadow and reflected light in local coordinates.
        let rel = (y - a) / Math.max(6, b - a),
          dome = ease(-0.11, 0.16, rel) * ease(1.08, 0.75, rel) * curved;
        let light = Math.exp(-sq((rel - 0.365) / 0.31) - sq((u - 0.59) / 0.45));
        let grad = 0.012 + 0.067 * light - 0.08 * sq(2 * u - 1) - 0.047 * rel;
        let spec = 13 * light + 0.9;
        let facet = rel > 0.65 - 0.38 * u ? 1.2 : -1.6;
        let cast =
          ease(-0.45, 0.75, delta - 0.35 * width) *
          Math.exp(-sq((delta - 0.53 * width) / (1 + 0.055 * height))) *
          z;
        let rim = Math.exp(-sq((delta + 0.58 * width + 1) / 1.22)) * z;
        let tuck = Math.exp(-sq((delta + width * 0.62) / 1.18)) * z;
        let occlusion = cast * (0.23 + 0.065 * (1 - t)) + 0.093 * tuck;
        let edgeShadow = 1 - 0.16 * cast * amt;
        for (let c = 0; c < 3; c++) {
          let skin = col[k * 3 + c];
          skin += dome * (grad * skin + (spec + facet) * [1.0, 0.73, 0.6][c]);
          skin += rim * [8, 6, 3][c];
          skin *= 1 - occlusion;
          let v = mix(open[i + c] * edgeShadow, skin, lid);
          const lash = ink[c] + (1 - u) * [4, 2, 1][c] + clamp(-delta / 3) * [5, 3, 2][c];
          v = mix(v, lash, line);
          if (shift) v = mix(v, base[i + c], shift);
          frame[i + c] = Math.min(255, Math.max(0, Math.round(v)));
        }
      }
    }
  }
  return render;
}

function renderer(open, base) {
  const eyes = rig.map((pair, id) => pair.map((eye, side) => makeEye(eye, id, side, open, base)));
  return (id, closure) => {
    const dest = Buffer.from(open);
    for (const paint of eyes[id]) paint(dest, closure);
    return dest;
  };
}
module.exports = { renderer, W, H };
