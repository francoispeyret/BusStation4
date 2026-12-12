const cream = '#fff3ce', ink = '#233653', chrome = '#cbebef';

// Une calotte translucide stylisée et son éclat restent visibles même de dos.
function beacon(body, {glow}, x, z, y) {
  body.rings(x,y,z, [[.205,0,.205], [.205,.063,.205], [.181,.09,.181]], 10, ink);
  glow(() => {
    body.rings(x,y,z, [[.175,.09,.175], [.175,.17,.175], [.14,.248,.14],
      [.088,.28,.088]], 10, '#268aff');
    body.rings(x,y,z, [[.176,.12,.176], [.176,.154,.176]], 10, '#76faff');
    body.ellipse(x,y+.282,z,.083,.083,'#d7ffff',10);
  });
}

// La même cabine de secours porte trois pavillons et trois calandres distincts.
function cab(body, {pillow, beam, pane}, w, l, base, upper, trim, glass) {
  body.shell([[w-.19,.34,l-.23,.22], [w-.06,.50,l-.07,.25], [w,.72,l,.24],
    [w,1.40,l,.24]], base);
  body.shell([[w,1.40,l,.24], [w,1.50,l,.24]], trim);
  body.shell([[w,1.50,l,.24], [w,2.38,l,.24], [w-.05,2.47,l-.06,.26]], upper);
  for (const side of [-1,1]) {
    const z = side*l;
    pillow(0,.413,z,2*w-.15,.255,.24,.084,ink);
    pillow(0,.47,z+side*.096,1.32,.14,.075,.03,trim);
    pane(false,l+.011,side*.475,1.54,.913,.82,glass);
    beam([side*(w-.025),2.26,l-.43], [side*(w+.15),2.19,l-.36], .04,.038,ink);
    pillow(side*(w+.16),1.98,l-.36,.15,.316,.20,.057,trim);
  }
  pillow(0,.795,l,.99,.43,.102,.049,ink);
  for (let i=0; i<3; i++) {
    pillow(0,.85+i*.124,l+.048,.61+i*.093,.051,.035,.015,chrome);
  }
}

function star(body, point, size) {
  const tips = Array.from({length:10}, (_,i) => {
    const radius = size * (i%2 ? .46 : 1);
    return point(radius*Math.sin(i*Math.PI/5), radius*Math.cos(i*Math.PI/5));
  });
  for (let i=0; i<10; i++) body.tri(point(0,0),tips[i],tips[(i+1)%10],cream);
}

