// Les carrosseries sont dessinées en mètres, l'avant du bus vers +Z.
function belvedere(body, {pane, beam, endPanel, sidePanel, signboard, pillow, disc}) {
  const turquoise = '#16c4b8', deep = '#09677b', ivory = '#fff3ce', rail = '#ffbd47';
  const coral = '#ff654c', glass = '#347da5';
  body.shell([[.98, .32, 2.85, .24], [1.13, .45, 3.03, .29],
    [1.19, .62, 3.11, .26]], deep);
  body.shell([[1.19, .62, 3.11, .26], [1.19, 1.36, 3.11, .26]], turquoise);
  body.shell([[1.19, 1.36, 3.11, .26], [1.19, 1.47, 3.11, .26]], rail);

  for (const side of [-1, 1]) {
    const x = side * 1.19;
    body.box(side * 1.12, 1.47, 0, .14, .95, 5.70, ivory);
    for (const sign of [-1, 1]) {
      const z = sign * 3.11;
      body.quad([x, 1.47, sign * 2.85], [side * .93, 1.47, z],
        [side * .93, 2.42, z], [x, 2.42, sign * 2.85], ivory, .9);
    }
    for (const z of [-2.20, -1.11, -.02, 1.07, 2.16])
      pane(true, side * 1.198, z, 1.50, 1.015, .88, glass);
    beam([side * 1.13, 2.19, 2.66], [side * 1.34, 2.17, 2.78], .033, .035, deep);
    pillow(side * 1.34, 1.95, 2.78, .16, .32, .16, .06, coral);

    // Soleil couchant et galons ondulés au-dessus des passages de roues.
    disc(true, side * 1.198, -.40, 1.10, .26, .26, coral);
    disc(true, side * 1.204, -.40, 1.10, .18, .18, rail);
    const wave = [[-2.78, 1.11], [-1.96, 1.15], [-.72, .89], [.33, 1.04],
      [1.21, 1.04], [2.78, 1.23]];
    for (let i = 1; i < wave.length; i++) {
      const [a, u] = wave[i - 1], [b, v] = wave[i];
      sidePanel(side * 1.21, [[a, u], [b, v], [b, v + .115], [a, u + .115]], ivory);
    }
  }
  for (const z of [.54, 1.07, 1.60])
    body.box(1.23, .56, z, .028, 1.81, .035, deep);
  pillow(1.225, .54, 1.07, .11, .095, 1.13, .035, rail);

  for (const sign of [-1, 1]) {
    body.box(0, 1.47, sign * 3.03, 1.86, .95, .16, ivory);
    pane(false, sign * 3.118, 0, 1.50, 1.81, .88, glass);
    body.box(0, 1.51, sign * 3.144, .047, .86, .028, ivory);
    pillow(0, .45, sign * 3.045, 2.13, .205, .29, .085, ivory);
    signboard(sign, sign * 3.123, 1.00, 'TOUR', .047);
  }
  for (const x of [-.43, .43])
    endPanel(3.17, [[x - .27, 1.62], [x - .25, 1.59], [x + .22, 1.70],
      [x + .22, 1.73]], '#213b57');
  for (const y of [.74, .84]) body.box(0, y, -3.124, .78, .052, .026, deep);

  // L'escalier reste ouvert à droite du pont.
  body.box(0, 2.40, .72, 2.26, .13, 4.53, '#c78450');
  body.box(-.46, 2.40, -2.26, 1.34, .13, 1.43, '#c78450');
  for (let step = 0; step < 7; step++) {
    const y = 1.40 + step * .16, z = -2.80 + step * .19;
    body.box(.67, y, z, .87, .15, .19, '#a35b36');
    body.box(.67, y + .135, z - .092, .87, .018, .025, ivory);
  }
  beam([.21, 2.62, -2.83], [.21, 3.11, -1.54], .035, .035, rail);
  for (const [z, height] of [[-2.83, .15], [-1.54, .60]])
    body.box(.21, 2.51, z, .05, height, .05, rail);

  for (const side of [-1, 1]) {
    const x = side * 1.12;
    pillow(x, 2.39, 0, .17, .45, 6.03, .065, turquoise);
    for (const z of [-2.91, -1.48, 0, 1.48, 2.91])
      body.box(x, 2.81, z, .065, .42, .065, rail);
    pillow(x, 3.16, 0, .108, .10, 5.94, .036, ivory);
    // Les fanions s'alternent le long des rambardes.
    for (let i = -3; i <= 3; i++) {
      const z = i * .74;
      sidePanel(side * 1.212, [[z - .27, 2.77], [z, 2.50], [z + .27, 2.77]],
        [coral, rail, ivory][(i + 3) % 3]);
    }
  }
  for (const sign of [-1, 1])
    pillow(0, 2.39, sign * 2.98, 2.31, .45, .20, .08, turquoise);
  pillow(0, 3.16, -2.93, 2.30, .10, .10, .04, ivory);
  body.box(0, 2.79, -2.94, .065, .43, .065, rail);

  // Bouée de la plate-forme, ajourée entre les traverses.
  const buoy = (i, radius, z) => [radius * Math.cos(i * Math.PI / 8),
    2.90 + radius * Math.sin(i * Math.PI / 8), z];
  for (let i = 0; i < 16; i++) {
    const c = i % 4 < 2 ? ivory : coral;
    body.quad(buoy(i, .34, -3.15), buoy(i + 1, .34, -3.15),
      buoy(i + 1, .18, -3.15), buoy(i, .18, -3.15), c);
    for (const r of [.18, .34])
      body.quad(buoy(i, r, -3.15), buoy(i + 1, r, -3.15),
        buoy(i + 1, r, -3.06), buoy(i, r, -3.06), c, .76);
  }

  for (const [row, z] of [-.99, -.05, .89, 1.83].entries()) {
    const upholstery = row % 2 ? coral : rail;
    for (const x of [-.61, .61]) {
      body.box(x, 2.53, z, .31, .18, .28, deep);
      pillow(x, 2.69, z, .84, .16, .55, .07, upholstery);
      pillow(x, 2.76, z - .25, .84, .48, .19, .085, upholstery);
      pillow(x, 3.15, z - .25, .58, .105, .205, .045, ivory);
    }
  }
  pane(false, 3.086, 0, 2.81, 2.11, .70, '#5cb7cb');
  // Le revers du saute-vent est visible depuis la caméra de poursuite.
  body.glazing(0, () => endPanel(3.078, [[-.87, 2.86], [.87, 2.86], [1, 2.99], [1, 3.33],
    [.87, 3.46], [-.87, 3.46], [-1, 3.33], [-1, 2.99]], glass));
  body.glazing(1, () => endPanel(3.072, [[-.98, 3.13], [.98, 3.32], [.86, 3.45], [-.86, 3.45],
    [-.98, 3.33]], '#70bfd4'));
  body.box(0, 2.83, 3.09, .058, .66, .054, ivory);
}

