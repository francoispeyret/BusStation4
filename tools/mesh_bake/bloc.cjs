const axles = [-1.50, 1.53];
const wheelRadius = .49;
const yellow = '#bc862b', ochre = '#986925', rust = '#823e27';
const iron = '#504a40', steel = '#a5a399', edge = '#d3bd90';

// Les éclats ont un liseré d'oxyde, un cœur de tôle nue et de petites îles de peinture.
// Le même contour irrégulier sert aux deux couches afin qu'elles s'emboîtent.
function corrosion(body, point, u, v, width, height, seed) {
  let state = seed >>> 0;
  function noise() {
    state = (Math.imul(1664525, state) + 1013904223) >>> 0;
    return state / 4294967296;
  }
  const phase = noise() * Math.PI;
  const outline = Array.from({length: 15}, (_, i) => {
    const angle = phase + i * 2 * Math.PI / 15;
    const r = .54 + noise() * .46;
    return [Math.cos(angle) * r * width, Math.sin(angle) * r * height];
  });
  for (const [scale, lift, color] of [[1,.003,'#78391e'], [.72,.006,'#503c30']]) {
    const center = point(u, v, lift);
    for (let i = 0; i < outline.length; i++) {
      const [x,y] = outline[i], [nx,ny] = outline[(i + 1) % outline.length];
      body.tri(center, point(u + x*scale, v + y*scale, lift),
        point(u + nx*scale, v + ny*scale, lift), color);
    }
  }
  for (let i = 0; i < 4; i++) {
    const [x,y] = outline[i * 3];
    const a = u + x * 1.18, b = v + y * 1.18;
    body.tri(point(a, b, .005), point(a + .12*width, b + .06*height, .005),
      point(a - .09*width, b + .19*height, .005), rust);
  }
}

function wheelArch(body, side, axleZ) {
  const outerX = side * 1.30;
  const point = (angle, radius, x) => [
    x, wheelRadius + radius * Math.sin(angle), axleZ + radius * Math.cos(angle)
  ];
  for (let facet = 0; facet < 6; facet++) {
    const a = facet * Math.PI / 6, b = (facet + 1) * Math.PI / 6;
    body.quad(point(a, .53, outerX), point(a, .64, outerX),
      point(b, .64, outerX), point(b, .53, outerX), facet % 3 === 1 ? rust : '#837c69');
    body.quad(point(a, .64, outerX), point(a, .64, side * 1.02),
      point(b, .64, side * 1.02), point(b, .64, outerX), iron);
  }
}

// Une tôle de récupération, avec un éclat de peinture et deux rivets aux coins opposés.
function sidePlate(body, sidePanel, side, start, end, base, top, color, seed) {
  const at = side * 1.165, cut = .055;
  sidePanel(at, [[start, base + cut], [start + cut, base], [end, base + .025],
    [end, top - cut], [end - cut, top], [start, top - .02]], color);
  const face = (z, y, lift) => [at + side * lift, y, z];
  const width = end - start;
  const patch = seed % 2 ? .35 : .68;
  corrosion(body, face, start + patch*width, base+.17, width*.33, .147, seed);
  if (width > .60)
    corrosion(body, face, start + (1-patch)*width, top-.09, width*.18, .078, seed+9);
  const rivet = end - .075;
  sidePanel(at + side * .01, [[rivet-.027,top-.084],[rivet+.03,top-.078],
    [rivet+.015,top-.16],[rivet+.004,top-.29],[rivet-.013,top-.22]], rust);
  for (const [z, y] of [[start + .065, base + .07], [end - .075, top - .075]]) {
    sidePanel(at + side * .012, [[z - .025, y], [z, y - .026], [z + .025, y], [z, y + .026]], edge);
  }
}

