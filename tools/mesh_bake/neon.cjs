module.exports = {
  id: 'neon', name: 'Néon Disco', width: 2.30, length: 5.43, height: 3.42, animatedNeon: true,
  headlamp: [.85,1.05,2.704], taillamp: [.87,.93,-2.706],
  axles: [-1.65,1.71],
  build(body, {pane, endLetters, glow}) {
    const dark = '#231c38', violet = '#483663';
    const colors = ['#ff5276', '#ff9a4b', '#ffee6b', '#57f29b', '#54baff', '#bd6dff'];
    body.shell([[.96,.33,2.49,.23], [1.15,.62,2.69,.26], [1.15,1.49,2.69,.20]], dark);
    body.shell([[1.15,1.49,2.69,.20], [1.15,2.35,2.69,.20],
      [1.04,2.57,2.56,.29], [.88,2.68,2.38,.29]], violet);
    for (const side of [-1, 1]) {
      for (const z of [-2,-1.18,-.36,.46,1.28,2.06]) {
        pane(true, side*1.157,z,1.59,.70,.66,'#584b79');
      }
      pane(false, 2.698, side*.46, 1.54, .85, .65, '#74638f');
      pane(false, -2.696, side*.46, 1.53, .85, .65, '#5c4e75');
      body.box(side*1.153,.61,0,.085,.73,4.86,'#29223e');
      body.box(side*.86,2.665,0,.071,.089,4.51,dark);
      glow(() => {
        body.box(side*.86,2.748,0,.048,.034,4.46,colors[side === 1 ? 4 : 5]);
        for (const [i,color] of colors.entries()) {
          body.box(side*1.200,.684+i*.10,.02,.026,.039,4.63-i*.066,color);
        }
        for (const [i,height] of [.12,.26,.18,.44,.59,.32,.48,.36,.22,.12].entries()) {
          body.box(side*1.163,1.59,-2.20+i*.14,.021,height,.023,colors[i%colors.length]);
        }
      });
    }
    for (const sign of [-1,1]) {
      const face = sign*2.699;
      body.box(0,2.22,face,1.86,.244,.056,'#171225');
      body.box(0,.49,face,2.04,.14,.13,dark);
      for (const x of [-.68,-.26,.26,.68]) body.box(x,.71,face,.27,.49,.075,'#181627');
      glow(() => {
        endLetters(sign*2.731,0,2.421,'AAAAEEEEOOOOO',.032,'#ffd58b');
        body.box(0,.554,sign*2.765,1.84,.040,.032,'#b16cff');
        for (const [i,color] of colors.entries()) {
          const width = 1.87 - i*.094;
          body.box(0,1.414-i*.035,sign*2.710,width,.023,.029,color);
        }
      });
    }
    body.rings(0,2.68,-.42,[[.33,0,.29],[.29,.07,.25],[.19,.14,.17]],12,dark);
    const center = -.42, radius = .32, sides = 12;
    const ring = latitude => Array.from({length:sides}, (_,i) => {
      const angle = i*2*Math.PI/sides, r = radius*Math.cos(latitude);
      return [r*Math.cos(angle),3.09+radius*Math.sin(latitude),center+r*Math.sin(angle)];
    });
    const layers = [-1.25,-.83,-.42,0,.42,.83,1.25].map(ring);
    for (let i = 1; i < layers.length; i++) {
      for (let j = 0; j < sides; j++) {
        const k = (j+1)%sides;
        const points = [layers[i-1][j],layers[i-1][k],layers[i][k],layers[i][j]];
        if ((j+i)%3 === 0) {
          glow(() => body.quad(...points, colors[(j+2*i)%colors.length]));
        } else {
          body.quad(...points, (i+j)%2 ? '#b8b8d1' : '#655b86');
        }
      }
    }
    body.ellipse(0,3.394,center,.101,.101,'#b8b8d1',sides);
  }
};
