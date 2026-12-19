const {coachBody, shapes, wheel: miniatureWheel} = require('./miniatures.cjs');
const vintage = require('./vintage.cjs');
const excursion = require('./excursion.cjs');
const mistral = require('./mistral.cjs');
const bloc = require('./bloc.cjs');
const mue = require('./mue.cjs');
const fantasy = require('./fantasy.cjs');
const neon = require('./neon.cjs');
const dragster = require('./dragster.cjs');
const service = require('./service.cjs');
const {steelExhaust, steelWheel} = require('./scrap_metal.cjs');

function coachKit(body, BusMesh) {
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

  function disc(side, plane, u, y, rx, ry, color, count = 12) {
    panel(side, plane, Array.from({length: count}, (_, i) => {
      const a = 2*Math.PI*(i+.5)/count;
      return [u + rx*Math.cos(a), y + ry*Math.sin(a)];
    }), color);
  }

  function pane(side, plane, u, bottom, width, height, glass) {
    const out = Math.sign(plane);
    const cut = Math.min(.17, width*.21, height*.24);
    const draw = (depth, points, color) => panel(side, plane + out*depth, points, color);
    draw(0, bevel(u,bottom,width,height,cut), '#1f2942');
    body.glazing(0, () => draw(.007, bevel(u,bottom+.056,width-.094,height-.10,cut*.76), glass));
    // Reflet du ciel à deux tons et éclat décalé dans le coin de la baie.
    const left = u-width/2+.065, right = u+width/2-.065;
    const top = bottom+height-.064, r = cut*.69;
    body.glazing(1, () => draw(.011, [[left,top-r], [left+r,top], [right-r,top], [right,top-r],
      [right,top-height*.31], [left,top-height*.46]], '#70bfd4'));
    if (width > .49) {
      body.glazing(2, () => draw(.014, [[left+r*.45,top-r*.77], [left+r,top-.012],
        [left+width*.46,top-.012], [left+width*.41,top-r*.77]], '#c6f4ee'));
    }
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
    const width = (text.length * 4 - 1) * pixel + .20;
    const height = 5*pixel + .10;
    panel(false, z, bevel(0, y, width, height, .072), '#ffda89');
    panel(false, z+sign*.007, bevel(0, y+.021, width-.042, height-.042, .055), '#22263e');
    endLetters(z+sign*.014, 0, y+.05+5*pixel, text, pixel, '#ffed96');
  }

  function lamps([x, y, z], front) {
    const r = front ? .204 : .157, out = Math.sign(z);
    for (const side of [-1, 1]) {
      // Un cerclage sculpté entoure le verre émissif. Son embase rentre
      // dans l'arrondi du nez pour rester solidaire de la carrosserie.
      const ring = (d, radius) => Array.from({length: 12}, (_, i) => {
        const a = (i+.5)*Math.PI/6;
        return [side*x+radius*Math.cos(a), y+radius*Math.sin(a), z+out*d];
      });
      let last = ring(-.15, r*.82);
      for (const [d, size, color] of [[.009,1,'#333047'], [.048,.83,'#fff2cb'],
        [.050,.74,'#fff2cb'], [.058,.64,front ? '#ffa344' : '#992541']]) {
        const loop = ring(d, r*size);
        for (let i = 0; i < loop.length; i++) {
          const j = (i+1) % loop.length;
          body.quad(last[i],last[j],loop[j],loop[i],color);
        }
        last = loop;
      }
      const start = body.data.length;
      disc(false,z+out*.058,side*x,y,r*.64,r*.64,front ? '#ffe176' : '#ff474b');
      disc(false,z+out*.064,side*x-r*.20,y+r*.24,r*.23,r*.16,front ? '#fffdea' : '#ffbc87',8);
      for (let i = start+3; i < body.data.length; i += 6) body.data[i] += front ? 2 : 4;
    }
  }

  function exhaust(start, end, radius, metalColor, lipColor) {
    steelExhaust(body, start, end, radius, metalColor, lipColor);
    const direction = end.map((value, i) => value - start[i]);
    const length = Math.hypot(...direction);
    exhausts.push({outlet: end, direction: direction.map(value => value / length)});
  }

  function glow(draw) {
    const start = body.data.length;
    draw();
    for (let i = start + 3; i < body.data.length; i += 6) body.data[i] += 8;
  }

  return {...shapes(body), disc, pane, signboard, endLetters, sideLetters, lamps, glow, exhaust, exhausts,
    sidePanel: (plane, points, color) => panel(true, plane, points, color),
    endPanel: (plane, points, color) => panel(false, plane, points, color),
    beam: (a, b, radius, tip, color) => BusMesh.beam(body, a, b, radius, tip, color)};
}

function addCoaches(BusMesh, models, fleet) {
  const accents = {
    belvedere: '#11bba7', lilas: '#d95685', bivouac: '#ff9046', solaire: '#13bdae',
    mistral: '#ff5356', dragon: '#0db191', licorne: '#ff78ae', neon: '#e64bc4',
    militaire: '#829353', crs: '#4666ce', pompier: '#ff5c3e'
  };
  // L’Alpin fournit la hauteur d’axe et le rayon des roues standard.
  const sideWheels = fleet.find(model => model.id === 'alpin').wheels.filter(wheel => !wheel.front);
  for (const {build, buildTrailer, buildWheel, axles, wheelStyle, wheelRadius, wheelTrack, ...spec}
    of [...vintage, ...excursion, mistral, bloc, mue, ...fantasy, neon, dragster, ...service]) {
    const body = coachBody(BusMesh);
    const kit = coachKit(body, BusMesh);
    // Les pièces restent dans le repère de la caisse pour les vues statiques.
    function joint(name, pivot, draw) {
      const key = spec.id + '-' + name;
      const part = coachBody(BusMesh);
      draw(part, coachKit(part, BusMesh));
      models[key] = part;
      (spec.joints ??= {})[name] = {key, pivot};
    }
    build(body, kit, joint);
    kit.lamps(spec.headlamp, true);
    let exhausts = kit.exhausts;
    if (buildTrailer) {
      const trailer = coachBody(BusMesh);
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
      const key = spec.id + '-wheel-' + (side < 0 ? 'left' : 'right');
      let wheel = {...source, key, x: side * (spec.width / 2 - 0.016)};
      if (!wheelStyle && !buildWheel) {
        models[wheel.key] = miniatureWheel(BusMesh, side, wheel.radius, accents[spec.id]);
      }
      if (wheelStyle) {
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

module.exports = {addCoaches, coachKit};