function dustyWindow(panel, plane, center, bottom, width, height) {
  const left = center - width/2, right = center + width/2, top = bottom + height;
  const face = (offset, points, color) => panel(plane + Math.sign(plane)*offset, points, color);
  face(0, [[left,bottom+.05],[left+.045,bottom],[right-.035,bottom],
    [right,bottom+.04],[right,top-.04],[right-.04,top],[left+.04,top],[left,top-.05]], '#293637');
  face(.005, [[left+.035,bottom+.07],[left+.065,bottom+.035],[right-.04,bottom+.035],
    [right-.04,top-.045],[left+.055,top-.045],[left+.035,top-.075]], '#384b4b');
  face(.009, [[left+.05,top-.075],[right-.05,top-.075],[right-.06,top-.105],
    [left+.15,top-.095],[left+.065,top-.15]], '#61716a');
  face(.009, [[left+.045,bottom+.09],[left+width*.26,bottom+.065],[left+width*.59,bottom+.09],
    [right-.05,bottom+.15],[right-.05,bottom+.04],[left+.045,bottom+.04]], '#605949');
}

function roof(body, {barbedWire, spike}) {
  const plates = ['#9a7050', ochre, '#70685b', '#bd8a3f', '#795d44', '#bb8335'];
  for (const side of [-1, 1]) {
    // La caméra de conduite voit les grands panneaux de pavillon et leurs coins décapés.
    for (let row = 0; row < 3; row++) {
      const x = side * .47, z = -1.35 + row * 1.35;
      const color = plates[row + (side > 0 ? 3 : 0)];
      body.box(x, 2.57, z, .90, .036, 1.31, color);
      const top = (u, v, lift) => [u, 2.606 + lift, v];
      const phase = row % 2 ? 1 : -1;
      corrosion(body, top, x + phase*.18, z-.25, .24, .29, 753+row*13+side);
      corrosion(body, top, x - phase*.20, z+.29, .19, .34, 183+row*22-side);
    }
    for (const [z, rise, rake] of [[-1.70,.51,-.15], [-.79,.35,-.05],
      [.03,.56,-.11], [.87,.35,.02], [1.73,.47,.08]]) {
      body.box(side * .90, 2.55, z, .25, .08, .30, iron);
      spike([side * .90, 2.61, z], [side * 1.035, 2.61 + rise, z + rake], .147, steel);
    }
    barbedWire([[-1.99,2.58], [-1.08,2.49], [.01,2.56], [.98,2.49], [1.99,2.58]]
      .map(([z, y]) => [side * 1.10, y, z]));
  }
  body.box(0, 2.61, -.36, .85, .08, 1.16, iron);
  for (let i = 0; i < 5; i++)
    body.box(0, 2.69, -.78 + i * .20, .70, .04, .09, '#b9ad94');
}

