// Les cinq lignes historiques conservent leur châssis BS3. Les accessoires
// emploient le même repère que les caisses (en mètres, +Z vers l'avant).
const ink = '#202941', cream = '#fff0c8', glass = '#347fa6', honey = '#ffae32';
const signs = [-1, 1];

function windows({pane}, x, start, end, count, y, h, color = glass) {
  const pitch = (end-start)/count;
  for (let i = 0; i < count; i++) pane(true, x, start+(i+.5)*pitch, y, pitch-.075, h, color);
}

function mirrors({beam, pillow}, x, y, z, color) {
  for (const s of signs) {
    beam([s*x,y+.12,z], [s*(x+.205),y+.06,z+.05], .038, .034, ink);
    pillow(s*(x+.21), y-.14, z+.04, .135, .30, .175, .058, color);
    pillow(s*(x+.21), y-.10, z-.044, .108, .22, .028, .012, ink);
  }
}

// Les deux pans remontent légèrement aux extrémités de la calandre.
function grille({endPanel}, z, y, width, color) {
  for (const s of signs) endPanel(z, [[0,y],[s*width,y+.10],
    [s*(width-.04),y+.003],[0,y-.068]], color);
}

function bumper({pillow}, z, width, color) {
  pillow(0,.438,z,width,.218,.204,.088,color);
  for (const s of signs) pillow(s*width*.34,.464,z,.112,.166,.233,.038,ink);
}

function peaks({sidePanel, disc}, x) {
  const s = Math.sign(x);
  disc(true,x,-.53,1.22,.19,.19,honey);
  for (const [pos, width, height, color, shade, depth] of [
    [-.42,.70,.53,'#10c4b8','#77e7c7',.006], [.25,.84,.71,'#164777','#217bb0',.016]
  ]) {
    const draw = (points, lift, paint) => sidePanel(x+s*(depth+lift),
      points.map(([u,v]) => [pos+width*u,.68+height*v]), paint);
    draw([[-1,0],[0,1],[1,0]],0,color);
    draw([[0,1],[0,0],[1,0]],.004,shade);
    for (const d of signs) draw([[0,1],[d*.44,.56],[0,.69]],.008,cream);
  }
}

// Le premier sort occupe la pointe avant. La vue place les icônes à partir
// de ces mêmes plateaux, dans l’ordre de la file.
const alpinSlots = [
  {x: 0, y: 3.18, z: .79, radius: .54},
  {x: -.512, y: 3.18, z: -.85, radius: .455},
  {x: .512, y: 3.18, z: -.85, radius: .455}
];

function alpin(body, kit) {
  const red = '#eb4240', berry = '#a12946', gold = '#ffb439';
  const {pillow, pane, signboard, disc} = kit;
  body.shell([[.95,.32,2.38,.29],[1.13,.46,2.57,.34],[1.18,.65,2.61,.34]],berry);
  body.shell([[1.18,.65,2.61,.34],[1.18,1.45,2.61,.34]],red);
  body.shell([[1.18,1.45,2.61,.34],[1.198,1.50,2.63,.37],[1.17,1.57,2.60,.36]],gold);
  body.shell([[1.17,1.57,2.60,.36],[1.17,2.48,2.60,.36],[1.12,2.66,2.55,.34]],cream);
  body.shell([[1.12,2.63,2.55,.34],[1.15,2.70,2.57,.36],[1.06,2.84,2.45,.42],
    [.88,2.91,2.26,.46]],'#ffe0a6');
  for (const s of signs) {
    windows(kit, s*1.178,-2.16,2.16,4,1.62,.87);
    peaks(kit, s*1.19);
    pane(false,s*2.613,0,1.61,1.736,.89,glass);
    pillow(0,1.63,s*2.634,.058,.86,.036,.012,ink);
    pillow(0,2.47,s*2.54,.87,.318,.222,.085,red);
    signboard(s,s*2.663,2.485,'03',.039);
    bumper(kit,s*2.60,2.14,cream);
    disc(false,2.623,s*.83,1.34,.097,.051,honey);
    pillow(s*.75,2.905,0,.074,.15,2.51,.031,ink);
    pillow(s*.75,3.015,0,.096,.057,2.56,.022,cream);
  }
  grille(kit,2.626,1.03,.405,berry);
  for (const s of signs) {
    kit.endPanel(2.64,[[0,1.21],[s*.34,1.27],[s*.30,1.20],[0,1.15]],cream);
    kit.endPanel(-2.627,[[s*.34,1.13],[s*.562,1.35],[s*.71,1.13]],cream);
  }
  signboard(-1,-2.632,.774,'ALPES',.037);
  mirrors(kit,1.15,1.98,1.92,red);
  // Galerie à claire-voie et socles biseautés à filet doré.
  for (let i = -2; i <= 2; i++) body.box(0,2.96,i*.55,1.54,.062,.083,ink);
  for (const {x,y,z,radius: r} of alpinSlots) {
    body.rings(x,y,z,[[.9*r,-.17,.9*r],[r,-.14,r],[r,-.096,r]],20,ink);
    body.rings(x,y,z,[[r,-.096,r],[r,-.066,r],[.94*r,-.052,.94*r]],20,gold);
    body.rings(x,y,z,[[.91*r,-.052,.91*r],[.91*r,-.028,.91*r],[.86*r,-.012,.86*r]],20,ink);
    body.rings(x,y,z,[[.86*r,-.012,.86*r],[.84*r,0,.84*r]],20,'#15455f');
  }
}

