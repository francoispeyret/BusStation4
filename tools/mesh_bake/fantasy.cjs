// Les volumes du dragon et de la licorne suivent les facettes de leur carrosserie.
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

// Les pupilles sont bombées pour rester visibles de face et de profil.
function eyes(orb, x, y, z) {
  for (const s of [-1, 1]) {
    const eye = x + s*.326;
    orb(eye, y, z, .101, .136, .111, '#292141', 8);
    orb(eye+s*.048, y+.051, z+.073, .038, .046, .038, '#ffffec', 6);
    orb(eye+s*.058, y-.158, z-.068, .075, .058, .10, '#ff8098', 8);
  }
}

const dragon = {
  id: 'dragon', name: 'Dragon', width: 2.30, length: 5.55, height: 3.76,
  headlamp: [.84, 1.02, 2.722], taillamp: [.84, .94, -2.735],
  axles: [-1.68, 1.73],
  build(body, {pane, sidePanel, endPanel, signboard, pillow}, joint) {
    const jade = '#21c295', pine = '#14646d', mint = '#79f3ba';
    const gold = '#ffbd3e', cream = '#fff3bb', coral = '#ff5845';
    body.shell([[.91,.36,2.44,.23], [1.08,.46,2.62,.24], [1.15,.66,2.70,.23]], pine);
    body.shell([[1.15,.66,2.70,.23], [1.15,1.42,2.70,.23]], jade);
    body.shell([[1.15,1.42,2.70,.23], [1.17,1.49,2.72,.24],
      [1.15,1.55,2.70,.23]], gold);
    body.shell([[1.15,1.55,2.70,.23], [1.15,2.36,2.70,.23]], pine);
    body.shell([[1.15,2.36,2.70,.23], [1.15,2.44,2.70,.23], [1.06,2.60,2.56,.29],
      [.83,2.70,2.33,.33]], jade);

    for (const s of [-1, 1]) {
      for (const z of [-1.88,-.94,0,.94,1.88]) {
        pane(true, s*1.16, z, 1.57, .87, .77, s > 0 && z === .94 ? '#183455' : '#3897ac');
      }
      // Écailles à deux pans sous la moulure.
      for (let i = 0; i < 9; i++) {
        const z = (i-4)*.53, y = 1.12-.13*Math.cos(i*Math.PI/2);
        sidePanel(s*1.157, [[z-.26,1.42], [z,1.42], [z,y], [z-.23,y+.14]], i%4 ? mint : gold);
        sidePanel(s*1.157, [[z+.26,1.42], [z,1.42], [z,y], [z+.23,y+.14]], i%4 ? '#39dfa0' : cream);
      }
      pane(false, 2.708, s*.47, 1.57, .89, .77, '#43a5b2');
      pillow(0,.45,s*2.65,2.10,.23,.26,.09,cream);
      endPanel(s*2.71, [[-.55,1.41],[.55,1.41],[.40,.86],[0,.74],[-.40,.86]], mint);

      // Les membranes se replient entre les doigts de l'aile.
      const root = [s*1.07,1.89,-.14], elbow = [s*1.49,2.64,-.26], wrist = [s*1.53,3.39,-.66];
      joint(s < 0 ? 'leftWing' : 'rightWing', root, (wing, {beam}) => {
        const edge = [[2.19,3.67,-1.80], [1.89,3.17,-1.98], [2.08,2.94,-2.57],
          [1.70,2.69,-2.25], [1.76,2.37,-2.63], [1.29,2.23,-1.73], [1.26,1.97,-1.79]];
        const shades = ['#ffb040', '#ff8845', '#ff644d', '#fa4b50', '#e43558', '#d63155', '#ac3056'];
        let previous = elbow;
        for (const [i,[x,y,z]] of edge.entries()) {
          const next = [s*x,y,z];
          wing.tri(wrist, previous, next, shades[i]);
          if (i%2 === 0) beam(wrist, next, .049, .022, i ? '#952b54' : gold);
          previous = next;
        }
        wing.tri(wrist, previous, root, '#852c5a');
        wing.tri(wrist, root, elbow, '#a93052');
        tube(wing, [[...root,.21], [...elbow,.14], [...wrist,.10]], jade);
        beam(wrist, [s*1.49,3.63,-.52], .085, .014, cream);
      });
    }
    pane(false, -2.710, 0, 1.57, 1.78, .77, '#3784a1');
    signboard(1, 2.721, 2.30, 'DRAGON', .040);
    signboard(-1, -2.723, .825, 'DRAGON', .040);

    // Deux petites ouïes en V rappellent le plastron de la mascotte.
    for (const y of [.98,1.15]) {
      for (const s of [-1,1]) {
        endPanel(2.719,[[0,y],[s*.30,y+.07],[s*.30,y+.14],[0,y+.075]],pine);
      }
    }

    const tail = [[-.31,1.98,-2.52,.30], [-.33,1.93,-2.82,.29],
      [-.17,1.78,-3.15,.25], [.25,1.72,-3.43,.21], [.64,1.79,-3.50,.17],
      [.91,1.96,-3.45,.14], [.98,2.23,-3.21,.084]];
    joint('tail', tail[0].slice(0, 3), (part, {beam}) => {
      tube(part, tail, jade);
      for (const [x,y,z,r] of tail.slice(2,-1)) {
        beam([x,y+r*.60,z], [x-.035,y+r+.20,z-.10], r*.52, .015, gold);
      }
      tube(part, [[.94,2.12,-3.30,.09],[1,2.32,-3.18,.19],[.89,2.64,-3.08,.015]], coral, 6);
    });
    for (let i = 0; i < 6; i++) {
      const z = 1.35-i*.54;
      tube(body, [[0,2.63,z,.22],[0,2.85,z-.035,.155],[0,3.13-i*.045,z-.20,.022]], gold, 6);
    }

    // Le petit dragon passe le cou par la vitre, la joue tournée vers la route.
    tube(body, [[1.02,1.96,1.03,.30],[1.33,2.02,1.13,.31],[1.45,2.33,1.38,.29],
      [1.45,2.68,1.55,.29],[1.45,2.92,1.86,.35]], jade);
    const x = 1.45;
    joint('head', [x,2.92,1.86], (head, {orb, beam}) => {
      orb(x,2.97,1.95,.49,.48,.53,jade,12);
      orb(x,2.76,2.34,.34,.165,.33,cream);
      orb(x,2.90,2.38,.37,.19,.34,mint);
      eyes(orb,x,3.07,2.30);
      for (const s of [-1,1]) {
        orb(x+s*.128,3.026,2.589,.044,.036,.055,pine,6);
        tube(head, [[x+s*.245,3.22,1.85,.136],[x+s*.31,3.45,1.74,.113],
          [x+s*.35,3.61,1.57,.068],[x+s*.34,3.69,1.40,.016]], cream, 7);
        beam([x+s*.25,2.802,2.54], [x+s*.256,2.672,2.57], .051, .012, cream);
      }
    });
  }
};

