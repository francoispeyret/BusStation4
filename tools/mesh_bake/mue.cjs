// Autocar articulé de récupération. Les deux caisses sont dessinées attelées, l'avant vers +Z.
const petrol = '#126673';
const patina = '#36c8ae';
const iron = '#263653';
const rust = '#ed7953';
const brass = '#ffc66c', enamel = '#fff0c1';
const jointZ = -.62;
const axles = [-2.25, .26, 2.13];
const front = {rear: -.37, nose: 3.10, axles: axles.slice(1)};
const trailer = {rear: -3.07, nose: -.87, axles: axles.slice(0, 1)};

// La jupe est réellement découpée autour des roues ajourées.
function skirt(body, side, section) {
  const contour = [[section.rear + .075, .39]];
  for (const z of section.axles) {
    contour.push([z - .54, .39]);
    for (let i = 0; i <= 8; i++) {
      const a = Math.PI * i / 8;
      contour.push([z - .54 * Math.cos(a), .52 + .54 * Math.sin(a)]);
    }
    contour.push([z + .54, .39]);
  }
  contour.push([section.nose - .075, .39]);
  for (let i = 1; i < contour.length; i++) {
    const [z0, y0] = contour[i - 1], [z1, y1] = contour[i];
    const point = (z, y, x = 1.14) => [side*x, y, z];
    if (z1-z0>.0001) {
      body.quad(point(z0, y0), point(z1, y1), point(z1, 1.15), point(z0, 1.15), petrol);
      body.quad(point(z0, y0, 1.145), point(z1, y1, 1.145),
        point(z1, y1 + .046, 1.145), point(z0, y0 + .046, 1.145), brass);
    }
    body.quad(point(z0, y0), point(z1, y1), point(z1, y1, .96), point(z0, y0, .96), iron);
  }
}

// Les tuiles en métal embouti partagent une même découpe en écaille.
// La lèvre inférieure s'incline vers l'extérieur et passe au-dessus des roues.
function scales(body, {disc}, side, from, to, count) {
  const pitch = (to-from)/count;
  const colors = [patina,'#26939c','#77dfbe',rust,'#289d9c'];
  for (let i=0; i<count; i++) {
    const z = from + (i+.5)*pitch;
    const ring = [[-.54,.03],[-.50,.68],[-.32,.93],[-.06,1],[.27,.85],
      [.48,.52],[.54,0]];
    const point = (u,v,offset=0) => [side*(1.15+.09*v+offset),1.551-.457*v,z+u*pitch];
    const color = colors[(i+(from<-.9 ? 2 : 0))%colors.length];
    const center = point(-.04,.47,.055);
    for (let j=0; j<ring.length-1; j++) {
      const a = ring[j], b = ring[j+1];
      body.tri(point(...a),point(...b),center,color,j<3 ? .85 : 1);
      body.quad(point(...a),point(...b),point(...b,-.049),point(...a,-.049),brass);
    }
    body.tri(point(...ring.at(-1)),point(...ring[0]),center,color);
    disc(true,side*1.214,z,1.455,.046,.046,brass,6);
  }
}

// Le pavillon est une seconde carapace de tôles. Une crête cuivrée suit la ligne médiane.
function roofTile(body, {pillow}, z, span, height, index) {
  for (const side of [-1,1]) {
    const color = [petrol,'#2baea1','#448e90'][(index+Number(side>0))%3];
    const a = z-span*.491, b = z+span*.49;
    const point = (x,y,u) => [side*x,y,u];
    const back = point(.23,2.671,a+.06);
    const front = point(.23,2.716,b-.02);
    body.quad(point(.815,2.623,a+.03),back,front,point(.839,2.626,b-.138),color);
    body.quad(point(.815,2.623,a+.03),point(.965,2.555,a+.081),
      point(.94,2.56,b-.186),point(.839,2.626,b-.138),color,.85);
    body.quad(front,point(.839,2.626,b-.138),point(.839,2.58,b-.138),point(.23,2.58,b-.02),brass);
    body.quad(back,point(.815,2.623,a+.03),point(.815,2.58,a+.03),point(.23,2.58,a+.06),iron);
  }
  pillow(0,2.559,z,.522,.172,span*.94,.073,iron);
  body.rings(0,2.685,z,[[.168,0,.359],[.15,height*.38,.333,0,-.065],
    [.071,height*.88,.123,0,-.253]],7,rust);
  body.rings(0,2.685,z,[[.071,height*.88,.123,0,-.253],[.04,height,.077,0,-.296]],7,brass);
}

