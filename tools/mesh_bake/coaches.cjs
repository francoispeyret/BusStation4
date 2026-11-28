const vintage = require('./vintage.cjs');
const excursion = require('./excursion.cjs');
const mistral = require('./mistral.cjs');
const bloc = require('./bloc.cjs');
const mue = require('./mue.cjs');
const {scrapKit, steelWheel} = require('./scrap_metal.cjs');

function coachKit(body, BusMesh) {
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

  function signboard(sign, z, y, text, pixel) {
    const width = (text.length * 4 - 1) * pixel + 0.14;
    panel(false, z, bevel(0, y, width, 5 * pixel + 0.07, 0.03), '#293c45');
    BusMesh.lettering(body, text, 0, y + 0.035 + 5 * pixel, z + sign * 0.008, pixel, '#ffdf91', -sign);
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

  return {pane, signboard, lamps, ...scrapKit(body, BusMesh),
    sidePanel: (plane, points, color) => panel(true, plane, points, color),
    endPanel: (plane, points, color) => panel(false, plane, points, color),
    beam: (a, b, radius, tip, color) => BusMesh.beam(body, a, b, radius, tip, color)};
}

function addCoaches(BusMesh, models, fleet) {
  // Les roues articulées de l'Alpin ont déjà un maillage orienté pour chaque côté.
  const sideWheels = fleet.find(model => model.id === 'alpin').wheels.filter(wheel => !wheel.front);
  for (const {build, buildTrailer, axles, wheelStyle, wheelRadius, wheelTrack, ...spec}
    of [...vintage, ...excursion, mistral, bloc, mue]) {
    const body = new BusMesh.Mesh();
    const kit = coachKit(body, BusMesh);
    build(body, kit);
    kit.lamps(spec.headlamp, true);
    if (buildTrailer) {
      const trailer = new BusMesh.Mesh();
      const rearKit = coachKit(trailer, BusMesh);
      buildTrailer(trailer, rearKit);
      rearKit.lamps(spec.taillamp, false);
      spec.trailer = spec.id + '-trailer';
      models[spec.trailer] = trailer;
    } else {
      kit.lamps(spec.taillamp, false);
    }
    models[spec.id] = body;
    const wheels = sideWheels.flatMap(source => {
      const side = Math.sign(source.x);
      let wheel = {...source, x: side * (spec.width / 2 - 0.016)};
      if (wheelStyle) {
        const key = spec.id + '-wheel-' + (side < 0 ? 'left' : 'right');
        models[key] = steelWheel(BusMesh, side, wheelRadius, wheelStyle === 'spoked');
        wheel = {key, x: side * wheelTrack, y: wheelRadius, radius: wheelRadius};
      }
      return axles.map(z => ({...wheel, z, front: z === axles.at(-1)}));
    });
    fleet.push({...spec, wheels});
  }
}

module.exports = {addCoaches};
