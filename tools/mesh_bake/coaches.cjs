const vintage = require('./vintage.cjs');
const excursion = require('./excursion.cjs');
const mistral = require('./mistral.cjs');
const bloc = require('./bloc.cjs');
const mue = require('./mue.cjs');
const fantasy = require('./fantasy.cjs');
const neon = require('./neon.cjs');
const dragster = require('./dragster.cjs');
const service = require('./service.cjs');
const {scrapKit, steelWheel} = require('./scrap_metal.cjs');

function coachKit(body, BusMesh) {
  const metal = scrapKit(body, BusMesh);
  const exhausts = [];

  function panel(side, plane, points, color) {
    const vertices = points.map(([u, y]) => side ? [plane, y, u] : [u, y, plane]);
    for (let i = 1; i < vertices.length - 1; i++) {
      body.tri(vertices[0], vertices[i], vertices[i + 1], color);
    }
  }

  function bevel(u, y, width, height, cut) {
    const left = u - width / 2, right = u + width / 2, top = y + height;
    return [[left + cut, y], [right - cut, y], [right, y + cut], [right, top - cut],
      [right - cut, top], [left + cut, top], [left, top - cut], [left, y + cut]];
  }

  function pane(side, plane, u, bottom, width, height, glass) {
    const out = Math.sign(plane);
    const cut = Math.min(0.075, width * 0.1, height * 0.1);
    panel(side, plane, bevel(u, bottom, width, height, cut), '#2b4149');
    panel(side, plane + out * 0.008,
      bevel(u, bottom + 0.035, width - 0.07, height - 0.07, cut * 0.7), glass);
    const top = bottom + height - 0.09;
    const r = width * 0.5 - 0.065;
    panel(side, plane + out * 0.014, [[u - r, top], [u + r, top], [u + r - 0.06, top - 0.055],
      [u - r + 0.06, top - 0.055]], '#a1cbce');
  }

  function endLetters(z, x, y, text, pixel, color) {
    BusMesh.lettering(body, text, x, y, z, pixel, color, -Math.sign(z));
  }

  function sideLetters(x, z, y, text, pixel, color) {
    const start = body.data.length;
    BusMesh.lettering(body, text, 0, y, 0, pixel, color);
    for (let i = start; i < body.data.length; i += 6) {
      body.data[i + 2] = z + Math.sign(x) * body.data[i];
      body.data[i] = x;
    }
  }

  function signboard(sign, z, y, text, pixel) {
    const width = (text.length * 4 - 1) * pixel + 0.14;
    panel(false, z, bevel(0, y, width, 5 * pixel + 0.07, 0.03), '#293c45');
    endLetters(z + sign * 0.008, 0, y + 0.035 + 5 * pixel, text, pixel, '#ffdf91');
  }

  function lamps([x, y, z], front) {
    const width = front ? 0.27 : 0.18;
    const height = front ? 0.14 : 0.17;
    for (const side of [-1, 1]) {
      panel(false, z - Math.sign(z) * 0.008,
        bevel(side * x, y - height / 2 - 0.025, width + 0.05, height + 0.05, 0.04), '#3a4348');
      const start = body.data.length;
      panel(false, z, bevel(side * x, y - height / 2, width, height, 0.035), front ? '#fff2be' : '#fb7055');
      // Le convertisseur reconnaît les deux matériaux émissifs dans le canal rouge.
      for (let i = start + 3; i < body.data.length; i += 6) body.data[i] += front ? 2 : 4;
    }
  }

  function exhaust(start, end, radius, metalColor, lipColor) {
    metal.exhaust(start, end, radius, metalColor, lipColor);
    const direction = end.map((value, i) => value - start[i]);
    const length = Math.hypot(...direction);
    exhausts.push({outlet: end, direction: direction.map(value => value / length)});
  }

  function glow(draw) {
    const start = body.data.length;
    draw();
    for (let i = start + 3; i < body.data.length; i += 6) body.data[i] += 8;
  }

  return {pane, signboard, endLetters, sideLetters, lamps, glow, ...metal, exhaust, exhausts,
    sidePanel: (plane, points, color) => panel(true, plane, points, color),
    endPanel: (plane, points, color) => panel(false, plane, points, color),
    beam: (a, b, radius, tip, color) => BusMesh.beam(body, a, b, radius, tip, color)};
}

function addCoaches(BusMesh, models, fleet) {
  // Les roues articulées de l'Alpin ont déjà un maillage orienté pour chaque côté.
  const sideWheels = fleet.find(model => model.id === 'alpin').wheels.filter(wheel => !wheel.front);
  for (const {build, buildTrailer, buildWheel, axles, wheelStyle, wheelRadius, wheelTrack, ...spec}
    of [...vintage, ...excursion, mistral, bloc, mue, ...fantasy, neon, dragster, ...service]) {
    const body = new BusMesh.Mesh();
    const kit = coachKit(body, BusMesh);
    build(body, kit);
    kit.lamps(spec.headlamp, true);
    let exhausts = kit.exhausts;
    if (buildTrailer) {
      const trailer = new BusMesh.Mesh();
      const rearKit = coachKit(trailer, BusMesh);
      buildTrailer(trailer, rearKit);
      rearKit.lamps(spec.taillamp, false);
      exhausts = rearKit.exhausts;
      spec.trailer = spec.id + '-trailer';
      models[spec.trailer] = trailer;
    } else {
      kit.lamps(spec.taillamp, false);
    }
    if (exhausts.length) spec.exhausts = exhausts;
    models[spec.id] = body;
    const wheels = sideWheels.flatMap(source => {
      const side = Math.sign(source.x);
      let wheel = {...source, x: side * (spec.width / 2 - 0.016)};
      if (wheelStyle) {
        const key = spec.id + '-wheel-' + (side < 0 ? 'left' : 'right');
        models[key] = steelWheel(BusMesh, side, wheelRadius, wheelStyle === 'spoked');
        wheel = {key, x: side * wheelTrack, y: wheelRadius, radius: wheelRadius};
      }
      return axles.map(z => {
        const front = z === axles.at(-1);
        if (!buildWheel) return {...wheel, z, front};
        const {mesh, track, radius} = buildWheel(BusMesh, side, front);
        const key = spec.id + (front ? '-front' : '-rear') + '-wheel-' + (side < 0 ? 'left' : 'right');
        models[key] = mesh;
        return {key, x: side * track, y: radius, z, radius, front};
      });
    });
    fleet.push({...spec, wheels});
  }
}

module.exports = {addCoaches};
