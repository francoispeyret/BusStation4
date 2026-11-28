// Les volumes du dragon et de la licorne sont intégrés à leur carrosserie.
function tube(body, path, color, sides = 8) {
  const rings = path.map(([x, y, z, radius], i) => {
    const before = path[Math.max(0, i - 1)], after = path[Math.min(path.length - 1, i + 1)];
    const dx = after[0] - before[0], dy = after[1] - before[1], dz = after[2] - before[2];
    const length = Math.hypot(dx, dy, dz), horizontal = Math.hypot(dx, dz);
    const u = horizontal ? [dz / horizontal, 0, -dx / horizontal] : [1, 0, 0];
    const v = [-dy * u[2] / length, (dx * u[2] - dz * u[0]) / length, dy * u[0] / length];
    return Array.from({length: sides}, (_, j) => {
      const angle = j * 2 * Math.PI / sides;
      const a = radius * Math.cos(angle), b = radius * Math.sin(angle);
      return [x + a * u[0] + b * v[0], y + b * v[1], z + a * u[2] + b * v[2]];
    });
  });
  for (let i = 1; i < rings.length; i++) {
    for (let j = 0; j < sides; j++) {
      const k = (j + 1) % sides;
      body.quad(rings[i - 1][j], rings[i - 1][k], rings[i][k], rings[i][j],
        color, .87 + .13 * Math.sin((j + .5) * Math.PI / sides));
    }
  }
  const tip = rings.at(-1);
  for (let j = 1; j < sides - 1; j++) body.tri(tip[0], tip[j], tip[j + 1], color);
}