function lagon(body, kit) {
  const mint = '#0aceb5', teal = '#037e91', melon = '#ff6750';
  const {pillow, pane, endPanel, sidePanel, disc} = kit;
  body.shell([[.83,.32,1.70,.31],[1.03,.49,1.90,.43],[1.08,.72,1.96,.43]],teal);
  body.shell([[1.08,.72,1.96,.43],[1.08,1.40,1.96,.43]],mint);
  body.shell([[1.08,1.40,1.96,.43],[1.07,1.53,1.95,.43],[1.07,2.13,1.95,.43]],cream);
  body.shell([[1.07,2.13,1.95,.43],[1.095,2.22,1.97,.46],
    [.98,2.36,1.85,.49],[.80,2.42,1.67,.51]],'#ffdd94');
  for (const s of signs) {
    windows(kit,s*1.078,-1.55,1.55,3,1.48,.65,'#257baa');
    // La ligne d'écume contourne le soleil et rejoint le passage de roue.
    const x = s*1.09;
    disc(true,x,.945,1.185,.18,.18,honey);
    const crest = [[-1.42,1.06,1.15],[-.81,1.17,1.31],[-.46,1.05,1.23],
      [-.09,.90,1.10],[.23,.94,1.12],[.57,1.16,1.26],[.74,1.115,1.14]];
    for (let i=1; i<crest.length; i++) {
      const [a,b,c] = crest[i-1], [d,e,f] = crest[i];
      sidePanel(x,[[a,b],[d,e],[d,f],[a,c]],cream);
      sidePanel(x,[[a,b],[a,b-.07],[d,e-.07],[d,e]],teal);
    }
    pane(false,s*1.964,0,1.465,1.432,.656,'#267ea1');
    pillow(0,1.49,s*1.982,.06,.612,.029,.012,cream);
    endPanel(s*1.972,[[-.64,1.426],[.64,1.426],[.23,1.103],[0,1.02],[-.23,1.103]],cream);
    disc(false,s*1.984,0,1.19,.168,.168,teal);
    disc(false,s*1.992,0,1.19,.125,.125,honey);
    bumper(kit,s*1.92,1.97,cream);
    pillow(0,2.417,s*.63,1.45,.092,.13,.04,teal);
  }
  grille(kit,1.983,.886,.28,teal);
  kit.signboard(-1,-1.978,.728,'SURF',.036);
  mirrors(kit,1.05,1.81,1.32,melon);
  // Longboard à pointe relevée et dérive corail.
  body.rings(0,2.5,0,[[.39,0,1.52],[.451,.074,1.63],[.39,.133,1.54]],16,melon);
  body.box(0,2.632,0,.076,.011,2.94,cream);
  for (const z of [-.68,.64]) {
    body.box(0,2.641,z,.699,.014,.142,cream);
    body.box(0,2.641,z+.106,.628,.014,.064,teal);
  }
  for (const s of signs) {
    body.quad([s*.037,2.629,-1.33],[s*.014,2.78,-1.31],
      [s*.014,2.78,-1.23],[s*.037,2.629,-.94],teal);
  }
  body.quad([-.037,2.629,-1.33],[.037,2.629,-1.33],[.014,2.78,-1.31],[-.014,2.78,-1.31],mint);
  body.quad([-.037,2.629,-.94],[.037,2.629,-.94],[.014,2.78,-1.23],[-.014,2.78,-1.23],mint);
  body.quad([-.014,2.78,-1.31],[.014,2.78,-1.31],[.014,2.78,-1.23],[-.014,2.78,-1.23],teal);
}