const militaire = {
  id: 'militaire', name: 'Bus militaire', width: 2.34, length: 5.91, height: 3.10,
  headlamp: [.87,1.03,2.835], taillamp: [.89,.91,-2.844],
  axles: [-1.78,1.83],
  build(body, kit) {
    const {pillow, pane, sidePanel, sideLetters, endLetters, beam, orb, disc} = kit;
    const leaf = '#92bc4c', khaki = '#5c944f', pine = '#285a53', sand = '#f9cf70';
    cab(body, kit, 1.17, 2.82, leaf, khaki, sand, '#4d8f93');
    body.shell([[1.12,2.45,2.76,.23], [1.19,2.52,2.835,.225],
      [1.11,2.62,2.74,.26], [.97,2.68,2.55,.28]], pine);
    const patches = [
      [[-2.57,1.40],[-2.57,.96],[-2.19,.89],[-1.88,1.08],[-1.59,1.40]],
      [[-1.66,.72],[-1.38,1.21],[-.96,1.40],[-.64,1.4],[-.85,.94],[-1.04,.72]],
      [[-.90,.72],[-.47,1.33],[-.13,1.15],[.02,.72]],
      [[.52,1.40],[.77,.97],[1.12,.90],[1.46,1.40]],
      [[1.14,.72],[1.53,1.14],[1.83,1.25],[2.25,.72]],
      [[1.91,1.40],[2.31,.89],[2.56,.84],[2.56,1.40]]
    ];
    for (const side of [-1,1]) {
      const face = side*1.178;
      for (const [i, patch] of patches.entries()) sidePanel(face,patch,[pine,sand,khaki][i%3]);
      for (const z of [-1.96,-.98,0,.98,1.96]) pane(true,face,z,1.585,.86,.72,'#4c8887');
      for (const z of [-1.78,1.83]) pillow(side*1.156,.955,z,.21,.159,1.19,.065,pine);
      disc(true,side*1.186,-.30,1.055,.33,.33,pine);
      star(body,(u,v)=>[side*1.197,1.055+v,-.30+u],.276);
      sideLetters(side*1.192,.371,1.21,'04',.061,cream);
      pane(false,-2.832,side*.471,1.55,.88,.78,'#467d85');
      for (const z of [-1.88,1.45]) body.box(side*.86,2.666,z,.075,.232,.076,ink);
      pillow(side*.86,2.828,-.21,.094,.10,3.54,.035,sand);
      beam([side*.90,2.61,-2.03],[side*.98,3.042,-2.22],.025,.016,ink);
      orb(side*.98,3.042,-2.22,.056,.056,.056,sand,7);
    }

    // Malle arrière et paquetage sanglé sur la galerie.
    pillow(0,.713,-2.85,1.18,.634,.203,.084,pine);
    pillow(0,1.18,-2.868,1.24,.17,.198,.062,sand);
    for (const x of [-.429,.429]) pillow(x,.83,-2.951,.106,.423,.062,.025,ink);
    endLetters(-2.961,0,1.124,'04',.062,cream);
    disc(false,2.89,0,1.04,.20,.20,pine);
    star(body,(u,v)=>[u,1.04+v,2.899],.171);
    for (const [x,z,w,l,cloth] of [[-.39,-.27,.708,2.45,sand],[.38,-1.02,.706,.95,'#ed8042'],
      [.38,.28,.706,1.48,'#bbda65']]) {
      pillow(x,2.666,z,w,.356,l,.123,cloth);
      for (const sign of [-1,1]) pillow(x,2.702,z+sign*l*.265,w+.015,.351,.095,.032,pine);
    }
    star(body,(u,v)=>[u,2.684,1.956+v],.434);
  }
};

const crs = {
  id: 'crs', name: 'Bus CRS', width: 2.26, length: 5.71, height: 2.96,
  headlamp: [.86,1.01,2.721], taillamp: [.87,.94,-2.724],
  axles: [-1.73,1.77],
  build(body, kit) {
    const {pane, sidePanel, endPanel, sideLetters, endLetters, pillow} = kit;
    const navy = '#2c478e', blue = '#476ec1', white = '#fffaf0', gold = '#ffcb54';
    const tricolor = ['#2678e5',white,'#ff4e67'];
    cab(body,kit,1.13,2.70,navy,ink,white,'#4783b7');
    body.shell([[1.08,2.44,2.64,.24], [1.16,2.52,2.73,.26],
      [1.12,2.605,2.68,.275], [.963,2.672,2.46,.33]], blue);
    for (const side of [-1,1]) {
      sidePanel(side*1.138,[[-2.46,1.08],[2.46,1.08],[2.46,1.49],[-2.46,1.49]],white);
      sideLetters(side*1.149,-.30,1.43,'CRS',.059,navy);
      for (const [i,color] of tricolor.entries()) {
        const z = -1.32+(i-1)*.233*side;
        sidePanel(side*1.151,[[z-.37,.85],[z-.137,.85],[z+.26,1.498],[z+.027,1.498]],color);
      }
      for (const z of [-1.96,-.98,0,.98,1.96]) {
        pane(true,side*1.139,z,1.575,.881,.772,'#4381b2');
        if (z < 1.96) {
          for (const dz of [-.186,.186]) body.box(side*1.161,1.599,z+dz,.032,.707,.046,ink);
          body.box(side*1.176,1.84,z,.022,.046,.83,chrome);
        }
      }
      pane(false,-2.711,side*.45,1.566,.855,.79,'#4378a4');
      for (const z of [-1.98,1.88]) beacon(body,kit,side*.738,z,2.67);
      pillow(0,2.64,side*1.93,1.125,.143,.33,.066,white);
      pillow(side*.427,2.655,-.035,.74,.214,1.79,.088,navy);
      for (const z of [-.45,-.151,.148,.447]) body.box(side*.427,2.868,z,.46,.017,.106,blue);
    }
    pillow(0,1.104,-2.70,1.832,.41,.054,.025,white);
    endLetters(-2.738,0,1.46,'CRS',.061,navy);
    for (const [i,color] of tricolor.entries()) {
      pillow((i-1)*.35,.785,-2.71,.35,.15,.056,.023,color);
    }
    // Écusson tricolore sur le nez.
    endPanel(2.778,[[-.235,1.30],[.235,1.30],[.21,1.015],[0,.858],[-.21,1.015]],gold);
    for (const [i,color] of tricolor.entries()) {
      const x = (.5-i)*.12;
      endPanel(2.785,[[x,1.25],[x+.12,1.25],[x+.12,.93+Math.abs(x+.12)*.72],
        [x,.93+Math.abs(x)*.72]],color);
    }
  }
};

