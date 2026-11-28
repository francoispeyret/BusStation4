// Autocar articulé de récupération. Les deux caisses sont dessinées attelées, l'avant vers +Z.
const petrol = '#284d4c';
const patina = '#3b605a';
const iron = '#394041';
const rust = '#87492f';
const jointZ = -.62;
const axles = [-2.25, .26, 2.13];
const front = {rear: -.37, nose: 3.10, axles: axles.slice(1)};
const trailer = {rear: -3.07, nose: -.87, axles: axles.slice(0, 1)};

function shellAt(body, center, levels, color) {
  const start = body.data.length;
  body.shell(levels, color);
  for (let i = start + 2; i < body.data.length; i += 6) body.data[i] += center;
}

// La jupe est réellement découpée autour des roues ajourées.
function skirt(body, side, section) {
  const contour = [[section.rear + .10, .39]];
  for (const z of section.axles) {
    contour.push([z - .54, .39]);
    for (let i = 0; i <= 8; i++) {
      const a = Math.PI * i / 8;
      contour.push([z - .54 * Math.cos(a), .52 + .54 * Math.sin(a)]);
    }
    contour.push([z + .54, .39]);
  }
  contour.push([section.nose - .10, .39]);
  for (let i = 1; i < contour.length; i++) {
    const [z0, y0] = contour[i - 1], [z1, y1] = contour[i];
    const point = (z, y, x = 1.14) => [side*x, y, z];
    if (z1 > z0) {
      body.quad(point(z0, y0), point(z1, y1), point(z1, 1.15), point(z0, 1.15), petrol);
    }
    body.quad(point(z0, y0), point(z1, y1), point(z1, y1, .96), point(z0, y0, .96), iron);
    body.quad(point(z0, y0, 1.145), point(z1, y1, 1.145),
      point(z1, y1 + .046, 1.145), point(z0, y0 + .046, 1.145), '#8c7459');
  }
}

// Un éclat d'apprêt ocre, sa tôle à nu et deux écaillures satellites forment une seule zone d'usure.
function corrosion(body, at) {
  const chip = (points, color, lift) => {
    const vertices = points.map(([u,v]) => at(u,v,lift));
    for (let i=1; i<vertices.length-1; i++) body.tri(vertices[0],vertices[i],vertices[i+1],color);
  };
  chip([[-.55,.14],[-.26,.46],[.03,.34],[.46,.48],[.30,.09],[.02,-.10],[-.24,-.05],[-.41,-.30]],rust,.004);
  chip([[-.36,.15],[-.21,.30],[.03,.21],[.22,.28],[.06,.075],[-.15,.04]],'#99836b',.007);
  chip([[.28,-.29],[.44,-.03],[.64,-.13],[.51,-.32]],'#80543c',.005);
  chip([[-.64,-.39],[-.56,-.22],[-.41,-.27],[-.52,-.42]],'#92735a',.005);
}

function rivet(body, at, radius) {
  const ring = (r, lift) => Array.from({length:6}, (_, i) =>
    at(r*Math.cos(i*Math.PI/3), r*Math.sin(i*Math.PI/3), lift));
  const base = ring(radius,.003), head = ring(radius*.70,.014);
  for (let i=0; i<6; i++) {
    const j=(i+1)%6;
    body.quad(base[i],base[j],head[j],head[i],i<3 ? '#41392f' : '#765b42');
  }
  for (let i=1; i<5; i++) body.tri(head[0],head[i],head[i+1],'#ab9f82');
}

function archHeight(z) {
  let floor = .395;
  for (const axle of axles) {
    const dz = z-axle;
    if (Math.abs(dz) < .555) floor = Math.max(floor, .52+Math.sqrt(.555**2-dz**2));
  }
  return floor;
}