function ecolier(body, kit) {
  const yellow = '#ffbf27', orange = '#fa791e', red = '#ee3048';
  const {pillow, pane, signboard, disc} = kit;
  const cab = -.54;
  body.shell([[.94,.34,2.85,.29],[1.13,.53,3.01,.26],[1.15,.84,3.04,.26],
    [1.15,1.22,3.04,.26]],orange);
  body.shell([[1.15,1.22,2.50,.26],[1.15,2.56,2.50,.26],[1.10,2.72,2.46,.30]],yellow,cab);
  body.shell([[1.15,2.63,2.515,.29],[1.12,2.8,2.46,.36],[.97,2.922,2.35,.37],
    [.76,2.96,2.24,.39]],'#ffda5a',cab);
  // Capot court à joues saillantes, deux ailes et calandre rayée.
  body.shell([[.91,1.20,.60,.21],[.84,1.45,.57,.22],[.64,1.55,.47,.23]],yellow,2.43);
  pillow(0,.709,3.046,.99,.624,.126,.055,ink);
  for (let i=-2; i<=2; i++) pillow(i*.16,.787,3.114,.061,.46,.046,.017,'#ffc056');
  for (const s of signs) {
    windows(kit,s*1.161,-2.80,1.73,5,1.675,.841);
    pillow(s*.982,1.014,2.402,.37,.31,.932,.13,yellow);
    for (const y of [1.025,1.287,1.46])
      body.box(s*1.152,y,cab,.04,.085,4.52,ink);
    // Panneau octogonal sur les doubles liserés noirs.
    disc(true,s*1.181,.849,1.274,.339,.339,cream,8);
    disc(true,s*1.189,.849,1.274,.292,.292,red,8);
    pillow(s*1.199,1.226,.849,.023,.09,.374,.01,cream);
    bumper(kit,s*3.024,2.21,ink);
    const end = s>0 ? 1.96 : -3.04;
    pane(false,end+s*.014,0,1.677,1.846,.84,glass);
    pillow(0,1.702,end+s*.038,.068,.784,.04,.017,ink);
    pillow(0,2.474,end-s*.048,1.835,.367,.192,.075,orange);
    signboard(s,end+s*.063,2.486,'ECOLE',.047);
    for (const d of signs) {
      for (const [x,color] of [[.587,honey],[.785,red]]) {
        disc(false,end+s*.058,d*x,2.66,.102,.102,ink);
        disc(false,end+s*.067,d*x,2.66,.078,.078,color);
      }
    }
  }
  for (const z of [-1.76,-.88,.46,1.34]) pillow(0,2.94,cab+z,1.49,.062,.105,.024,orange);
  pillow(0,2.96,-.66,.78,.09,.58,.04,yellow);
  pillow(0,.69,-3.04,1.01,.94,.096,.043,ink);
  pillow(0,.73,-3.089,.92,.86,.036,.016,yellow);
  pillow(.277,1.232,-3.116,.215,.067,.058,.024,ink);
  signboard(-1,-3.132,.904,'04',.043);
  mirrors(kit,1.14,2.04,1.59,ink);
}

function sparkle(panel, plane, x, y, r, color) {
  for (const s of signs) panel(plane, [[x,y+r],[x+s*r*.265,y+r*.24],[x+s*r,y],
    [x+s*r*.265,y-r*.24],[x,y-r]],color);
}

function nocturne(body, kit) {
  const purple = '#642db3', dusk = '#272156', lilac = '#9b5ed9', star = '#ffda61';
  const {pillow, pane, signboard, sidePanel, endPanel} = kit;
  body.shell([[.89,.32,3.25,.25],[1.15,.54,3.43,.34],[1.20,.71,3.48,.35]],dusk);
  body.shell([[1.20,.71,3.48,.35],[1.20,1.33,3.48,.35]],purple);
  body.shell([[1.20,1.33,3.48,.35],[1.20,1.49,3.48,.35],[1.20,2.36,3.20,.40],
    [1.12,2.56,3.04,.43]],dusk);
  body.shell([[1.12,2.56,3.04,.43],[1.14,2.638,3.05,.44],[.96,2.73,2.94,.44],
    [.81,2.76,2.78,.44]],lilac);
  for (const s of signs) {
    windows(kit,s*1.209,-2.827,2.827,6,1.539,.81,'#5459a9');
    // Les deux traînées de la comète se rejoignent près du nez.
    for (const [dy, color] of [[0,'#ff6c9d'], [.13,star]]) {
      const curve = [[-3.10,.81,.005],[-1.42,.97,.094],[.04,1.24,.098],[1.75,1.18,.047]];
      for (let i=1; i<curve.length; i++) {
        const [u,y,h] = curve[i-1], [v,t,k] = curve[i];
        sidePanel(s*1.211,[[u,y+dy],[v,t+dy],[v,t+k+dy],[u,y+h+dy]],color);
      }
    }
    for (const [z,y,r] of [[1.99,1.238,.247],[1.42,.927,.092],[-1.58,1.312,.120],
      [-1.18,1.394,.065],[-2.23,1.288,.085],[-.34,.961,.143]])
      sparkle(sidePanel,s*1.225,z,y,r,star);
    // Le pare-brise suit la pente de la ceinture vitrée.
    const start = body.data.length;
    pane(false,s*3.492,0,1.515,1.742,.836,'#385496');
    for (let i=start; i<body.data.length; i+=6) body.data[i+2] -= s*(body.data[i+1]-1.49)*.28/.87;
    bumper(kit,s*3.438,2.197,lilac);
    grille(kit,s*3.496,1.144,.642,star);
    sparkle(endPanel,s*3.505,0,1.275,.171,cream);
  }
  mirrors(kit,1.19,1.91,2.757,lilac);
  signboard(-1,-3.506,.735,'NUIT',.041);
  // Lanterneaux bleutés sous un ciel violet, avec un croissant de lune en relief.
  for (const z of [-1.88,-.58,.72]) {
    pillow(0,2.752,z,1.436,.10,1.152,.047,dusk);
    pillow(0,2.839,z,1.266,.065,.982,.031,'#5772c9');
  }
  for (let j=0; j<12; j++) {
    const moon = (i, inner) => {
      const angle = Math.PI*(.28+1.44*i/12);
      return [.384*Math.cos(angle)+(inner ? .225*Math.sin(i*Math.PI/12) : 0),
        2.914, -1.88+.384*Math.sin(angle)];
    };
    const a=moon(j,false), b=moon(j+1,false);
    if (j>0) body.tri(a,b,moon(j,true),star);
    if (j<11) body.tri(b,moon(j+1,true),moon(j,true),star);
  }
  pillow(0,2.745,2,1.462,.235,1.057,.097,'#c4a4fd');
  for (let i=-2; i<=2; i++) body.box(0,2.98,2+i*.146,1.052,.008,.072,dusk);
}

