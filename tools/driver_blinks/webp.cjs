// WebP lossless. The first page is complete. Subsequent pages replace only the
// changed rectangle. ANMF stores offsets in multiples of two pixels.
const { W, H } = require('./render.cjs');
function diff(a, b) {
  let x0 = W,
    y0 = H,
    x1 = 0,
    y1 = 0;
  const row = 3 * W;
  if (a.equals(b)) return null;
  for (let y = 0; y < H; y++) {
    let i = y * row;
    if (a.compare(b, i, i + row, i, i + row) === 0) continue;
    let j = 0,
      k = row - 1;
    while (a[i + j] === b[i + j]) j++;
    while (a[i + k] === b[i + k]) k--;
    x0 = Math.min(x0, Math.floor(j / 3));
    x1 = Math.max(x1, Math.floor(k / 3) + 1);
    y0 = Math.min(y0, y);
    y1 = y + 1;
  }
  if (x1 === 0) return null;
  let left = x0 & ~1,
    top = y0 & ~1;
  return { left, top, width: x1 - left, height: y1 - top };
}
const le = (v, n) => {
  let b = Buffer.alloc(n);
  b.writeUIntLE(v, 0, n);
  return b;
};
const c24 = (v) => le(v, 3);
function chunk(tag, data) {
  return Buffer.concat([Buffer.from(tag, 'ascii'), le(data.length, 4), data, Buffer.alloc(data.length % 2)]);
}
function multiplex(pages) {
  const blocks = [
    Buffer.from('WEBP'),
    chunk('VP8X', Buffer.concat([le(2, 4), c24(W - 1), c24(H - 1)])),
    chunk('ANIM', Buffer.alloc(6)),
  ];
  for (let {
    rect: { left, top, width, height },
    delay,
    wp,
  } of pages) {
    if (wp.toString('ascii', 12, 16) !== 'VP8L') throw Error('WebP lossless expected!');
    const hd = Buffer.concat([
      c24(left / 2),
      c24(top / 2),
      c24(width - 1),
      c24(height - 1),
      c24(delay),
      le(2, 1),
    ]);
    blocks.push(chunk('ANMF', Buffer.concat([hd, wp.subarray(12)])));
  }
  return chunk('RIFF', Buffer.concat(blocks));
}
module.exports = { diff, multiplex };
