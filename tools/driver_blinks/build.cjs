// From the repository root, run node tools/driver_blinks/build.cjs [--media].
const fs = require('node:fs');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { once } = require('node:events');
const { pipeline } = require('node:stream/promises');
const assert = require('node:assert/strict');
const sharp = require('sharp');
const { renderer, W, H } = require('./render.cjs');
const { diff, multiplex } = require('./webp.cjs');
const animation = require('./animation.cjs');

const assets = path.resolve(__dirname, '../../assets/profiles');
const media = path.resolve(__dirname, '../../docs/media');
const raw = { width: W, height: H, channels: 3 };
const fps = 50;
const total = 420;
const width = 192,
  height = 80,
  columns = 10,
  rows = 16;

// Top left of the eye patch, start tick, closing, hold and opening in ticks.
// Indices match ui/driver_portrait.gd, from the turquoise cap to the purple monster.
const cues = [
  [93, 128, 14, 5, 4, 8],
  [456, 112, 45, 6, 4, 8],
  [815, 132, 76, 5, 4, 8],
  [1176, 117, 107, 6, 4, 9],
  [103, 491, 148, 5, 5, 9],
  [458, 473, 179, 5, 4, 8],
  [820, 498, 210, 5, 4, 8],
  [1185, 485, 241, 6, 4, 8],
  [102, 852, 282, 5, 4, 8],
  [452, 834, 313, 6, 4, 9],
  [815, 860, 344, 5, 4, 8],
  [1178, 842, 375, 6, 5, 9],
];

function* timeline() {
  const smooth = (x) => x * x * (3 - 2 * x);
  yield { at: 0, id: -1 };
  for (const [id, [left, top, start, close, hold, open]] of cues.entries()) {
    const end = start + close + hold + open;
    assert(end < (cues[id + 1]?.[2] ?? total), 'Overlapping blinks or missing final rest');
    for (let i = 1; i <= close; i++) yield { at: start + i, id, left, top, t: smooth(i / close) };
    for (let i = 1; i < open; i++) yield { at: end - open + i, id, left, top, t: 1 - smooth(i / open) };
    yield { at: end, id: -1 };
  }
}

async function movie(frames) {
  const cmd = process.env.FFMPEG || 'ffmpeg';
  // prettier-ignore
  const ff = spawn(
    cmd,
    [
      '-hide_banner', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24',
      '-s', W + 'x' + H, '-r', String(fps), '-i', 'pipe:0', '-an',
      '-vf', 'scale=in_range=full:out_range=tv:out_color_matrix=bt709:flags=bicubic+accurate_rnd',
      '-c:v', 'libx264', '-threads', '4', '-preset', 'medium', '-crf', '12',
      '-g', String(total + 5), '-pix_fmt', 'yuv420p', '-color_primaries', 'bt709',
      '-color_trc', 'bt709', '-colorspace', 'bt709', '-movflags', '+faststart',
      path.join(media, 'clignements.mp4'),
    ],
    { stdio: ['pipe', 'ignore', 'inherit'] },
  );
  const [[status]] = await Promise.all([once(ff, 'close'), pipeline(frames, ff.stdin)]);
  assert.equal(status, 0, 'FFmpeg export failed');
}

async function build(withMedia) {
  const sheet = sharp(path.join(assets, 'drivers.png')).removeAlpha();
  const base = await sheet.clone().raw().toBuffer();
  assert.equal(base.length, W * H * 3);
  const glasses = fs.readFileSync(path.join(__dirname, 'glasses.png'));
  const [left, top] = cues[4];
  const open = await sheet
    .composite([{ input: glasses, left, top }])
    .removeAlpha()
    .raw()
    .toBuffer();
  const draw = renderer(open, base);
  const keys = Array.from(timeline());
  const frames = [],
    positions = [[0, 'Vector2(0, 0)']],
    pages = [];
  // The empty tile resets a blink. Tile 1 opens the eyes behind the red glasses.
  const tiles = [{ input: glasses, left: width, top: 0 }];
  let previous = null;
  async function* render() {
    for (const [index, key] of keys.entries()) {
      const { id, at, left, top, t } = key;
      const frame = id < 0 ? open : draw(id, t);
      const time = at / fps;
      const duration = (keys[index + 1]?.at ?? total) - at;
      if (id < 0) frames.push([time, 0]);
      else {
        const bounds = diff(open, frame);
        assert(
          bounds &&
            bounds.left >= left &&
            bounds.top >= top &&
            bounds.left + bounds.width <= left + width &&
            bounds.top + bounds.height <= top + height,
          'Eye patch out of bounds for portrait ' + id,
        );
        const position = 'Vector2(' + left + ', ' + top + ')';
        if (positions.at(-1)[1] !== position) positions.push([time, position]);
        const input = await sharp(frame, { raw }).extract({ left, top, width, height }).png().toBuffer();
        const tile = tiles.length + 1;
        assert(tile < columns * rows, 'Not enough space in the atlas');
        tiles.push({ input, left: (tile % columns) * width, top: Math.floor(tile / columns) * height });
        frames.push([time, tile]);
      }
      if (withMedia) {
        const rect = previous ? diff(previous, frame) : { left: 0, top: 0, width: W, height: H };
        const wp = await sharp(frame, { raw }).extract(rect).webp({ lossless: true, effort: 4 }).toBuffer();
        pages.push({ rect, wp, delay: (duration * 1000) / fps });
        for (let i = 0; i < duration; i++) yield frame;
        previous = frame;
      }
    }
  }
  if (withMedia) {
    await movie(render());
    fs.writeFileSync(path.join(media, 'clignements.webp'), multiplex(pages));
  } else {
    // Without media the generator builds every tile without yielding any video frames.
    await render().next();
  }
  await sharp({
    create: { width: width * columns, height: height * rows, channels: 4, background: '#00000000' },
  })
    .composite(tiles)
    .png({ compressionLevel: 9 })
    .toFile(path.join(assets, 'eyelids.png'));
  fs.writeFileSync(path.join(assets, 'driver_blinks.tres'), animation(positions, frames, total, fps));
  console.log(cues.length + ' portraits, ' + frames.length + ' keys, ' + total / fps + ' s');
}
build(process.argv.includes('--media')).catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
