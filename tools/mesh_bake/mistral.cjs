// Le Mistral, car panoramique des années cinquante.
module.exports = {
  id: 'mistral',
  name: 'Le Mistral',
  width: 2.32, length: 6.30, height: 2.92,
  headlamp: [.81, 1.04, 3.17],
  taillamp: [.84, .95, -3.17],
  axles: [-1.94, 1.98],
  build(body, {pane, sidePanel, endPanel, signboard, beam}) {
    const coral = '#e17461', cream = '#ffebc5', chrome = '#d8ded3';
    const glass = '#467d88', reflection = '#95c1bd';
    body.shell([[.97,.34,2.92,.32], [1.13,.57,3.10,.31],
      [1.16,.92,3.15,.30], [1.16,1.44,3.15,.30]], coral);
    body.shell([[1.16,1.44,3.15,.30], [1.15,1.57,3.12,.30],
      [1.15,2.44,2.85,.32], [1.02,2.60,2.70,.35], [.83,2.67,2.52,.36]], cream);

    // La verrière en saillie présente deux pans obliques et une bande de toit étroite.
    body.shell([[.86,2.62,2.36,.16], [.55,2.92,2.10,.20]], cream);
    for (const side of [-1, 1]) {
      const roofPoint = (z, t, lift = 0) => [side*(.86 - .31*t + lift), 2.62 + .30*t + lift, z];
      for (let bay = 0; bay < 5; bay++) {
        const z = -1.97 + bay*.80;
        body.quad(roofPoint(z,.08,.004), roofPoint(z+.74,.08,.004),
          roofPoint(z+.74,.92,.004), roofPoint(z,.92,.004), glass);
        body.quad(roofPoint(z+.06,.68,.009), roofPoint(z+.64,.68,.009),
          roofPoint(z+.69,.83,.009), roofPoint(z+.11,.83,.009), reflection);
        const x0 = side*.035, x1 = side*.49;
        body.quad([x0,2.924,z], [x1,2.924,z], [x1,2.924,z+.74], [x0,2.924,z+.74], glass);
      }
      for (let bay = 0; bay < 6; bay++) {
        pane(true, side*1.155, -2.19 + bay*.87, 1.60, .80, .78, glass);
      }
      // L'aileron s'élargit vers la poupe et se prolonge par un jonc chromé.
      const fin = [[-3.14,1.12], [-3.11,2.30], [-2.94,2.18], [-2.37,1.54], [-1.34,1.21]];
      const inner = side*1.07, outer = side*1.18;
      sidePanel(outer, fin, coral);
      sidePanel(inner, fin, coral);
      for (let edge = 0; edge < fin.length; edge++) {
        const [z0,y0] = fin[edge], [z1,y1] = fin[(edge+1) % fin.length];
        body.quad([inner,y0,z0], [outer,y0,z0], [outer,y1,z1], [inner,y1,z1],
          edge === 0 ? coral : chrome);
      }
      sidePanel(side*1.186, [[-3.03,2.11], [-2.38,1.46], [-2.42,1.42], [-3.03,1.84]], cream);
      sidePanel(side*1.186, [[-2.38,1.46], [-1.49,1.24], [-2.42,1.42]], cream);
      sidePanel(side*1.166, [[-1.50,1.23], [.78,1.19], [.82,1.10], [-1.50,1.19]], chrome);
      sidePanel(side*1.166, [[.78,1.19], [2.78,1.39], [2.78,1.33], [.82,1.10]], chrome);
      beam([side*1.12,1.91,2.53], [side*1.32,2.04,2.59], .027, .025, chrome);
      body.box(side*1.32,1.97,2.59,.09,.17,.12,glass);
    }

    for (const sign of [-1, 1]) {
      // Les deux pare-brise suivent l'inclinaison des faces avant et arrière.
      const endPoint = (x, y, offset = 0) => [x, y, sign*(3.12 - (y-1.57)*.27/.87 + offset)];
      for (const side of [-1, 1]) {
        body.quad(endPoint(side*.035,1.62,.01), endPoint(side*.83,1.67,.01),
          endPoint(side*.76,2.36,.01), endPoint(side*.035,2.40,.01), glass);
        body.quad(endPoint(side*.10,2.17,.015), endPoint(side*.69,2.24,.015),
          endPoint(side*.66,2.33,.015), endPoint(side*.28,2.29,.015), reflection);
        endPanel(sign*3.155, [[0,1.21], [side*.73,1.35], [side*.73,1.29], [0,1.12]], chrome);
      }
      body.box(0,.51,sign*3.10,1.95,.13,.19,chrome);
      body.box(0,.55,sign*3.196,1.14,.035,.013,'#839390');
    }
    for (let slat = 0; slat < 4; slat++) {
      body.box(0,.75+slat*.078,-3.149, .81+slat*.10,.029,.018,'#994c45');
    }
    signboard(1,3.158,.77,'MISTRAL',.035);
  }
};