// Deux lits de tôles à écailles. La lèvre libre chevauche la fixation de la suivante.
// Le contour inférieur remonte au passage des roues et se termine à la porte et au soufflet.
function scales(body, side, from, to, count) {
  const palette = ['#596a62',patina,'#777265','#63584b','#45625a','#75543f'];
  const pitch = (to-from)/count, width = pitch*1.43;
  for (let row=0; row<2; row++) {
    const top = row ? 1.58 : 1.15, depth = row ? .57 : .74;
    for (let i=0; i<=count; i++) {
      const start = from+(i-(row ? .23 : .62))*pitch;
      if (start>=to) continue;
      const x = u => (row ? 1.168 : 1.15)+.042*(1-u);
      const upper = u => top-depth*.66*Math.max(0,1-3.7*u);
      const lower = u => Math.min(upper(u), Math.max(archHeight(start+u*width),
        top-depth*(1-.33*Math.max(0,1-4*u)-.55*u*u)));
      const point = (u,y,offset=0) => [side*(x(u)+offset),y,start+width*u];
      const u0 = Math.max(0,(from-start)/width), u1 = Math.min(1,(to-start)/width);
      const stops = [u0,...[.12,.27,.48,.74,.90].filter(u=>u>u0 && u<u1),u1];
      // Ajouter des points de contour autour des arches pour préserver leur découpe circulaire.
      for (const axle of axles) {
        for (let k=0; k<=8; k++) {
          const u=(axle-.555*Math.cos(k*Math.PI/8)-start)/width;
          if (u>u0 && u<u1) stops.push(u);
        }
      }
      stops.sort((a,b)=>a-b);
      const metal=palette[(i+row*2+(from<0 ? 2 : 0))%palette.length];
      for (let n=1; n<stops.length; n++) {
        const a=stops[n-1], b=stops[n];
        if (b-a<.0001) continue;
        const ya=lower(a), yb=lower(b);
        if (upper(a)-ya+upper(b)-yb<.002) continue;
        body.quad(point(a,ya),point(b,yb),point(b,upper(b)),point(a,upper(a)),metal);
        body.quad(point(a,ya),point(b,yb),point(b,yb,-.022),point(a,ya,-.022),'#513e32');
        body.quad(point(a,ya,.002),point(b,yb,.002),point(b,Math.min(upper(b),yb+.016),.002),
          point(a,Math.min(upper(a),ya+.016),.002),'#a28b6b');
      }
      // Les fixations restent sur la partie apparente de chaque écaille.
      const u = Math.max(u0+.06, .49);
      if (u+.15>=u1 || upper(u)-lower(u)<.16) continue;
      const y = upper(u)-.073;
      const at = (dz,dy,lift) => point(u+dz/width,y+dy,lift);
      body.tri(at(-.025,-.01,.002),at(.025,-.01,.002),at(-.011,-.13,.002),rust);
      rivet(body,at,.029);
      const mark = (u+u1)*.5, midY = (upper(mark)+lower(mark))*.5;
      if (upper(mark)-lower(mark)>.17) {
        corrosion(body,(du,dv,lift)=>point(mark+du*.24,midY+dv*.19,lift));
      }
    }
  }
}

function windowPane(kit, lateral, plane, center, y, w, h, seats=false) {
  const panel = lateral ? kit.sidePanel : kit.endPanel;
  const sign = Math.sign(plane);
  const draw = (points,offset,color) => panel(plane+sign*offset,
    points.map(([u,v])=>[center+u*w,y+v*h]),color);
  const trim = [[-.49,.07],[-.45,0],[.45,0],[.49,.05],[.49,.94],[.45,1],[-.45,1],[-.49,.94]];
  draw(trim,0,'#262e2e');
  draw(trim.map(([u,v])=>[u*.92,.045+.91*v]),.005,'#294749');
  draw([[-.447,.48],[.447,.60],[.447,.90],[.414,.95],[-.414,.95],[-.447,.90]],.009,'#3c6060');
  draw([[-.40,.88],[.18,.88],[.32,.903],[-.24,.903]],.011,'#63817a');
  if (seats) {
    for (const u of [-.26,.08]) {
      draw([[u,.052],[u+.027,.23],[u+.07,.27],[u+.15,.26],[u+.18,.22],[u+.18,.052]],.012,'#23383a');
    }
  }
}