const licorne = {
  id: 'licorne', name: 'Licorne', width: 2.28, length: 5.76, height: 4.06,
  headlamp: [.82, 1.07, 2.618], taillamp: [.85, .94, -2.622],
  axles: [-1.62, 1.72],
  build(body, {pane, sidePanel, endPanel, signboard, orb, pillow}) {
    const pearl = '#f9eee2', lavender = '#9261e3', gold = '#ffb733';
    const colors = ['#fa528f','#ffad45','#ffe471','#42dfcf','#8860f7'];
    body.shell([[.90,.34,2.31,.27],[1.09,.51,2.53,.28],[1.14,.66,2.60,.26]],lavender);
    body.shell([[1.14,.66,2.60,.26],[1.14,1.48,2.60,.26]],'#ed94d7');
    body.shell([[1.14,1.48,2.60,.26],[1.14,2.33,2.60,.26]],'#f3dbf3');
    body.shell([[1.14,2.33,2.60,.26],[1.17,2.42,2.61,.28]],gold);
    body.shell([[1.17,2.42,2.61,.28],[1.05,2.59,2.47,.31],[.82,2.67,2.27,.33]],'#b089ec');
    for (const s of [-1,1]) {
      for (const z of [-1.82,-.91,0,.91,1.82]) {
        pane(true, s*1.148, z, 1.54, .84, .77, '#8165bd');
      }
      // Les extrémités de l’arc-en-ciel passent derrière les nuages.
      for (const [i,color] of colors.entries()) {
        const height = j => .80+i*.103+.182*Math.sin(Math.PI*j/10);
        for (let j = 0; j < 10; j++) {
          const z = -1.60+j*.32, y = height(j), next = height(j+1), x = s*1.148;
          body.quad([x,y,z], [x,next,z+.32], [x,next+.103,z+.32], [x,y+.103,z], color);
        }
      }
      for (const z of [-1.66,1.66]) {
        for (const dz of [-.26,0,.26]) {
          orb(s*1.139,dz ? 1.14 : 1.22,z+dz,.126,dz ? .16 : .23,.22,pearl,8);
        }
      }
      for (const [z,y,r] of [[2.09,1.37,.10], [-.88,.8,.123], [-2.16,1.23,.08], [.75,.79,.068]]) {
        sidePanel(s*1.157, [[z-r,y], [z,y-r*1.4], [z+r,y], [z,y+r*1.4]], pearl);
      }
      pane(false, 2.61, s*.46, 1.54, .87, .76, '#8a71ca');
      pillow(0,.46,s*2.57,2.06,.22,.25,.085,pearl);
      endPanel(s*2.607,[[-.55,1.42],[.55,1.42],[0,.86]],pearl);
      for (const [x,y,r] of [[-.40,.93,.12],[.45,1.01,.087],[-.59,1.14,.067]]) {
        endPanel(s*2.615,[[x-r,y],[x,y+r*1.35],[x+r,y],[x,y-r*1.35]],gold);
      }
    }
    signboard(1, 2.622, 1.17, 'LICORNE', .038);
    pane(false, -2.61, 0, 1.54, 1.73, .76, '#7869b8');
    // La tête en surplomb laisse le pare-brise dégagé.
    orb(0,2.84,1.65,.42,.49,.44,pearl);
    orb(0,3.07,2.00,.49,.49,.52,pearl,12);
    orb(0,2.89,2.43,.36,.226,.30,'#ffadda');
    eyes(orb,0,3.16,2.35);
    for (const s of [-1,1]) {
      tube(body, [[s*.24,3.28,1.86,.15],[s*.39,3.59,1.79,.138],
        [s*.45,3.77,1.77,.028]],pearl,8);
      orb(s*.382,3.568,1.9,.068,.106,.056,'#ff76aa',7);
      orb(s*.125,2.96,2.692,.038,.045,.03,'#a54486',6);
    }
    // Anneaux en or sur la corne torsadée.
    body.rings(0,3.43,2.17, [[.15,0,.15],[.114,.20,.114,0,.052],
      [.068,.42,.068,0,.106],[.015,.63,.015,0,.15]],9,gold);
    const spiral = Array.from({length: 21}, (_,i) => {
      const t = i/20, angle = t*5*Math.PI, radius = .14*(1-t) + .015;
      return [radius*Math.cos(angle), 3.48+t*.54, 2.18+.13*t+radius*Math.sin(angle), .027-t*.019];
    });
    tube(body, spiral, '#fff3a1', 5);
    for (const [i,color] of colors.entries()) {
      const shift = (i-2)*.173;
      tube(body, [[shift*.8,3.38,1.93,.107],[shift,3.51,1.60,.135],
        [shift-.07,3.34,1.26,.135],[shift-.13,2.98,.97,.139],
        [shift+.07,2.78,.41,.13],[shift+.24,2.71,-.26,.112],
        [shift+.13,2.64,-.94,.035]],color,7);
      tube(body, [[shift,2.54,-2.31,.129],[.18+shift,2.42,-2.67,.133],
        [.43+shift,2.06,-2.92,.133],[.52+shift,1.61,-3.04,.124],
        [.29+shift,1.30,-3.03,.114],[.02+shift,1.32,-2.97,.107],
        [-.19+shift,1.58,-2.92,.024]],color,7);
    }
  }
};

module.exports = [dragon, licorne];