const dragon = {
  id: 'dragon', name: 'Dragon', width: 2.30, length: 5.55, height: 3.76,
  headlamp: [.84, 1.02, 2.722], taillamp: [.84, .94, -2.735],
  axles: [-1.68, 1.73],
  build(body, {pane, sidePanel, endPanel, signboard, beam}) {
    const jade = '#276b55', back = '#134137', gold = '#dfab57', ivory = '#fff0ba';
    body.shell([[.94,.36,2.49,.20], [1.15,.64,2.70,.20], [1.15,1.51,2.70,.20]], jade);
    body.shell([[1.15,1.51,2.70,.20], [1.15,2.40,2.70,.20],
      [1.02,2.60,2.57,.26], [.88,2.66,2.45,.25]], back);
    for (const side of [-1, 1]) {
      const face = side * 1.158;
      for (const z of [-1.99, -1.15, -.31, .53, 1.37, 2.10]) {
        const opening = z === -.31 || (side === 1 && z === 1.37);
        pane(true, face, z, 1.58, .72, .72, opening ? '#162a2b' : '#467478');
      }
      body.box(side * 1.135, 1.47, 0, .055, .055, 4.97, gold);
      for (let i = 0; i < 9; i++) {
        const z = (i - 4) * .46;
        const y = 1.21 + (i % 2) * .085;
        sidePanel(side * 1.154, [[z-.19,y], [z+.16,y-.075], [z+.05,y-.23], [z-.13,y-.16]],
          i % 3 === 0 ? '#bc844a' : '#408e67');
      }
      pane(false, 2.707, side * .47, 1.58, .85, .72, '#5c9391');
      body.box(side*.77,.55,2.72,.42,.13,.12, '#42423b');
      body.box(side*.77,.55,-2.72,.42,.13,.14, '#42423b');

      const onSide = ([x, y, z]) => [side * x, y, z];
      const root = onSide([1.06,1.96,-.31]), elbow = onSide([1.51,2.64,-.39]);
      const wrist = onSide([1.48,3.53,-.84]);
      const tips = [[2.22,3.69,-1.86], [2.13,2.96,-2.53],
        [1.79,2.43,-2.64], [1.29,2.20,-2.01]].map(onSide);
      const scallops = [[1.91,3.21,-1.96], [1.75,2.67,-2.22], [1.45,2.33,-2.10]].map(onSide);
      const colors = ['#de6a49', '#bd4142', '#9b3442', '#752a40'];
      for (let i = 0; i < tips.length; i++) {
        const tip = tips[i];
        body.tri(wrist, i === 0 ? elbow : scallops[i - 1], tip, colors[i]);
        body.tri(wrist, tip, i === tips.length - 1 ? root : scallops[i], colors[i], .84);
        beam(wrist, tip, .038, .012, i === 0 ? gold : '#8f4e3c');
      }
      body.tri(root, elbow, wrist, '#6e3942');
      tube(body, [[...root,.20], [...elbow,.12], [...wrist,.063]], jade);
      beam(wrist, onSide([1.45,3.70,-.73]), .050, .008, ivory);
    }
    pane(false, -2.710, 0, 1.56, 1.55, .72, '#182b29');
    endPanel(-2.716, [[-.75,1.45], [.75,1.45], [.61,1.33], [-.61,1.33]], gold);
    signboard(1, 2.714, 2.34, 'DRAGON', .031);

    const tail = [[-.31,1.85,-2.55,.24], [-.32,1.80,-2.78,.23],
      [-.17,1.68,-3.14,.20], [.25,1.64,-3.43,.16], [.64,1.77,-3.54,.13],
      [.92,2.00,-3.49,.10], [1.02,2.25,-3.28,.067]];
    tube(body, tail, jade);
    for (const [x,y,z,r] of tail.slice(2, -1)) {
      body.tri([x-.034,y+r*.60,z+.092], [x,y+r+.16,z-.048], [x+.035,y+r*.65,z-.11], gold);
      body.tri([x-.034,y+r*.60,z+.092], [x-.06,y+r*.64,z-.09], [x,y+r+.16,z-.048], '#a56b44');
    }
    body.tri([.85,2.17,-3.39], [1.22,2.20,-3.35], [1.12,2.50,-3.11], '#d68c4c');
    body.tri([.85,2.17,-3.39], [1.12,2.50,-3.11], [1.06,2.24,-3.21], '#eaa95a');

    tube(body, [[1.01,1.94,1.37,.24], [1.27,1.98,1.41,.24], [1.46,2.20,1.57,.25],
      [1.51,2.54,1.71,.23], [1.46,2.76,1.95,.24]], jade);
    body.rings(1.45,2.64,2.01, [[.20,0,.33], [.33,.18,.47], [.32,.39,.43], [.23,.50,.30]], 10, jade);
    body.rings(1.45,2.64,2.45, [[.21,0,.27], [.24,.08,.33], [.20,.13,.31]], 8, gold);
    body.rings(1.45,2.78,2.47, [[.24,0,.32], [.28,.09,.35], [.21,.19,.32]], 8, '#438c61');
    for (const side of [-1, 1]) {
      const eye = 1.45 + side * .304;
      body.tri([eye,2.93,2.02], [eye,3.07,2.13], [eye,2.93,2.31], '#ffc654');
      body.tri([eye+side*.008,2.944,2.15], [eye+side*.008,3.027,2.15], [eye+side*.008,2.942,2.19], '#29211d');
      body.box(1.45 + side*.10,2.942,2.72,.05,.035,.07,'#243b31');
      tube(body, [[1.45+side*.20,3.05,1.90,.088], [1.45+side*.25,3.22,1.83,.065],
        [1.45+side*.31,3.39,1.69,.039], [1.45+side*.36,3.51,1.54,.006]], ivory, 6);
      beam([1.45+side*.206,2.80,2.50], [1.45+side*.214,2.68,2.51], .041, .006, ivory);
    }
    for (let i = 0; i < 6; i++) {
      const z = .90 - i*.47;
      beam([0,2.65,z], [0,2.88+(i%2)*.08,z-.16], .112, .012, gold);
    }
  }
};