function coachwork(body, kit, section) {
  const {rear, nose} = section;
  const center = (nose + rear) / 2, half = (nose - rear) / 2;
  body.box(0, .38, center, 1.77, .80, half*2 - .12, '#393c39');
  shellAt(body, center, [[1.14,1.14,half,.10], [1.14,1.60,half,.10]], petrol);
  shellAt(body, center, [[1.14,1.60,half,.10], [1.14,2.42,half,.10]], '#384240');
  shellAt(body, center, [[1.15,2.42,half,.12], [1.13,2.50,half-.02,.15],
    [.94,2.63,half-.08,.17]], '#695440');
  for (const side of [-1, 1]) {
    skirt(body, side, section);
    body.box(side*1.145, 1.56, center, .038, .065, 2*half-.20, '#886f53');
  }
  // Grandes plaques de toit avec coutures rouillées, visibles depuis la poursuite.
  const bays = Math.round(half*2/.90);
  const span = (half*2-.30) / bays;
  for (let i = 0; i < bays; i++) {
    const z = rear+.15+i*span, next = z+span-.027;
    const shade = ['#4e5550', '#555953', '#40524b'][i % 3];
    for (const side of [-1, 1]) {
      const edge = side*.92, crest = side*.13;
      body.quad([edge,2.638,z], [crest,2.667,z+.045], [crest,2.667,next], [edge,2.638,next-.045], shade);
      body.quad([edge,2.639,z], [crest,2.668,z+.045], [side*.48,2.655,z+.082],
        [side*.76,2.647,z+.068], '#85573a');
      const roof = (dx,dz,lift) => {
        const x = .47+dx;
        return [side*x,2.672-(x-.13)*.029/.79+lift,z+span*.45+dz];
      };
      if ((i+(side>0 ? 1 : 0)) % 2 === 0) corrosion(body,(u,v,lift)=>roof(.28*u,.35*v,lift));
      rivet(body,(u,v,lift)=>roof(.29+u,span*.30+v,lift),.027);
    }
  }
}

function ridge(body, kit, z, height) {
  body.box(0, 2.635, z, .27, .065, .33, '#775440');
  kit.spike([0,2.69,z], [0,2.69+height,z-height*.83], .13, '#a09781');
}

function sideWire(kit, side, start, end) {
  const x = side*1.21;
  const mid = (start+end)/2;
  kit.barbedWire([[x,1.65,start], [x,1.49,mid], [x,1.69,end]]);
}

function bellows(body) {
  // Noyau prolongé dans la remorque pour fermer le soufflet même au braquage maximal.
  const section = (z, w, base, top) => [
    [-w+.12,base,z], [w-.12,base,z], [w,base+.12,z], [w,top-.15,z],
    [w-.15,top,z], [-w+.15,top,z], [-w,top-.15,z], [-w,base+.12,z]
  ];
  const rings = [section(-1.22,.93,.54,2.42)];
  for (let i=0; i<=10; i++) {
    const rib = i%2 === 0;
    rings.push(section(-.97+i*.062, rib ? 1.105 : 1.015, rib ? .43 : .48, rib ? 2.55 : 2.46));
  }
  for (let i=1; i<rings.length; i++) {
    const color = i%2 ? '#3e4749' : '#68716b';
    for (let j=0; j<8; j++) {
      const k=(j+1)%8;
      body.quad(rings[i-1][j], rings[i-1][k], rings[i][k], rings[i][j], color);
    }
  }
}

