// Les deux carrosseries sont dessinées en mètres, avec l'avant vers +Z.
function bivouac(body, {pane, sidePanel, signboard, beam, pillow, disc, endPanel}) {
  const end = 2.78, pine = '#247958', mint = '#79d399', steel = '#233e47';
  const copper = '#ff7842', gold = '#ffb733', cream = '#fff0bd';
  body.shell([[.98, .36, 2.49, .19], [1.13, .52, 2.69, .24],
    [1.18, .72, end, .22]], steel);
  body.shell([[1.18, .72, end, .22], [1.18, 1.49, end, .22]], pine);
  body.shell([[1.18, 1.49, end, .22], [1.18, 2.46, end, .22],
    [1.12, 2.63, 2.69, .24]], cream);
  body.shell([[1.12, 2.63, 2.69, .24], [1.17, 2.70, 2.75, .24],
    [1.10, 2.81, 2.65, .25], [.99, 2.86, 2.54, .23]], mint);

  for (const side of [-1, 1]) {
    const x = side * 1.19;
    for (const z of [-1.96, -.98, 0, .98, 1.96])
      pane(true, x, z, 1.58, .90, .85, '#387d85');
    // La ligne de crête entoure le soleil et rejoint le marchepied.
    disc(true, x, .61, 1.25, .235, .235, gold);
    const ridge = [[-2.51, 1.13], [-1.63, 1.13], [-.91, 1.39], [-.62, 1.21],
      [-.12, 1.47], [.14, 1.31], [.33, 1.38], [.96, 1.09], [2.50, 1.16]];
    for (let i = 1; i < ridge.length; i++) {
      const [a, u] = ridge[i - 1], [b, v] = ridge[i];
      sidePanel(x + side * .007, [[a, .75], [b, .75], [b, v], [a, u]], mint);
      sidePanel(x + side * .014, [[a, u - .08], [b, v - .08], [b, v], [a, u]], cream);
    }
    for (const z of [-.90, -.12, .29]) {
      sidePanel(x + side * .022, [[z - .17, .81], [z + .17, .81],
        [z, z === -.12 ? 1.33 : 1.17]], pine);
    }
    pillow(side * 1.21, .59, .42, .22, .16, 1.43, .06, steel);
    body.box(side * 1.323, .635, .42, .02, .055, 1.22, copper);
    beam([side * 1.14, 2.21, 2.32], [side * 1.37, 2.26, 2.40], .036, .036, steel);
    pillow(side * 1.37, 1.99, 2.40, .17, .36, .20, .06, copper);
    body.box(side * 1.37, 2.06, 2.297, .12, .22, .015, steel);
  }
  for (const sign of [-1, 1]) {
    pillow(0, .45, sign * 2.73, 2.19, .26, .32, .09, steel);
    for (const x of [-.69, .69])
      pillow(x, .43, sign * 2.86, .16, .29, .145, .055, copper);
  }
  pane(false, 2.79, 0, 1.57, 1.87, .87, '#3f8898');
  body.box(0, 1.58, 2.817, .06, .84, .031, cream);
  pillow(0, .83, 2.758, 1.06, .53, .16, .07, steel);
  for (const y of [.91, 1.055, 1.20]) body.box(0, y, 2.84, .85, .064, .027, mint);
  signboard(1, 2.842, 2.37, 'PISTE', .042);
  pane(false, -2.79, -.29, 1.65, 1.27, .73, '#387d85');

  // Roue de secours biseautée, enjoliveur en forme de rose des vents.
  const circle = (i, radius, z) => [-.29 + radius * Math.cos((i + .5) * Math.PI / 7),
    1.35 + radius * Math.sin((i + .5) * Math.PI / 7), z];
  for (let i = 0; i < 14; i++) {
    body.quad(circle(i, .53, -2.78), circle(i + 1, .53, -2.78),
      circle(i + 1, .53, -2.96), circle(i, .53, -2.96), i % 2 ? '#263a45' : '#425261');
    body.quad(circle(i, .53, -2.96), circle(i + 1, .53, -2.96),
      circle(i + 1, .46, -3.03), circle(i, .46, -3.03), '#3a5060');
  }
  disc(false, -3.03, -.29, 1.35, .46, .46, '#233044', 14);
  disc(false, -3.04, -.29, 1.35, .33, .33, cream, 14);
  endPanel(-3.05, [[-.55, 1.35], [-.29, 1.25], [-.03, 1.35], [-.29, 1.45]], pine);
  endPanel(-3.06, [[-.42, 1.30], [-.29, 1.35], [-.19, 1.63]], copper);
  endPanel(-3.06, [[-.42, 1.30], [-.29, 1.35], [-.39, 1.07]], steel);
  for (const x of [.41, .80]) {
    beam([x, 1.08, -2.87], [x, 2.84, -2.87], .039, .039, steel);
    beam([x, 2.84, -2.87], [x, 2.84, -2.42], .039, .039, steel);
    beam([x, 1.08, -2.87], [x, 1.08, -2.76], .039, .039, steel);
  }
  for (const y of [1.19, 1.51, 1.83, 2.15, 2.47, 2.79])
    body.box(.605, y, -2.89, .41, .067, .071, gold);

  // Galerie chargée d'une tente, d'un tapis roulé et de deux bidons corail.
  for (const z of [-1.90, -1.05, -.20, .65, 1.50])
    body.box(0, 2.85, z, 1.92, .075, .11, steel);
  for (const x of [-.94, .94]) {
    body.box(x, 3.06, -.20, .075, .075, 3.55, steel);
    for (const z of [-1.90, -.20, 1.50]) body.box(x, 2.89, z, .075, .20, .075, steel);
  }
  pillow(-.29, 2.925, -.28, 1.20, .44, 2.85, .15, gold);
  for (const z of [-1.14, .58]) {
    pillow(-.29, 2.914, z, 1.24, .47, .16, .077, '#a74634');
    body.box(-.29, 3.38, z, .23, .014, .175, cream);
  }
  const roll = (i, z) => [.62 + .214 * Math.cos(i * Math.PI / 6),
    3.14 + .214 * Math.sin(i * Math.PI / 6), z];
  for (let i = 0; i < 12; i++)
    body.quad(roll(i, -.42), roll(i + 1, -.42), roll(i + 1, 1.40), roll(i, 1.40),
      '#30c6bb', .84 + .15 * Math.sin(i * Math.PI / 6));
  for (const z of [-.42, 1.40]) {
    disc(false, z, .62, 3.14, .214, .214, mint);
    disc(false, z + Math.sign(z) * .007, .62, 3.14, .12, .12, pine);
  }
  for (const z of [-1.47, -.88]) {
    pillow(.61, 2.925, z, .44, .40, .52, .085, copper);
    pillow(.61, 3.30, z, .22, .08, .125, .034, cream);
  }
}