const licorne = {
  id: 'licorne', name: 'Licorne', width: 2.28, length: 5.76, height: 4.06,
  headlamp: [.82, 1.07, 2.618], taillamp: [.85, .94, -2.622],
  axles: [-1.62, 1.72],
  build(body, {pane, sidePanel, endPanel, signboard, beam}) {
    const pearl = '#fff1e9', lavender = '#ad8cdb', gold = '#efbf6c';
    const colors = ['#e85fa1', '#ae7be7', '#608fdc', '#58c7c4', '#f1b970'];
    body.shell([[.95,.34,2.29,.23], [1.14,.62,2.60,.26], [1.14,1.47,2.60,.26]], '#d8b6eb');
    body.shell([[1.14,1.47,2.60,.26], [1.14,2.33,2.60,.26], [1.02,2.54,2.48,.31],
      [.81,2.62,2.27,.31]], pearl);
    for (const side of [-1, 1]) {
      for (const z of [-1.96,-1.14,-.32,.50,1.32,2.04]) {
        pane(true, side*1.148, z, 1.56, .70, .68, '#786b9d');
      }
      for (const [i,color] of colors.entries()) {
        const x = side*1.144;
        const height = j => .81 + i*.09 + .17 * Math.sin(Math.PI*j/5);
        for (let j = 0; j < 10; j++) {
          const z = -2.33 + j*.464, y = height(j), next = height(j+1);
          body.quad([x,y,z], [x,next,z+.464], [x,next+.088,z+.464], [x,y+.088,z], color);
        }
      }
      pane(false, 2.61, side*.46, 1.55, .85, .69, '#7a6da1');
      body.box(side*1.13, 2.29, 0, .049, .042, 4.68, gold);
      for (const [z,y,r] of [[2.15,1.33,.14], [-1.84,1.38,.11], [-2.14,1.25,.077], [.85,.77,.10]]) {
        sidePanel(side*1.153, [[z-r,y], [z,y-r*1.4], [z+r,y], [z,y+r*1.4]], pearl);
      }
    }
    pane(false, -2.609, 0, 1.57, 1.52, .66, '#766a95');
    body.box(0,.52,-2.612,1.81,.13,.14,lavender);
    body.box(0,.52,2.613,1.81,.13,.14,lavender);
    signboard(1, 2.615, 1.31, 'LICORNE', .026);
    endPanel(-2.619, [[-.61,1.19], [-.48,1.06], [-.35,1.19], [-.48,1.37]], gold);
    endPanel(-2.619, [[-.79,1.30], [-.73,1.23], [-.67,1.30], [-.73,1.40]], pearl);

    body.rings(0,2.46,1.74, [[.22,0,.21], [.32,.28,.32], [.29,.64,.35], [.22,.79,.30]], 10, pearl);
    body.rings(0,2.72,2.07, [[.23,0,.31], [.32,.16,.50], [.24,.39,.45], [.19,.49,.29]], 10, pearl);
    body.rings(0,2.74,2.42, [[.17,0,.20], [.26,.12,.25], [.24,.23,.23]], 10, '#efbedb');
    for (const side of [-1, 1]) {
      beam([side*.205,3.11,1.91], [side*.37,3.57,1.79], .085, .010, pearl);
      body.tri([side*.15,3.20,1.97], [side*.27,3.24,1.97], [side*.35,3.51,1.81], '#dc90bb');
      body.rings(side*.285,3.01,2.23, [[.044,0,.073], [.049,.067,.060], [.030,.086,.042]], 7, '#413351');
      body.box(side*.323,3.058,2.25,.014,.024,.024,'#fff4e8');
      body.box(side*.095,2.90,2.666,.042,.038,.013,'#ad7a9d');
    }
    body.rings(0,3.20,2.12, [[.126,0,.126], [.109,.19,.109,0,.03],
      [.070,.43,.070,0,.068], [.035,.66,.035,0,.111], [.006,.85,.006,0,.15]], 9, gold);
    const spiral = Array.from({length: 23}, (_,i) => {
      const t = i/22, angle = t*5*Math.PI, radius = .126*(1-t) + .009;
      return [radius*Math.cos(angle), 3.24+t*.76, 2.12+.143*t+radius*Math.sin(angle), .018*(1-t)+.004];
    });
    tube(body, spiral, '#fff2b2', 5);
    for (const [i,color] of colors.entries()) {
      const shift = (i-2)*.105;
      tube(body, [[shift,3.17,1.98,.079], [shift,3.27,1.68,.086],
        [shift-.07,3.13,1.42,.10], [shift-.12,2.86,1.02,.105],
        [shift+.07,2.70,.50,.095], [shift+.15,2.66,-.28,.078],
        [shift+.07,2.62,-.74,.022]], color, 7);
      tube(body, [[.25+shift,2.45,-2.45,.10], [.33+shift,2.22,-2.75,.11],
        [.54+shift,1.93,-3.02,.10], [.52+shift,1.52,-3.13,.09],
        [.29+shift,1.30,-3.07,.084], [.02+shift,1.31,-2.95,.065],
        [-.10+shift,1.48,-2.91,.023]], color, 7);
    }
  }
};

module.exports = [dragon, licorne];