function imperiale(body, kit) {
  const blue = '#2551b0', sky = '#188fd3', coral = '#ff4858';
  const {pane, pillow, disc, signboard} = kit;
  body.shell([[.94,.32,2.66,.29],[1.145,.53,2.808,.305],[1.17,.71,2.84,.311],
    [1.17,2.15,2.84,.311]],blue);
  body.shell([[1.17,2.15,2.84,.311],[1.189,2.206,2.855,.326],[1.189,2.312,2.855,.326],
    [1.161,2.365,2.828,.306]],honey);
  body.shell([[1.161,2.365,2.828,.306],[1.161,3.548,2.828,.306]],sky);
  body.shell([[1.161,3.548,2.828,.306],[1.192,3.634,2.851,.346],
    [1.134,3.795,2.802,.351],[.975,3.94,2.632,.392],[.737,3.96,2.417,.415]],cream);
  for (const s of signs) {
    windows(kit,s*1.18,-2.50,2.50,5,1.303,.754);
    windows(kit,s*1.172,-2.50,2.50,5,2.512,.939,'#30609d');
    for (const [y,z,h] of [[1.306,2.852,.75],[2.507,2.841,.947]]) {
      pane(false,s*z,0,y,1.808,h,glass);
      pillow(0,y+.024,s*(z+.019),.073,h-.048,.042,.016,cream);
    }
    // Cocarde et double filet du réseau impérial.
    for (const y of [.835,1.074]) body.box(s*1.18,y,0,.034,.064,5.02,honey);
    disc(true,s*1.211,-.33,1.02,.351,.351,cream,16);
    disc(true,s*1.218,-.33,1.02,.278,.278,coral,16);
    pillow(s*1.228,.932,-.33,.034,.162,.854,.014,ink);
    kit.sideLetters(s*1.255,-.33,1.074,'03',.024,cream);
    bumper(kit,s*2.801,2.17,cream);
    signboard(s,s*2.869,.836,'BS3',.043);
    pillow(0,3.406,s*2.775,.872,.344,.234,.085,blue);
    signboard(s,s*2.907,3.435,'03',.042);
    for (const d of signs) {
      kit.endPanel(s*2.876,[[0,2.384],[d*.30,2.437],[d*.252,2.21],[0,2.182]],cream);
      kit.endPanel(s*2.882,[[0,2.564],[d*.133,2.327],[0,2.28]],cream);
    }
    disc(false,s*2.889,0,2.315,.06,.06,coral,8);
  }
  // La vue de poursuite lit aussi la cocarde de la ligne sur le toit.
  body.ellipse(0,3.965,-.48,.67,.70,coral,16);
  body.ellipse(0,3.971,-.48,.45,.48,cream,16);
  body.box(0,3.977,-.48,1.45,.013,.345,blue);
  for (const z of [-1.72,.80,1.38]) pillow(0,3.945,z,1.26,.045,.081,.021,'#ffc862');
  mirrors(kit,1.145,1.68,2.292,honey);
}

module.exports = {
  alpin: {build: alpin, accent: '#fc5841', spellSlots: alpinSlots},
  lagon: {build: lagon, accent: '#0bc3aa'},
  ecolier: {build: ecolier, accent: honey},
  nocturne: {build: nocturne, accent: '#bb72ed'},
  imperiale: {build: imperiale, accent: '#4183db'}
};
