const axles = [-1.50, 1.53];
const wheelRadius = .49;
const yellow = '#ffbd33', ochre = '#f0852d', rust = '#c75237';
const iron = '#423c50', steel = '#8ea4b0', edge = '#fff0c1';

// Garde-boue indépendant de la roue en acier.
function wheelArch(body, side, axleZ) {
  const point = (angle, radius, x) => [
    side*x, wheelRadius + radius * Math.sin(angle), axleZ + radius * Math.cos(angle)
  ];
  for (let facet=0; facet<8; facet++) {
    const a = facet * Math.PI / 8, b = (facet + 1) * Math.PI / 8;
    body.quad(point(a,.528,1.30),point(a,.639,1.30),point(b,.639,1.30),point(b,.528,1.30),iron);
    body.quad(point(a,.639,1.30),point(a,.681,1.254),point(b,.681,1.254),point(b,.639,1.30),steel);
    body.quad(point(a,.681,1.254),point(a,.681,.955),point(b,.681,.955),point(b,.681,1.254),iron);
  }
}

// Quatre panneaux récupérés, des boulons de tailles lisibles et des éclats de peinture francs.
function plate({sidePanel,disc}, side, start, end, color) {
  const x = side*1.169;
  sidePanel(x,[[start,1.211],[start+.09,1.118],[end-.07,1.156],[end,1.226],
    [end-.035,1.586],[start+.02,1.562]],color);
  for (const [z,y] of [[start+.111,1.256],[end-.131,1.455]]) {
    disc(true,x+side*.012,z,y,.053,.053,iron,6);
    disc(true,x+side*.017,z,y+.008,.035,.035,edge,6);
  }
  sidePanel(x+side*.01,[[start+.14,1.562],[start+.30,1.468],[start+.46,1.572]],rust);
}

function roof(body, {pillow}) {
  for (const side of [-1,1]) {
    for (const [i,z] of [-1.32,0,1.32].entries()) {
      pillow(side*.445,2.526,z,.866,.119,1.27,.052,
        [yellow,ochre,rust][(i+Number(side>0))%3]);
    }
    // Doubles rangées de dents de métal à bouts tronqués et collerettes.
    for (const [z,h] of [[-1.68,.37],[-.586,.524],[.586,.524],[1.68,.37]]) {
      const x = side*.897;
      body.rings(x,2.522,z,[[.202,0,.225],[.21,.084,.242],[.184,.15,.198]],8,iron);
      body.rings(x,2.661,z,[[.168,0,.182],[.163,h*.22,.166,side*.02,-.027],
        [.057,h*.88,.069,side*.066,-.113],[.025,h*.96,.026,side*.071,-.118]],7,edge);
    }
  }
  pillow(0,2.629,.125,1.07,.152,1.48,.071,iron);
  for (let row=0; row<5; row++) pillow(0,2.756,-.334+row*.233,.814,.087,.134,.034,steel);
}

