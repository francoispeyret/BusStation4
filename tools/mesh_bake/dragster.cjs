const amber = '#ffbd26', orange = '#ff582c', red = '#d42944';
const charcoal = '#29243b', cream = '#fff2ca', silver = '#bcd9ed';

// La proue s'avance au-delà des petites roues, la poupe s'arrête aux feux.
function chassis(body, levels, color) {
  const offset = .175;
  body.shell(levels.map(([w,y,l,r]) => [w,y,l-offset,r]),color,offset);
}

module.exports = {
  id: 'dragster', name: 'Dragster', width: 2.34, length: 6.29, height: 3.10,
  headlamp: [.77,.79,3.118], taillamp: [.78,.88,-2.78],
  axles: [-1.83,2.32],
  build(body, {pane, sidePanel, endPanel, sideLetters, endLetters, beam, disc, pillow}) {
    chassis(body,[[.70,.29,2.88,.17],[.95,.43,3.10,.19],[1,.54,3.10,.19]],charcoal);
    chassis(body,[[1,.54,3.10,.19],[1.045,.92,3.10,.19],[.94,1.05,2.95,.21]],red);
    body.shell([[1.03,.86,2.60,.26],[1.15,1.02,2.48,.24],[1.15,1.53,2.30,.26],
      [1.01,1.66,1.86,.22]],orange);
    body.shell([[1.01,1.66,1.86,.22],[1.01,2.33,1.86,.22]],cream);
    body.shell([[1.01,2.33,1.86,.22],[1.04,2.40,1.88,.20],
      [.95,2.54,1.75,.24],[.78,2.60,1.57,.28]],orange);
    for (const s of [-1,1]) {
      for (const z of [-1.2,-.4,.4,1.2]) {
        pane(true,s*1.019,z,1.685,.742,.62,'#477996');
      }
      pane(false,s*1.87,0,1.68,1.54,.63,'#538bad');
      // Livrée de compétition et plaque ronde en avant des roues motrices.
      sidePanel(s*1.156,[[-1.95,1.48],[-.74,1.06],[1.57,1.06],[1.80,1.48]],amber);
      for (let i=0; i<3; i++) {
        const z = i*.202-1.11;
        sidePanel(s*1.163,[[z,1.19],[z+.12,1.19],[z+.27,1.47],[z+.15,1.47]],red);
      }
      disc(true,s*1.168,.14,1.25,.42,.42,charcoal,16);
      disc(true,s*1.173,.14,1.25,.37,.37,cream,16);
      sideLetters(s*1.18,.14,1.408,'04',.063,charcoal);
      // Ailes de protection et quatre tubes de chaque côté.
      pillow(s*1.05,1.365,-1.81,.50,.16,1.59,.07,red);
      pillow(s*1.235,1.469,-1.81,.16,.085,1.43,.04,amber);
      pillow(s*1.00,.775,2.30,.34,.18,.91,.08,amber);
      for (let i=0; i<4; i++) {
        const z = .76+i*.249;
        const mouth = [s*1.295,.778+i*.035,z-.143];
        beam([s*1.12,1.21,z],mouth,.073,.079,silver);
        beam(mouth,[s*1.32,mouth[1]-.06,z-.19],.082,.079,charcoal);
      }
      // Aileron sur double montant, damier visible en poursuite.
      beam([s*.67,2.27,-1.67],[s*.75,2.96,-2.14],.09,.076,charcoal);
      pillow(s*1.14,2.75,-2.14,.161,.345,.77,.07,red);
      pillow(s*.36,.52,-2.79,.49,.50,.32,.10,charcoal);
      disc(false,-2.96,s*.36,.77,.21,.21,silver);
      disc(false,-2.972,s*.36,.77,.151,.151,'#171635');
      pillow(s*.28,2.584,0,.24,.022,2.89,.01,cream);
      pillow(s*.28,1.033,2.61,.24,.021,.64,.009,amber);
    }
    pillow(0,2.87,-2.14,2.29,.19,.68,.069,charcoal);
    for (let i=0; i<12; i++) {
      const x = (i-5.5)*.168;
      endPanel(-2.486,[[x-.084,2.923],[x+.084,2.923],[x+.084,3.006],[x-.084,3.006]],i%2 ? cream : amber);
      for (const j of [-1,0,1]) {
        const z = -2.14+j*.168;
        body.quad([x-.084,3.066,z-.084],[x+.084,3.066,z-.084],
          [x+.084,3.066,z+.084],[x-.084,3.066,z+.084],(i+j)%2 ? cream : charcoal);
      }
    }
    pillow(0,1.067,-2.41,1.07,.42,.28,.09,charcoal);
    endLetters(-2.56,0,1.437,'04',.063,amber);
    // Prise d’air en saillie et calandre à cinq barrettes.
    pillow(0,1.03,2.42,.84,.27,.68,.09,charcoal);
    pillow(0,1.28,2.48,.76,.31,.52,.083,silver);
    pillow(0,1.355,2.737,.60,.152,.04,.019,charcoal);
    for (const x of [-.178,0,.178]) disc(false,2.77,x,1.43,.058,.058,amber,8);
    pillow(0,.582,3.083,1.01,.207,.135,.064,charcoal);
    for (let i=-2; i<=2; i++) pillow(i*.16,.624,3.147,.077,.124,.045,.02,silver);
    pillow(0,.361,3.085,1.87,.115,.18,.052,amber);
  },
  buildWheel(BusMesh, side, front) {
    const mesh = new BusMesh.Mesh();
    const radius = front ? .36 : .68;
    const width = front ? .206 : .575;
    const point = (depth, size, i) => {
      const angle = 2*Math.PI * i/20;
      return [side*width*depth, radius*size*Math.cos(angle), radius*size*Math.sin(angle)];
    };
    const ring = (depth, size) => Array.from({length:20}, (_,i) => point(depth,size,i));
    let previous = ring(-.50,.83);
    for (const [depth,size,color] of [[-.44,.94,'#25232a'],[-.33,1,'#2c2930'],
      [.34,1,'#34313a'],[.46,.95,'#39343e'],[.50,.89,'#272432'],
      [.50,.70,cream],[.51,.61,red],[.46,.53,orange],[.33,.45,amber]]) {
      const next = ring(depth,size);
      for (let i = 0; i < 20; i++) {
        const j = (i+1)%20;
        mesh.quad(previous[i],previous[j],next[j],next[i],color,i%2 ? .91 : .99);
      }
      previous = next;
    }
    for (let i = 1; i < 19; i++) mesh.tri(previous[0],previous[i],previous[i+1],'#35304f');
    for (const i of [0,4,8,12,16]) {
      const [x,y,z] = point(.35,.32,i);
      mesh.box(x,y-.035,z,.035,.07,.066,'#fff0cb');
    }
    return {mesh, track: front ? 1.00 : 1.014, radius};
  }
};