function build(body, kit) {
  coachwork(body, kit, front);
  bellows(body);
  for (const side of [-1, 1]) {
    const x = side*1.148;
    windowPane(kit,true,x,.15,1.65,.76,.73,true);
    windowPane(kit,true,x,2.39,1.65,1.03,.73);
    if (side < 0) {
      windowPane(kit,true,x,1.21,1.65,1.16,.73,true);
      scales(body,side,-.27,2.99,4);
      sideWire(kit,side,-.24,2.90);
    } else {
      // Les armures et le fil s'interrompent de part et d'autre des deux vantaux.
      body.box(1.151,.44,1.20,.028,1.96,1.19,'#363f42');
      for (const z of [.92,1.48]) {
        body.box(1.169,.48,z,.016,1.87,.52,petrol);
        windowPane(kit,true,1.182,z,.90,.44,1.42);
      }
      body.box(1.17,.40,1.20,.13,.06,1.14,'#ac987a');
      scales(body,side,-.27,.57,1);
      scales(body,side,1.81,2.99,2);
      sideWire(kit,side,1.86,2.93);
    }
    kit.beam([side*1.12,2.18,2.73], [side*1.30,2.26,2.81], .025,.026,iron);
    body.box(side*1.30,2.07,2.81,.085,.21,.13,iron);
  }
  body.box(0,.48,3.028,2.05,.68,.14,petrol);
  body.box(0,.47,3.085,2.17,.14,.14,iron);
  for (const x of [-.47,.47]) windowPane(kit,false,3.112,x,1.51,.88,.86);
  for (const y of [.86,.97,1.08]) body.box(0,y,3.106,.87,.045,.026,iron);
  kit.signboard(1,3.113,1.23,'MUE',.038);
  for (const [z,h] of [[.14,.30], [1.14,.36], [2.28,.42]]) ridge(body,kit,z,h);
}

function buildTrailer(body, kit) {
  coachwork(body,kit,trailer);
  for (const side of [-1,1]) {
    for (const z of [-2.48,-1.48]) windowPane(kit,true,side*1.148,z,1.65,.89,.73,true);
    scales(body,side,-2.98,-.98,3);
    sideWire(kit,side,-2.92,-.99);
  }
  for (const [z,h] of [[-2.60,.45],[-1.55,.40]]) ridge(body,kit,z,h);
  body.box(0,.46,-3.00,2.05,.70,.14,petrol);
  body.box(0,.45,-3.063,2.17,.16,.14,iron);
  windowPane(kit,false,-3.082,-.03,1.64,1.75,.70,true);
  body.box(0,.92,-3.081,1.18,.51,.029,'#313d3f');
  for (let i=0; i<4; i++) body.box(0,.96+.116*i,-3.10,.99,.038,.046,'#af8c6f');
  // Une tôle en travers de la trappe et deux montants rivetés entourent la grille arrière.
  for (const side of [-1,1]) {
    const x = side*.78;
    kit.endPanel(-3.081,[[x-.15,1.06],[x+.15,1.08],[x+.13,1.59],[x-.12,1.57]],'#655849');
    for (const y of [1.15,1.50]) rivet(body,(u,v,lift)=>[x+u,y+v,-3.083-lift],.034);
    corrosion(body,(u,v,lift)=>[x+u*.24,1.33+v*.22,-3.084-lift]);
    kit.endPanel(-3.072,[[x-.12,.79],[x-.055,.81],[x-.11,.59]],rust);
  }
  corrosion(body,(u,v,lift)=>[-.26+u*.32,.69+v*.22,-3.072-lift]);
  // Les deux pavillons noircis du concept restent visibles de derrière et de profil.
  for (const y of [1.96,2.38]) {
    kit.exhaust([1.145,y,-1.17], [1.18,y+.11,-3.15], .205, '#68716e', '#706783');
  }
}

module.exports = {
  id: 'mue', name: 'La Mue', width: 2.30, length: 6.32, height: 3.14,
  wheelStyle: 'spoked', wheelRadius: .48, wheelTrack: 1.13,
  headlamp: [.83,1.08,3.122], taillamp: [.84,.94,-3.098],
  axles, jointZ, build, buildTrailer
};