function build(body, kit) {
  const {pillow, pane, sidePanel, endPanel, signboard, sideLetters, exhaust, beam} = kit;
  body.shell([[.825,.30,2.055,.15],[.969,.485,2.21,.163],[.969,1.14,2.257,.16]],iron);
  body.shell([[1.045,1.04,2.22,.184],[1.15,1.166,2.31,.209],[1.15,1.60,2.31,.209]],yellow);
  body.shell([[1.15,1.60,2.31,.209],[1.15,2.355,2.31,.209],[1.077,2.46,2.24,.226]],ochre);
  body.shell([[1.15,2.36,2.31,.209],[1.189,2.445,2.361,.217],
    [1.105,2.524,2.26,.232],[.946,2.573,2.097,.275]],iron);
  for (const side of [-1,1]) {
    for (const axle of axles) wheelArch(body,side,axle);
    for (const [start,end,color] of [[-2.067,-1.067,ochre],[-1.028,-.076,'#ffd978'],
      [-.033,.93,ochre],[.97,2.06,'#ffcb48']]) {
      if (side===1 && start===-.033) continue;
      plate(kit,side,start,end,color);
    }
    pillow(side*1.025,.472,-.427,.267,.657,.815,.09,rust);
    if (side<0) pillow(side*1.025,.486,.404,.268,.646,.78,.09,ochre);
    for (const z of [-1.565,-.565,.435,1.472]) {
      if (side===1 && z===.435) continue;
      pane(true,side*1.16,z,1.608,.924,.718,'#447786');
    }
    // Un numéro de course au pochoir et deux attaches, sous le vitrage.
    sideLetters(side*1.186,-.429,.984,'04',.072,edge);
    for (const z of [-1.058,.936]) {
      pillow(side*1.156,1.494,z,.122,.878,.101,.042,iron);
      pillow(side*1.175,1.47,z,.146,.199,.152,.04,steel);
    }
    beam([side*1.107,2.13,1.931],[side*1.306,2.22,2.038],.038,.036,iron);
    pillow(side*1.306,2.025,2.038,.132,.271,.175,.057,rust);
    pane(false,2.32,side*.494,1.545,.946,.762,'#4e8393');
    // La bouche et l'axe des deux pots servent aussi au montage des fumées.
    pillow(side*.84,.542,-2.323,.489,.937,.307,.106,iron);
    exhaust([side*.84,1.21,-2.31],[side*.84,2.88,-2.65],.234,'#7d849b','#ffad50');
    pillow(side*.84,.663,-2.417,.415,.496,.141,.064,rust);
  }
  pillow(1.138,.467,.44,.116,1.877,.90,.056,iron);
  for (const z of [.227,.653]) {
    pillow(1.178,.55,z,.064,1.718,.393,.029,ochre);
    pane(true,1.219,z,1.186,.323,1.056,'#518391');
    sidePanel(1.218,[[z-.153,.667],[z+.151,.771],[z+.151,.947],[z-.153,.841]],yellow);
  }
  pillow(1.168,.405,.44,.205,.117,.92,.05,steel);

  pillow(0,.841,2.273,1.163,.595,.164,.081,iron);
  for (let i=0; i<3; i++) pillow(0,.947+i*.137,2.343,.767+i*.1,.074,.081,.031,steel);
  signboard(1,2.367,1.319,'04',.044);
  for (const sign of [-1,1]) {
    pillow(0,.389,sign*2.293,2.228,.321,.315,.112,iron);
    for (const x of [-.805,.805]) pillow(x,.375,sign*2.407,.231,.356,.169,.062,steel);
    for (let i=-2; i<=2; i++) {
      const x = i*.249;
      endPanel(sign*2.456,[[x-.149,.47],[x-.027,.47],[x+.123,.633],[x+.001,.633]],yellow);
    }
  }

  pane(false,-2.321,0,1.626,1.354,.687,'#457683');
  pillow(0,1.818,-2.356,1.356,.074,.055,.025,iron);
  pillow(0,.619,-2.305,1.275,1.018,.205,.095,rust);
  endPanel(-2.413,[[-.538,.727],[.07,.715],[.202,1.011],[.05,1.523],[-.542,1.525]],ochre);
  endPanel(-2.415,[[.115,.731],[.532,.803],[.526,1.489],[.084,1.477],[.238,1.011]],yellow);
  signboard(-1,-2.427,.913,'BLOC',.053);
  for (const x of [-.451,.451]) {
    for (const y of [.839,1.389]) kit.disc(false,-2.427,x,y,.054,.054,edge,6);
  }
  roof(body,kit);
}

module.exports = {
  id: 'bloc', name: 'Le Bloc', width: 2.30, length: 5.33, height: 3.17,
  wheelStyle: 'solid', wheelRadius, wheelTrack: 1.14,
  headlamp: [.88,1.18,2.335], taillamp: [.84,.91,-2.50], axles, build
};