function solaire(body, {sidePanel, endPanel, disc, pillow, beam}) {
  const end = 2.16, petrol = '#123b5a', lagoon = '#00baae';
  const yellow = '#ffce24', orange = '#ff8427', sky = '#4db9cf';
  body.shell([[.89, .31, 1.92, .25], [1.045, .43, 2.08, .31],
    [1.10, .63, end, .30]], petrol);
  body.shell([[1.10, .63, end, .30], [1.10, .75, end, .30]], orange);
  body.shell([[1.10, .75, end, .30], [1.10, 1.38, end, .30]], yellow);
  body.shell([[1.10, 1.38, end, .30], [1.10, 2.29, 1.84, .30]], petrol);
  body.shell([[1.10, 2.29, 1.84, .30], [1.09, 2.38, 1.84, .30],
    [1.02, 2.45, 1.78, .29], [.89, 2.49, 1.66, .28]], yellow);

  for (const side of [-1, 1]) {
    const x = side * 1.11;
    const frames = [[-1.78, -.92, -.83, -1.51], [-.845, -.09, .01, -.75],
      [-.015, .80, .90, .09], [.875, 1.78, 1.51, .98]];
    for (const [a, b, c, d] of frames) {
      body.glazing(0, () => sidePanel(x, [[a + .095, 1.45], [b - .095, 1.45], [b, 1.55], [c, 2.13],
        [c - .09, 2.23], [d + .09, 2.23], [d, 2.13], [a, 1.55]], '#247ba2'));
      body.glazing(1, () => sidePanel(x + side * .006, [[a + (d - a) * .36 + .01, 1.76],
        [b + (c - b) * .64 - .01, 1.92],
        [c - .05, 2.11], [c - .12, 2.18], [d + .12, 2.18], [d + .05, 2.10]], sky));
      body.glazing(2, () => sidePanel(x + side * .012, [[d + .10, 2.05], [d + .20, 2.12],
        [c - .21, 2.12], [c - .31, 2.05]], '#b6f7ff'));
    }
    // Ruban bicolore et médaillon de charge.
    sidePanel(x, [[-1.83, 1.14], [-1.83, 1.32], [0, 1.09], [0, .89]], lagoon);
    sidePanel(x, [[0, .89], [0, 1.09], [1.83, 1.32], [1.83, 1.14]], lagoon);
    disc(true, side * 1.12, 0, 1.03, .39, .39, '#fff2aa');
    disc(true, side * 1.13, 0, 1.03, .334, .334, petrol);
    sidePanel(side * 1.14, [[-.19, .985], [.055, 1.29], [.16, 1.29], [.02, .985]], yellow);
    sidePanel(side * 1.145, [[-.045, 1.08], [.205, 1.08], [-.13, .755]], yellow);
    beam([side * 1.06, 2.04, 1.42], [side * 1.24, 2.04, 1.53], .036, .036, petrol);
    pillow(side * 1.25, 1.91, 1.53, .145, .24, .17, .065, yellow);
  }
  for (const sign of [-1, 1]) {
    // Les reflets restent plaqués sur la baie inclinée.
    const glass = (x, y, offset) => [x, y, sign * (end - (y - 1.38) * .32 / .91 + offset)];
    const facet = (points, offset, color) => {
      const v = points.map(([x, y]) => glass(x, y, offset));
      for (let i = 1; i < v.length - 1; i++) body.tri(v[0], v[i], v[i + 1], color);
    };
    body.glazing(0, () => facet([[-.65, 1.46], [.65, 1.46], [.776, 1.58], [.776, 2.11],
      [.64, 2.23], [-.64, 2.23], [-.776, 2.11], [-.776, 1.58]], .010, '#247ba2'));
    body.glazing(1, () => facet([[-.776, 1.67], [.776, 1.96], [.776, 2.11], [.64, 2.23],
      [-.64, 2.23], [-.776, 2.11]], .016, sky));
    for (const x of [-.47, -.24])
      body.glazing(2, () => facet([[x, 1.86], [x + .13, 1.885], [x + .38, 2.17], [x + .25, 2.17]],
        .022, '#b6f7ff'));
    pillow(0, .48, sign * 2.09, 1.81, .155, .27, .065, lagoon);
  }
  // Petite prise d'air incurvée, deux joues couleur mandarine.
  for (const side of [-1, 1]) {
    disc(false, 2.174, side * .37, .88, .082, .05, orange);
    endPanel(2.174, [[0, .85], [side * .11, .855], [side * .11, .93], [0, .92]], petrol);
    endPanel(2.174, [[side * .11, .855], [side * .21, .94], [side * .21, 1], [side * .11, .93]], petrol);
  }
  for (const y of [.87, 1.02, 1.17])
    pillow(0, y, -2.158, .78, .07, .065, .027, petrol);

  // Deux modules photovoltaïques encadrés de menthe, cellules indigo à pans coupés.
  for (const moduleZ of [-.78, .78]) {
    pillow(0, 2.47, moduleZ, 1.62, .108, 1.47, .045, '#91f8e6');
    for (let col = 0; col < 4; col++) {
      for (let row = 0; row < 3; row++) {
        const x = (col - 1.5) * .382, z = moduleZ + (row - 1) * .445;
        const rim = [[-.14, -.20], [.14, -.20], [.175, -.165], [.175, .165], [.14, .20],
          [-.14, .20], [-.175, .165], [-.175, -.165]];
        const points = rim.map(([dx, dz]) => [x + dx, 2.586, z + dz]);
        for (let i = 1; i < points.length - 1; i++)
          body.tri(points[0], points[i], points[i + 1], i < 4 ? '#4755cb' : '#293c97');
      }
    }
  }
}

module.exports = [
  {id: 'bivouac', name: 'Le Bivouac', width: 2.36, length: 5.56, height: 3.394,
    headlamp: [.89, 1.08, 2.80], taillamp: [.93, .98, -2.80], axles: [-1.92, -.86, 1.81], build: bivouac},
  {id: 'solaire', name: 'Navette Solaire', width: 2.20, length: 4.32, height: 2.586,
    headlamp: [.68, .98, 2.19], taillamp: [.68, .98, -2.19], axles: [-1.33, 1.30], build: solaire}
];