function build(body, kit) {
  const {sidePanel, endPanel, signboard, barbedWire, exhaust, beam} = kit;
  const end = 2.31;
  body.shell([[.90,.30,2.09,.15], [.97,.46,2.22,.13], [.97,1.06,2.27,.13]], iron);
  body.shell([[1.13,1.05,end,.13], [1.15,1.54,end,.13],
    [1.15,2.37,end,.13]], yellow);
  body.shell([[1.16,2.37,2.32,.14], [1.14,2.47,2.30,.14], [.95,2.58,2.11,.17]], ochre);
  for (const side of [-1, 1]) {
    for (const axle of axles) wheelArch(body, side, axle);
    const plates = [[-2.17,-1.38,ochre], [-1.36,-.43,'#c4a069'], [-.41,.03,yellow],
      [.05,.92,ochre], [.94,1.63,yellow], [1.65,2.16,'#ba8744']];
    for (const [index, [start, stop, color]] of plates.entries()) {
      if (side === 1 && start === .05) continue;
      sidePlate(body, sidePanel, side, start, stop, 1.075, 1.55, color, 271+index*19+side);
    }
    for (const [start, stop] of [[-2.16,-2.08], [-.85,.03], [.05,.87], [2.09,2.16]]) {
      if (side === 1 && start === .05) continue;
      body.box(side * 1.06, .49, (start+stop)/2, .19, .59, stop-start, '#8a7361');
      if (stop - start > .4) {
        const outer = (z,y,lift) => [side * (1.155 + lift), y, z];
        corrosion(body, outer, start+.30, .84, .29, .22, 1109+side);
        corrosion(body, outer, stop-.17, .62, .15, .095, 1713+side);
      }
    }
    for (const z of [-1.78, -1.02, -.26, .50, 1.26, 1.91]) {
      if (side === 1 && z === .50) continue;
      dustyWindow(sidePanel, side * 1.155, z, 1.61, z > 1.50 ? .53 : .70, .69);
    }
    const wire = (points) => barbedWire(points.map(([z, y]) => [side * 1.205, y, z]));
    wire([[-2.10,1.54], [-1.65,1.34], [-1.28,1.32], [-.95,1.52],
      [-.56,1.32], [-.29,1.31], [.015,1.50]]);
    wire([[.98,1.52], [1.35,1.31], [1.75,1.32], [2.13,1.54]]);
    if (side < 0) wire([[.015,1.50], [.47,1.30], [.98,1.52]]);
    beam([side * 1.12,2.09,2.09], [side * 1.27,2.21,2.17], .027, .025, iron);
    body.box(side * 1.27, 2.05, 2.17, .082, .18, .11, iron);
  }

  // La couture noire et les deux vitres étroites distinguent la porte des plaques de caisse.
  body.box(1.145,.44,.50,.045,1.89,.83,iron);
  for (const z of [.305,.695]) {
    body.box(1.174,.52,z,.022,1.78,.36,ochre);
    dustyWindow(sidePanel, 1.190, z, 1.43, .305, .81);
    sidePanel(1.190, [[z-.14,.65], [z+.14,.65], [z+.14,1.24], [z-.14,1.18]], '#9c7448');
    corrosion(body, (u,v,lift) => [1.190+lift,v,u], z-.026, .83, .12, .15, Math.round(z*1000));
  }
  body.box(1.17,.405,.50,.19,.055,.85,steel);

  for (const side of [-1, 1]) {
    dustyWindow(endPanel, end + .008, side * .53, 1.57, 1.00, .70);
    endPanel(end+.03, [[side*.08,1.64], [side*.11,1.61], [side*.76,1.78], [side*.72,1.80]], iron);
    // Pieds d'échappement bridés autour du panneau arrière.
    body.box(side*.84,.49,-2.29,.42,.93,.23,iron);
    exhaust([side*.84,1.21,-2.31], [side*.84,2.88,-2.65], .234, '#736556', '#9f8b73');
    body.box(side*.84,.62,-2.44,.36,.44,.095,'#684739');
  }
  signboard(1, 2.33, 2.28, '04', .034);
  body.box(0,.84,2.27,1.15,.51,.12,iron);
  for (let i = 0; i < 4; i++) body.box(0,.90+i*.096,2.338,1.01,.028,.024,steel);
  for (const sign of [-1,1]) {
    body.box(0,.41,sign*2.30,2.24,.22,.24,'#72685a');
    for (const x of [-.79,.79]) body.box(x,.40,sign*2.40,.19,.25,.092,rust);
  }

  dustyWindow(endPanel, -end-.009, 0, 1.64, 1.36, .60);
  for (const y of [1.78,2.05]) body.box(0,y,-2.349,1.40,.056,.052,iron);
  body.box(0,.69,-2.30,1.34,.91,.11,'#716453');
  endPanel(-2.361, [[-.65,.74], [.06,.70], [.19,.96], [.06,1.54], [-.62,1.59]], '#a27d54');
  endPanel(-2.363, [[.10,.74], [.64,.79], [.63,1.55], [.10,1.48], [.22,.98]], '#ac8f68');
  const rearFace = (x,y,lift) => [x,y,-2.366-lift];
  for (const [x,y,w,h,seed] of [[-.32,1.20,.29,.22,89],[-.49,.92,.13,.13,53],
    [.31,1.32,.18,.13,77],[.42,.95,.20,.15,56],[-.08,1.46,.09,.08,31]]) {
    corrosion(body, rearFace, x,y,w,h,seed);
  }
  for (const x of [-.55,.53]) {
    for (const y of [.86,1.44]) body.box(x,y,-2.374,.052,.052,.035,edge);
  }
  roof(body, kit);
}

module.exports = {
  id: 'bloc', name: 'Le Bloc', width: 2.30, length: 5.33, height: 3.17,
  wheelStyle: 'solid', wheelRadius, wheelTrack: 1.14,
  headlamp: [.88,1.18,2.335], taillamp: [.84,.91,-2.50], axles, build
};