function coachwork(body, kit, section) {
  const {rear,nose} = section;
  const center = (nose+rear)/2, half = (nose-rear)/2;
  kit.pillow(0,.35,center,1.94,.846,half*2-.08,.122,iron);
  body.shell([[1.14,1.15,half,.139],[1.14,1.573,half,.139]],iron,center);
  body.shell([[1.14,1.573,half,.139],[1.14,2.363,half,.139],
    [1.052,2.433,half-.02,.177]],petrol,center);
  body.shell([[1.14,2.361,half,.139],[1.172,2.435,half+.035,.165],
    [1.036,2.546,half-.118,.196],[.876,2.605,half-.149,.207]],patina,center);
  for (const side of [-1,1]) {
    skirt(body,side,section);
    kit.pillow(side*1.144,1.508,center,.095,.102,2*half-.293,.04,brass);
  }
  const bays = section===front ? 3 : 2;
  const span = (half*2-.334)/bays;
  for (let i=0; i<bays; i++) roofTile(body,kit,rear+.167+(i+.5)*span,span,.365+i*.044,i);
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
    const color = i%2 ? iron : '#637b8e';
    for (let j=0; j<8; j++) {
      const k=(j+1)%8;
      body.quad(rings[i-1][j], rings[i-1][k], rings[i][k], rings[i][j], color);
    }
  }
}

function build(body, kit) {
  const {pillow,pane,beam,signboard} = kit;
  coachwork(body,kit,front);
  bellows(body);
  for (const side of [-1,1]) {
    const x = side*1.149;
    pane(true,x,.154,1.637,.726,.697,'#398b9c');
    pane(true,x,2.385,1.637,1.006,.697,'#4095ae');
    if (side<0) {
      pane(true,x,1.198,1.637,1.149,.697,'#398b9c');
      scales(body,kit,side,-.206,2.937,6);
    } else {
      // La porte laisse les écailles des deux passages de roue indépendantes.
      pillow(1.151,.44,1.202,.06,1.96,1.192,.028,iron);
      for (const z of [.922,1.482]) {
        pillow(1.165,.489,z,.087,1.856,.519,.04,patina);
        pane(true,1.218,z,.817,.453,1.47,'#398b9c');
      }
      pillow(1.172,.378,1.20,.191,.117,.923,.056,brass);
      for (const z of [1.093,1.316]) pillow(1.219,1.358,z,.044,.269,.063,.021,brass);
      scales(body,kit,side,-.206,.56,2);
      scales(body,kit,side,1.848,2.937,2);
    }
    beam([side*1.12,2.163,2.735],[side*1.31,2.242,2.81],.043,.038,iron);
    pillow(side*1.31,2.044,2.81,.129,.288,.195,.057,rust);
    pane(false,3.111,side*.463,1.582,.878,.749,'#55a2b3');
  }
  pillow(0,.428,3.001,2.138,.781,.193,.094,petrol);
  pillow(0,.441,3.081,2.195,.214,.253,.088,iron);
  pillow(0,.49,3.196,1.508,.095,.06,.025,brass);
  for (let i=0; i<3; i++) pillow(0,.808+i*.126,3.112,.694+i*.135,.069,.062,.025,brass);
  signboard(1,3.122,1.194,'MUE',.044);
}

function buildTrailer(body, kit) {
  const {pillow,pane,exhaust,disc} = kit;
  coachwork(body,kit,trailer);
  for (const side of [-1,1]) {
    if (side<0) {
      for (const z of [-2.461,-1.481]) pane(true,side*1.149,z,1.627,.877,.705,'#398b9c');
    } else {
      pillow(1.134,1.641,-1.964,.108,.703,1.793,.044,iron);
    }
    scales(body,kit,side,-2.889,-1.051,4);
  }
  pillow(0,.426,-2.969,2.138,.787,.198,.096,petrol);
  pillow(0,.418,-3.062,2.195,.226,.257,.094,iron);
  pillow(0,.474,-3.176,1.547,.095,.061,.026,brass);
  pane(false,-3.085,-.027,1.604,1.68,.741,'#398b9c');
  pillow(0,.812,-3.073,1.173,.664,.127,.062,iron);
  for (let i=0; i<4; i++) pillow(0,.893+i*.133,-3.135,.835+i*.061,.066,.081,.028,brass);
  for (const side of [-1,1]) {
    const x = side*.804;
    pillow(x,1.118,-3.075,.252,.397,.072,.031,rust);
    for (const y of [1.21,1.42]) disc(false,-3.116,x,y,.048,.048,enamel,6);
  }
  // Les deux pots restent solidaires de la caisse arrière.
  for (const y of [1.96,2.38]) {
    exhaust([1.145,y,-1.17],[1.18,y+.11,-3.15],.205,'#637888','#ffae52');
    // Le toit ne doit pas apparaître dans les pavillons partiellement encastrés.
    disc(false,-3.115,1.18,y+.108,.181,.181,'#222036',14);
  }
}

module.exports = {
  id: 'mue', name: 'La Mue', width: 2.30, length: 6.32, height: 3.14,
  wheelStyle: 'spoked', wheelRadius: .48, wheelTrack: 1.13,
  headlamp: [.83,1.08,3.122], taillamp: [.84,.94,-3.098],
  axles, jointZ, build, buildTrailer
};