function lilas(body, {pane, endPanel, signboard, pillow, disc}) {
  const plum = '#b12b72', berry = '#612958', cream = '#fff0c4', brass = '#ffc04f';
  const timber = '#a45149', glass = '#52689b', lilac = '#bd7bec';
  body.shell([[.92, .33, 2.57, .22], [1.08, .50, 2.74, .25],
    [1.12, .62, 2.83, .26]], berry);
  body.shell([[1.12, .62, 2.83, .26], [1.12, 1.12, 2.83, .26]], plum);
  body.shell([[1.12, 1.12, 2.83, .26], [1.14, 1.18, 2.85, .26],
    [1.12, 1.24, 2.83, .26]], brass);
  body.shell([[.87, 1.24, 2.59, .14], [.87, 2.53, 2.59, .14]], timber);
  body.shell([[1.12, 1.24, 2.01, .13], [1.12, 2.50, 2.01, .13]], cream);
  body.shell([[1.12, 2.47, 2.68, .25], [1.17, 2.56, 2.80, .27]], brass);
  body.shell([[1.17, 2.56, 2.80, .27], [1.14, 2.68, 2.75, .27],
    [.96, 2.79, 2.57, .29], [.79, 2.84, 2.42, .31]], berry);

  // Pavillon mauve à deux étages, verrières et baguettes dorées.
  body.shell([[.68, 2.82, 2.15, .16], [.68, 3.11, 2.15, .16]], plum);
  body.shell([[.68, 3.11, 2.15, .16], [.78, 3.18, 2.25, .21],
    [.78, 3.23, 2.25, .21]], cream);
  body.shell([[.78, 3.23, 2.25, .21], [.66, 3.32, 2.14, .24],
    [.45, 3.344, 1.98, .26]], lilac);
  for (const z of [-1.12, 0, 1.12]) {
    for (let i=0; i<5; i++) {
      const a = i*2*Math.PI/5;
      body.ellipse(.218*Math.sin(a), 3.348+i*.004, z+.218*Math.cos(a),
        .192, .192, i%2 ? '#f69aca' : '#ffe3f9', 8);
    }
    body.ellipse(0, 3.37, z, .145, .145, brass, 8);
  }
  for (const side of [-1, 1]) {
    for (const z of [-1.58, -.95, -.32, .32, .95, 1.58])
      body.box(side * .68, 2.86, z, .025, .205, .52, '#76d6df');
    for (const z of [-1.51, -.755, 0, .755, 1.51]) {
      const x = side * 1.128;
      pane(true, x, z, 1.55, .67, .86, glass);
      body.box(x, 1.29, z, .025, .20, .65, timber);
      body.box(side * 1.145, 1.323, z, .021, .134, .57, plum);
      body.box(side * 1.154, 2.14, z, .036, .044, .65, brass);
    }
    for (const sign of [-1, 1]) {
      const z = sign * 2.32;
      pane(true, side * .877, z, 1.57, .39, .79, glass);
      body.box(side * 1.005, 1.23, sign * 2.61, .079, 1.31, .079, brass);
      body.box(side * 1.035, 1.40, z, .07, .075, .57, cream);
      body.rings(side * 1.005, 2.31, sign * 2.61,
        [[.045, 0, .045], [.09, .11, .09], [.09, .21, .09]], 8, brass);
    }
  }
  // Fleur de ligne aussi bien sur la caisse que sur les deux médaillons.
  function blossom(side, sign, u, y) {
    const plane = side ? 1.133 : 2.853, r = side ? .126 : .095;
    for (let i = 0; i < 5; i++) {
      const a = i * 2 * Math.PI / 5;
      disc(side, sign * (plane + i * .003), u + Math.sin(a) * r,
        y + Math.cos(a) * r, r * .82, r * .82, i % 2 ? '#f69aca' : '#ffe3f9', 8);
    }
    disc(side, sign * (plane + .018), u, y, r * .68, r * .68, brass, 8);
  }
  for (const sign of [-1, 1]) {
    for (const x of [-.39, .39]) pane(false, sign * 2.598, x, 1.48, .725, .88, glass);
    pillow(0, 1.27, sign * 2.602, 1.64, .115, .12, .045, brass);
    pillow(0, .45, sign * 2.755, 2.00, .18, .30, .075, berry);
    signboard(sign, sign * 2.635, 2.15, 'LILAS', .044);
    endPanel(sign * 2.84, [[-.39, .88], [0, .58], [.39, .88], [0, 1.18]], brass);
    endPanel(sign * 2.847, [[-.32, .88], [0, .62], [.32, .88], [0, 1.14]], berry);
    blossom(false, sign, 0, .88);
    blossom(true, sign, 0, .87);
    for (const x of [-.405, 0, .405])
      body.box(x, 2.86, sign * 2.15, .316, .205, .025, '#76d6df');
    // Cloche d'annonce sur le débord de la toiture.
    body.rings(0, 2.745, sign * 2.43, [[.20, 0, .20], [.20, .10, .20],
      [.135, .16, .135], [.12, .28, .12], [.063, .33, .063]], 10, brass);
    body.rings(0, 3.07, sign * 2.43, [[.042, 0, .042], [.042, .07, .042]], 8, berry);
  }
}

module.exports = [
  {id: 'belvedere', name: 'Le Belvédère', width: 2.38, length: 6.22, height: 3.51,
    headlamp: [.89, .86, 3.132], taillamp: [.90, .89, -3.132], axles: [-1.93, 1.98], build: belvedere},
  {id: 'lilas', name: 'Tramway des Lilas', width: 2.24, length: 5.66, height: 3.37,
    headlamp: [.82, .87, 2.857], taillamp: [.84, .86, -2.857], axles: [-1.71, 1.71], build: lilas}
];