const pompier = {
  id: 'pompier', name: 'Bus pompier', width: 2.32, length: 5.86, height: 2.99,
  headlamp: [.87,1.07,2.838], taillamp: [.89,.90,-2.856],
  axles: [-1.77,1.81],
  build(body, kit) {
    const {pillow, pane, endPanel, sideLetters, endLetters, disc, glow} = kit;
    const red = '#ff493b', dark = '#a42344', yellow = '#ffdf46';
    cab(body,kit,1.16,2.82,red,red,cream,'#4486ab');
    body.shell([[1.10,2.438,2.76,.23], [1.18,2.50,2.84,.23],
      [1.12,2.586,2.76,.28], [.976,2.625,2.60,.32]], cream);
    for (const side of [-1,1]) {
      pillow(side*1.163,.973,0,.053,.105,5.08,.023,yellow);
      for (const z of [1.169,2.092]) pane(true,side*1.169,z,1.563,.856,.796,'#4e8cab');
      for (const z of [-2.008,.052]) {
        pillow(side*1.167,1.105,z,.107,1.273,.961,.05,dark);
        pillow(side*1.208,1.168,z,.077,1.156,.861,.035,'#7494ac');
        for (let i=0; i<6; i++) body.box(side*1.243,1.202+i*.179,z,.025,.13,.78,chrome);
        pillow(side*1.267,1.264,z,.06,.093,.373,.027,ink);
      }
      // Tambour et raccord du tuyau, entre les rideaux métalliques.
      for (const [i,[r,color]] of [[.529,dark],[.474,cream],[.391,'#ff8b38'],[.298,red],
        [.222,'#ffac49'],[.15,ink],[.093,chrome]].entries()) {
        disc(true,side*(1.203+i*.01),-.976,1.757,r,r,color,16);
      }
      pillow(side*1.232,1.25,-.637,.133,.546,.124,.05,yellow);
      pillow(side*1.18,1.049,1.536,.075,.392,.603,.034,dark);
      sideLetters(side*1.227,1.536,1.384,'18',.056,cream);
      for (let row=0; row<4; row++) {
        const y = 1.043+row*.324;
        endPanel(-2.831,[[0,y+.23],[side*.958,y],[side*.958,y+.179],[0,y+.409]],yellow);
      }
      pillow(side*.715,2.618,-.313,.433,.248,3.377,.094,red);
      pillow(side*.297,2.717,-.54,.118,.15,3.963,.051,ink);
      beacon(body,kit,side*.718,-2.29,2.626);
    }
    pillow(0,1.493,-2.84,1.831,.465,.083,.039,dark);
    endLetters(-2.891,0,1.858,'POMPIERS',.052,cream);
    pillow(0,1.158,2.854,.493,.314,.11,.053,dark);
    endLetters(2.919,0,1.426,'18',.044,cream);
    for (const z of [-1.98,1.04]) pillow(0,2.606,z,.804,.131,.21,.06,dark);
    for (let i=0; i<11; i++) body.box(0,2.765,-2.34+i*.358,.514,.074,.098,chrome);
    pillow(0,2.61,1.961,1.852,.124,.445,.059,ink);
    glow(() => {
      for (const side of [-1,1]) {
        pillow(side*.56,2.716,1.961,.621,.211,.353,.088,'#328fff');
        pillow(side*.56,2.906,1.961,.472,.027,.207,.01,'#79dfff');
        body.box(side*.56,2.814,2.138,.39,.042,.008,'#92eeff');
      }
      pillow(0,2.716,1.961,.506,.207,.353,.078,'#b3fcff');
    });
  }
};

module.exports = [militaire, crs, pompier];
