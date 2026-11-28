const amber = '#ffc253', orange = '#ed6632', charcoal = '#292734', silver = '#a8a9af';

module.exports = {
  id: 'dragster', name: 'Dragster', width: 2.34, length: 6.29, height: 3.10,
  headlamp: [.77,.79,3.118], taillamp: [.78,.88,-2.78],
  axles: [-1.83,2.32],
  build(body, {pane, sidePanel, sideLetters, endLetters, beam}) {
    body.shell([[.65,.36,2.77,.17], [.98,.51,3.04,.22], [1.07,.91,3.10,.27],
      [1.03,1.00,2.94,.27]], charcoal);
    body.shell([[1.10,.96,2.49,.22], [1.15,1.42,2.28,.23], [.99,1.64,1.81,.23]], orange);
    body.shell([[.99,1.64,1.81,.23], [.99,2.28,1.81,.23], [.91,2.46,1.73,.28],
      [.78,2.53,1.59,.28]], '#d47a3d');
    for (const side of [-1, 1]) {
      for (const z of [-1.23,-.45,.33,1.11]) {
        pane(true,side*.999,z,1.68,.67,.54,'#536376');
      }
      pane(false,1.824,side*.42,1.68,.78,.54,'#718898');
      pane(false,-1.822,side*.42,1.68,.78,.54,'#536376');
      sidePanel(side*1.151,[[-1.94,1.41], [-.20,1.41], [.77,1.14], [-1.03,1.20]], amber);
      sidePanel(side*1.151,[[-1.48,1.53], [.33,1.53], [.62,1.48], [-1.17,1.48]], '#fff0ab');
      sideLetters(side*1.159,.67,1.405,'04',.047,'#3a262d');
      body.box(side*.96,1.31,-1.77,.39,.147,1.57,'#39333e');
      body.box(side*1.152,1.42,-1.77,.085,.058,1.61,amber);
      body.box(side*.96,.838,2.30,.29,.098,.82,'#4c3b3f');
      body.box(side*.96,.926,2.30,.27,.04,.78,amber);
      for (const [i,z] of [.75,1.02,1.29,1.56].entries()) {
        const mouth = [side*(1.15-i*.028),.98-i*.037,z-.14];
        beam([side*.91,1.21,z],mouth,.044,.058,silver);
        body.box(mouth[0],mouth[1]-.031,mouth[2]-.032,.091,.07,.036,'#33303b');
      }
      body.box(side*.75,.50,3.076,.34,.085,.144,amber);
      body.box(side*.74,2.32,-1.94,.102,.625,.23,'#433743');
      body.box(side*1.16,2.81,-1.96,.073,.268,.66,orange);
      body.box(side*1.159,3.058,-1.93,.08,.036,.58,amber);
      body.box(side*.47,.65,-2.79,.47,.45,.295,'#3e3644');
      body.box(side*.47,.694,-2.94,.096,.36,.026,silver);
      body.box(side*.47,.81,-2.942,.36,.074,.028,'#817885');
    }
    body.box(0,2.93,-1.95,2.29,.104,.58,'#302b36');
    body.box(0,2.947,-2.246,2.15,.054,.034,amber);
    for (let i = 0; i < 12; i++) {
      body.box((i-5.5)*.171,3.036,-2.05,.170,.012,.212,i%2 ? amber : '#713b3e');
    }
    body.box(0,1.06,-2.28,1.04,.32,.16,'#453039');
    endLetters(-2.369,0,1.305,'04',.040,amber);
    body.box(0,.93,2.22,.88,.13,.74,'#633b3b');
    body.box(0,1.06,2.17,.67,.14,.49,silver);
    body.box(0,1.20,2.27,.52,.16,.40,'#a2a6ad');
    body.box(0,1.245,2.48,.46,.074,.037,'#322632');
    body.box(0,.63,3.087,.96,.14,.080,'#733c38');
    for (let i = 0; i < 5; i++) body.box((i-2)*.15,.666,3.125,.09,.065,.026,'#34303c');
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
      [.50,.67,'#302934'],[.51,.61,orange],[.46,.53,amber],[.33,.45,'#655a66']]) {
      const next = ring(depth,size);
      for (let i = 0; i < 20; i++) {
        const j = (i+1)%20;
        mesh.quad(previous[i],previous[j],next[j],next[i],color,i%2 ? .91 : .99);
      }
      previous = next;
    }
    for (let i = 1; i < 19; i++) mesh.tri(previous[0],previous[i],previous[i+1],'#554b56');
    for (const i of [0,4,8,12,16]) {
      const [x,y,z] = point(.35,.32,i);
      mesh.box(x,y-.035,z,.035,.07,.066,'#dad1b7');
    }
    return {mesh, track: front ? 1.00 : 1.014, radius};
  }
};
