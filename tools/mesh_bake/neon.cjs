const ink = '#29204e', violet = '#7339bf', lilac = '#bb8cfc';
const colors = ['#ff4283', '#ff8839', '#ffed66', '#42f3bc', '#37caff', '#d671ff'];

// Les facettes du miroir alternent entre des éclats animés et des reflets fixes.
function discoBall(body, glow) {
  const sides = 12, radius = .43, z = -.35;
  body.rings(0,2.52,z,[[.54,0,.54],[.57,.08,.57],[.40,.19,.40]],12,ink);
  const ring = latitude => Array.from({length:sides}, (_,i) => {
    const angle = i*2*Math.PI/sides, r = radius*Math.cos(latitude);
    return [r*Math.cos(angle),2.99+radius*Math.sin(latitude),z+r*Math.sin(angle)];
  });
  const layers = [-1.25,-.83,-.42,0,.42,.83,1.25].map(ring);
  for (let i = 1; i < layers.length; i++) {
    for (let j = 0; j < sides; j++) {
      const k = (j+1)%sides;
      const points = [layers[i-1][j],layers[i-1][k],layers[i][k],layers[i][j]];
      if ((j+i)%3 === 0) {
        glow(() => body.quad(...points, colors[(j+2*i)%colors.length]));
      } else {
        body.quad(...points, (i+j)%2 ? '#f0efff' : '#7383de');
      }
    }
  }
  body.ellipse(0,layers.at(-1)[0][1],z,.136,.136,'#c7e5ff',sides);
}

module.exports = {
  id: 'neon', name: 'Néon Disco', width: 2.30, length: 5.43, height: 3.42, animatedNeon: true,
  headlamp: [.85,1.05,2.704], taillamp: [.87,.93,-2.706],
  axles: [-1.65,1.71],
  build(body, {pane, endLetters, glow, disc, pillow, sidePanel}) {
    body.shell([[.91,.33,2.42,.27], [1.12,.51,2.62,.24], [1.15,.66,2.69,.23]],violet);
    body.shell([[1.15,.66,2.69,.23], [1.15,1.48,2.69,.23]],ink);
    body.shell([[1.15,1.48,2.69,.23], [1.15,2.35,2.69,.23]],violet);
    body.shell([[1.15,2.35,2.69,.23], [1.17,2.42,2.68,.26], [1.10,2.50,2.60,.29]],lilac);
    body.shell([[1.10,2.50,2.60,.29], [.92,2.56,2.41,.32]],ink);

    for (const s of [-1,1]) {
      for (const z of [-1.88,-.94,0,.94,1.88]) {
        pane(true, s*1.157, z, 1.53, .88, .77, '#6445ac');
      }
      // Les six pistes remontent à l'arrière. Le vu-mètre suit la ligne du toit.
      pillow(s*.84,2.50,0,.225,.115,3.985,.053,ink);
      glow(() => {
        for (const [i,color] of colors.entries()) {
          const y = .765+i*.109;
          const path = [[-2.38,y+.10], [-1.05,y+.10], [-.51,y], [.46,y], [1.03,y+.10], [2.38,y+.10]];
          for (let j = 1; j < path.length; j++) {
            const [a,b] = path[j-1], [c,d] = path[j];
            sidePanel(s*1.157,[[a,b],[c,d],[c,d+.072],[a,b+.072]],color);
          }
        }
        for (const [i,h] of [.12,.24,.31,.16,.29,.45,.58,.22,.33,.13,.31,.20,.10].entries()) {
          const z = -1.83+i*.305;
          pillow(s*.84,2.60,z,.15,h*.8,.205,.046,colors[i%6]);
        }
      });
      // Deux haut-parleurs stratifiés par extrémité.
      pane(false, s*2.698, 0, 1.52, 1.82, .78, '#674fb1');
      for (const x of [-.30,.30]) {
        disc(false,s*2.703,x,1.025,.282,.282,lilac);
        glow(() => disc(false,s*2.711,x,1.025,.243,.243,x < 0 ? colors[0] : colors[4]));
        disc(false,s*2.72,x,1.025,.196,.196,'#131239');
        disc(false,s*2.726,x,1.025,.095,.095,'#764fbb');
      }
      pillow(0,2.232,s*2.667,1.92,.32,.19,.07,ink);
      pillow(0,.45,s*2.65,2.10,.215,.225,.08,ink);
      glow(() => {
        endLetters(s*2.769,0,2.477,'AAAAEEEEOOOOO',.034,'#fff78b');
        pillow(0,.51,s*2.752,1.88,.085,.066,.028,colors[5]);
        pillow(0,1.35,s*2.68,1.78,.086,.093,.03,colors[3]);
      });
    }
    discoBall(body, glow);
  }
};
