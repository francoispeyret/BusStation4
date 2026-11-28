function roofBeacon(body, glow, x, z, y, width) {
  body.box(x, y, z, width+.13, .066, .25, '#2b3b49');
  glow(() => {
    body.box(x, y+.066, z, width, .084, .18, '#4697ff');
    body.box(x, y+.151, z, width*.68, .017, .13, '#a5dcff');
  });
}

const militaire = {
  id: 'militaire', name: 'Bus militaire', width: 2.34, length: 5.91, height: 3.10,
  headlamp: [.87,1.03,2.835], taillamp: [.89,.91,-2.844],
  axles: [-1.78,1.83],
  build(body, {pane, sidePanel, endPanel, sideLetters, endLetters, beam}) {
    const olive = '#797e55', dark = '#383e35', canvas = '#b7ad7c';
    body.shell([[.94,.42,2.49,.16], [1.17,.63,2.82,.25], [1.17,1.49,2.82,.24]], olive);
    body.shell([[1.17,1.49,2.82,.24], [1.17,2.38,2.82,.23],
      [1.07,2.61,2.72,.26], [.94,2.70,2.56,.31]], '#62694d');
    const camoColors = ['#464f40', '#a19367', '#5b573f'];
    const patches = [
      [[-2.54,.65],[-1.91,.67],[-1.61,.94],[-1.90,1.25],[-2.38,1.39],[-2.54,1.26]],
      [[-1.75,1.49],[-1.49,1.09],[-1.07,.88],[-.65,1.13],[-.42,1.47]],
      [[-1.26,.64],[-.50,.64],[-.58,.84],[-.91,1.00]],
      [[-.55,1.49],[.18,1.48],[.43,1.19],[.19,.94],[-.20,1.08]],
      [[.12,.65],[.83,.65],[1.07,.89],[.79,1.21],[.50,1.06]],
      [[.75,1.50],[1.37,1.17],[1.88,1.37],[2.03,1.50]],
      [[1.71,.64],[2.47,.65],[2.55,.92],[2.38,1.12],[1.94,.96]]
    ];
    for (const side of [-1, 1]) {
      const face = side*1.174;
      for (const [i, patch] of patches.entries()) {
        const points = side === 1 ? patch : patch.map(([z, y]) => [-z,y+.01]);
        sidePanel(face, points, camoColors[i%camoColors.length]);
      }
      for (const z of [-2.04,-1.22,-.40,.42,1.24,2.06]) {
        body.box(side*1.171,1.61,z,.047,.64,.758,dark);
        pane(true, side*1.199,z,1.70,.66,.46,'#7c9390');
        body.box(side*1.203,1.71,z,.026,.058,.66,'#515949');
      }
      for (const z of [-1.78,1.83]) {
        body.box(side*1.14,.792,z,.15,.102,1.15,dark);
        body.box(side*1.204,.65,z,.066,.155,.98,'#696857');
      }
      for (const z of [-1.65,1.68]) {
        body.box(side*.94,2.66,z,.057,.24,.047,dark);
      }
      body.box(side*.94,2.83,0,.053,.047,3.40,dark);
      sideLetters(side*1.180,-.60,1.30,'04',.043,'#dfd4a7');
      pane(false, 2.83,side*.47,1.62,.87,.62,'#829690');
      body.box(side*.87,.53,2.83,.47,.17,.21,dark);
      body.box(side*.87,.53,-2.84,.47,.16,.19,dark);
      pane(false, -2.832,side*.49,1.68,.78,.51,'#5c7470');
      beam([side*.89,2.72,-1.70],[side*.95,3.09,-1.88],.015,.009,'#2a3832');
    }
    body.box(0,.73,2.833,1.23,.61,.047,dark);
    for (let i = 0; i < 6; i++) body.box(0,.78+i*.087,2.865,1.14,.031,.044,'#94947a');
    body.box(0,.62,-2.83,1.36,.89,.13,'#4c513d');
    body.box(0,.84,-2.91,1.08,.48,.075,'#383c33');
    endPanel(-2.951, [[-.44,1.21],[.38,1.24],[.42,1.03],[-.41,1.02]], '#656d4d');
    endLetters(-2.96,0,1.20,'04',.032,'#e3d5aa');
    for (const [x,z,w,l] of [[-.43,-.31,.70,1.08],[.35,-1.12,.82,.70],[.35,.33,.75,1.46]]) {
      body.box(x,2.69,z,w,.24,l,'#746952');
      body.box(x,2.92,z,w+.04,.055,l+.035,canvas);
      for (const offset of [-.28,.28]) body.box(x,2.70,z+l*offset,w+.053,.29,.049,'#494939');
    }
  }
};

const crs = {
  id: 'crs', name: 'Bus CRS', width: 2.26, length: 5.71, height: 2.96,
  headlamp: [.86,1.01,2.721], taillamp: [.87,.94,-2.724],
  axles: [-1.73,1.77],
  build(body, {pane, endPanel, sideLetters, endLetters, glow}) {
    const navy = '#273d61', blue = '#3c557a', steel = '#738293', white = '#dce6ed';
    body.shell([[.96,.35,2.51,.19], [1.13,.62,2.70,.25], [1.13,1.59,2.70,.25]], navy);
    body.shell([[1.13,1.59,2.70,.25], [1.13,2.34,2.70,.25],
      [1.05,2.61,2.54,.27], [.94,2.77,2.45,.24]], blue);
    for (const side of [-1, 1]) {
      body.box(side*1.133,1.08,0,.020,.31,4.88,white);
      sideLetters(side*1.148,-.41,1.341,'CRS',.045,'#263459');
      for (const [i, color] of ['#2e59a9','#f3f2ef','#d84f51'].entries()) {
        body.box(side*1.145,1.13,1.00+side*i*.144,.011,.19,.147,color);
      }
      for (const z of [-1.99,-1.19,-.39,.41,1.21,2.00]) {
        pane(true, side*1.139,z,1.65,.69,.62,'#586d89');
        for (let bar = -2; bar <= 2; bar++) {
          body.box(side*1.158,1.71,z+bar*.094,.033,.49,.026,'#253342');
        }
        body.box(side*1.171,1.94,z,.025,.023,.64,steel);
      }
      pane(false, 2.712,side*.45,1.65,.85,.63,'#71829b');
      pane(false, -2.711,side*.48,1.63,.79,.61,'#556681');
      for (const z of [-2.06,1.86]) roofBeacon(body, glow, side*.72, z, 2.775, .29);
      body.box(side*.91,.57,2.77,.075,.67,.12,'#2e3945');
      body.box(side*.89,1.43,-2.743,.091,.041,.040,steel);
    }
    for (const z of [-2.73,2.71]) body.box(0,.43,z,2.12,.19,.22,'#242d37');
    body.box(0,.54,2.77,1.88,.075,.13,steel);
    body.box(0,.70,2.744,1.26,.39,.047,'#26313d');
    for (let i = 0; i < 4; i++) body.box(0,.76+i*.083,2.771,1.15,.023,.039,steel);
    endPanel(-2.709,[[-.973,1.08],[.973,1.08],[.973,1.45],[-.973,1.45]],white);
    endLetters(-2.719,0,1.39,'CRS',.055,'#253556');
    body.box(0,1.50,-2.717,.025,.81,.027,'#28394e');
  }
};

const pompier = {
  id: 'pompier', name: 'Bus pompier', width: 2.32, length: 5.86, height: 2.99,
  headlamp: [.87,1.07,2.838], taillamp: [.89,.90,-2.856],
  axles: [-1.77,1.81],
  build(body, {pane, endPanel, sideLetters, endLetters, glow}) {
    const red = '#c73838', dark = '#7c282e', yellow = '#ffe175', trim = '#c3cdd0';
    body.shell([[.94,.37,2.60,.22], [1.16,.58,2.82,.18], [1.16,1.49,2.82,.18]], red);
    body.shell([[1.16,1.49,2.82,.18], [1.16,2.40,2.82,.18],
      [1.06,2.58,2.73,.25], [.98,2.63,2.56,.24]], '#de4443');
    for (const side of [-1, 1]) {
      body.box(side*1.163,.95,0,.016,.087,5.15,yellow);
      for (const z of [1.24,2.19]) pane(true,side*1.169,z,1.59,.82,.69,'#527b8a');
      pane(false, 2.83,side*.48,1.63,.91,.64,'#66939c');
      for (const [z, width] of [[-2.07,.88],[-1.01,1.03],[.091,.99]]) {
        body.box(side*1.172,1.12,z,.031,1.22,width,dark);
        body.box(side*1.190,1.17,z,.024,1.10,width-.115,'#7e8d95');
        for (let i = 0; i < 10; i++) body.box(side*1.205,1.196+i*.105,z,.017,.037,width-.15,trim);
        body.box(side*1.222,1.30,z,.020,.04,.27,'#364551');
      }
      body.box(side*1.145,.55,2.38,.19,.094,.55,trim);
      sideLetters(side*1.176,1.99,1.49,'18',.047,yellow);
      for (let row = 0; row < 4; row++) {
        const y = 1.04+row*.34;
        endPanel(-2.831,[[0,y+.22],[side*.965,y],[side*.965,y+.14],[0,y+.36]],yellow);
      }
      body.box(side*.85,2.62,-1.07,.062,.227,2.74,trim);
      body.box(side*.17,2.75,-.78,.052,.077,3.39,trim);
    }
    body.box(0,.47,-2.85,2.13,.16,.20,trim);
    body.box(0,.51,2.83,2.07,.125,.16,trim);
    body.box(0,1.55,-2.84,1.68,.37,.038,dark);
    endLetters(-2.862,0,1.835,'POMPIERS',.045,'#fff0c0');
    body.box(0,.75,2.833,1.04,.43,.041,'#65282e');
    for (let i = 0; i < 5; i++) body.box(0,.80+i*.07,2.863,.96,.025,.035,trim);
    body.box(-.54,2.62,-.92,.43,.15,1.29,'#863337');
    body.box(.51,2.62,-1.17,.37,.16,1.45,'#863337');
    for (let i = 0; i < 12; i++) body.box(0,2.755,-2.37+i*.286,.35,.039,.034,'#afb9bc');
    roofBeacon(body, glow, 0, 1.90, 2.63, 1.47);
    for (const x of [-.67,.67]) roofBeacon(body, glow, x, -2.32, 2.64, .34);
  }
};

module.exports = [militaire, crs, pompier];
