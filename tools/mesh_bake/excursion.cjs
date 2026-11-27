// Les deux carrosseries sont dessinées en mètres, avec l'avant vers +Z.
function bivouac(body, {pane, sidePanel, endPanel, signboard, beam}) {
  const halfWidth = 1.18;
  const end = 2.78;
  const steel = '#384948';
  const copper = '#d9874e';
  body.shell([[1.02, .36, 2.52, .15], [halfWidth, .63, end, .16],
    [halfWidth, 1.48, end, .16]], '#6b7852');
  body.shell([[halfWidth, 1.48, end, .16], [halfWidth, 2.53, end, .16],
    [1.08, 2.73, 2.67, .18]], '#dfcd98');
  body.shell([[1.10, 2.72, 2.68, .18], [1.12, 2.80, 2.70, .20],
    [1.02, 2.86, 2.60, .21]], '#56694f');

  for (const side of [-1, 1]) {
    const x = side * (halfWidth + .012);
    for (const z of [-1.88, -.85, .18, 1.21, 2.08]) {
      pane(true, x, z, 1.71, z > 2 ? .71 : .89, .68, '#527977');
    }
    // Une crête de cuivre et une boussole blanche sur la ceinture kaki.
    const ridge = [[-2.52, 1.10, 1.16], [-1.60, 1.10, 1.18], [-.84, 1.32, 1.43],
      [-.48, 1.21, 1.31], [.42, 1.49, 1.62], [1.15, 1.29, 1.38], [2.50, 1.35, 1.43]];
    for (let i = 1; i < ridge.length; i++) {
      const [left, lowL, highL] = ridge[i - 1], [right, lowR, highR] = ridge[i];
      sidePanel(x, [[left, lowL], [right, lowR], [right, highR], [left, highL]], copper);
    }
    sidePanel(x + side * .004, [[.11, 1.06], [.41, 1.50], [.48, 1.27]], '#fff1c7');
    sidePanel(x + side * .005, [[.41, 1.50], [.71, 1.10], [.48, 1.27]], '#ab633b');
    body.box(side * 1.17, .70, .33, .12, .09, 1.42, steel);
    body.box(side * 1.23, .60, .33, .20, .07, 1.32, '#91978a');
    body.box(side * 1.25, 2.18, 2.32, .22, .045, .07, steel);
    body.box(side * 1.36, 2.04, 2.32, .095, .25, .14, steel);
  }
  for (const sign of [-1, 1]) {
    body.box(0, .48, sign * end, 2.18, .19, .17, steel);
    for (const x of [-.72, .72]) body.box(x, .46, sign * (end + .07), .11, .19, .09, copper);
  }
  for (const x of [-.53, .53]) pane(false, end + .01, x, 1.65, .98, .80, '#608789');
  body.box(0, .86, end, .96, .48, .06, steel);
  for (const y of [.94, 1.06, 1.18]) body.box(0, y, end + .035, .82, .045, .025, '#899287');
  signboard(1, end + .015, 2.46, 'PISTE', .037);
  pane(false, -end - .01, -.34, 1.77, 1.23, .58, '#517577');

  // Roue de secours verticale sur la porte arrière, avec flanc et jante en retrait.
  const tireX = -.40, tireY = 1.40, innerZ = -end - .02, faceZ = innerZ - .20;
  const circle = (radius, i) => {
    const angle = i * Math.PI / 7;
    return [tireX + radius * Math.cos(angle), tireY + radius * Math.sin(angle)];
  };
  const ring = Array.from({length: 14}, (_, i) => circle(.45, i));
  for (let i = 0; i < ring.length; i++) {
    const [x, y] = ring[i], [nx, ny] = ring[(i + 1) % ring.length];
    body.quad([x, y, innerZ], [nx, ny, innerZ], [nx, ny, faceZ], [x, y, faceZ],
      i % 2 ? '#34423f' : '#45514a');
  }
  endPanel(faceZ, ring, '#35423e');
  endPanel(faceZ - .005, ring.map((_, i) => circle(.25, i)), '#c1b891');
  endPanel(faceZ - .011, ring.map((_, i) => circle(.13, i)), '#66705a');
  for (const x of [.44, .80]) beam([x, .86, -end - .09], [x, 2.88, -end - .09], .030, .030, steel);
  for (const y of [1.00, 1.36, 1.72, 2.08, 2.44, 2.80]) {
    body.box(.62, y, -end - .10, .40, .045, .07, '#a8afa0');
  }

  // Galerie ajourée et toile de tente repliée, retenue par deux sangles.
  for (const z of [-1.90, -1.05, -.20, .65, 1.50]) {
    body.box(0, 2.86, z, 1.92, .06, .09, steel);
  }
  for (const x of [-.94, .94]) {
    body.box(x, 3.07, -.20, .055, .055, 3.55, steel);
    for (const z of [-1.90, -.20, 1.50]) body.box(x, 2.89, z, .055, .20, .055, steel);
  }
  body.box(-.27, 2.93, -.49, 1.21, .14, 2.52, '#886345');
  body.box(-.27, 3.07, -.49, 1.17, .25, 2.43, '#dba05e');
  body.box(-.27, 3.32, -.49, 1.10, .055, 2.32, '#e6b77a');
  for (const z of [-1.22, .26]) {
    body.box(-.27, 3.376, z, 1.12, .018, .085, steel);
    for (const x of [-.862, .322]) body.box(x, 3.06, z, .018, .32, .085, steel);
  }
  for (const z of [-1.34, -.70]) {
    body.box(.61, 2.93, z, .34, .38, .50, '#a35b37');
    body.box(.61, 3.31, z, .24, .055, .18, copper);
  }
}

function solaire(body, {sidePanel, beam}) {
  const halfWidth = 1.10;
  const end = 2.16;
  const petrol = '#1b5761';
  const yellow = '#ffcd41';
  body.shell([[.90, .31, 1.94, .26], [1.07, .48, 2.12, .28],
    [halfWidth, .73, end, .29]], petrol);
  body.shell([[halfWidth, .73, end, .29], [halfWidth, 1.39, end, .29]], yellow);
  body.shell([[halfWidth, 1.39, end, .29], [halfWidth, 2.34, 1.85, .30]], '#234b58');
  body.shell([[halfWidth, 2.34, 1.85, .30], [1.08, 2.43, 1.82, .31],
    [.89, 2.51, 1.62, .30]], '#ffdf73');

  for (const side of [-1, 1]) {
    const x = side * (halfWidth + .008);
    const frames = [[-1.77, -.86, -.79, -1.52], [-.80, .04, .13, -.73],
      [.10, .94, 1.04, .19], [1.01, 1.77, 1.53, 1.10]];
    for (const [baseL, baseR, topR, topL] of frames) {
      sidePanel(x, [[baseL, 1.46], [baseR, 1.46], [topR, 2.26], [topL, 2.26]], '#4b909d');
      sidePanel(x + side * .005, [[topL - .03, 2.08], [topR - .04, 2.08],
        [topR - .02, 2.19], [topL, 2.19]], '#80bbc1');
    }
    // Le bandeau bas remonte sur la poupe et laisse place à l'éclair du flanc.
    sidePanel(x, [[-1.83, 1.32], [-1.46, 1.32], [-.99, 1.04], [-1.04, .92]], petrol);
    sidePanel(x, [[-1.04, .92], [1.83, .92], [1.83, 1.04], [-.99, 1.04]], petrol);
    const flash = x + side * .005;
    sidePanel(flash, [[-.53, 1.26], [-.13, 1.26], [-.25, 1.09], [-.63, 1.00]], '#fff4bf');
    sidePanel(flash, [[-.63, 1.00], [-.25, 1.09], [-.32, 1.00]], '#fff4bf');
    sidePanel(flash, [[-.32, 1.00], [-.25, 1.09], [.06, 1.10], [-.40, .80]], '#fff4bf');
    if (side === 1) {
      for (const z of [.95, 1.37, 1.79]) body.box(x + .010, .76, z, .018, .65, .025, petrol);
    }
    body.box(side * 1.15, 1.99, 1.50, .20, .065, .12, petrol);
  }
  for (const sign of [-1, 1]) {
    // Le vitrage suit la pente du nez et de la lunette arrière.
    const glass = (x, y, offset) => [x, y, sign * (end - (y - 1.39) * .31 / .95 + offset)];
    body.quad(glass(-.79, 1.42, .010), glass(.79, 1.42, .010),
      glass(.77, 2.29, .010), glass(-.77, 2.29, .010), '#4e8c98');
    body.quad(glass(-.73, 1.94, .016), glass(.09, 2.16, .016),
      glass(.56, 2.16, .016), glass(-.31, 1.94, .016), '#96c8cb');
    body.box(0, .92, sign * end, 1.68, .105, .028, petrol);
    body.box(0, .56, sign * 2.15, 1.64, .065, .07, '#417078');
  }

  // Deux modules photovoltaïques ont chacun leur châssis et leurs cellules octogonales.
  for (const moduleZ of [-.78, .78]) {
    body.box(0, 2.51, moduleZ, 1.55, .075, 1.44, '#91afb2');
    for (let col = 0; col < 4; col++) {
      for (let row = 0; row < 3; row++) {
        const x = (col - 1.5) * .364;
        const z = moduleZ + (row - 1) * .445;
        const rim = [[-.14, -.20], [.14, -.20], [.169, -.169], [.169, .169],
          [.14, .20], [-.14, .20], [-.169, .169], [-.169, -.169]];
        const points = rim.map(([dx, dz]) => [x + dx, 2.586, z + dz]);
        const color = (row + col) % 2 ? '#2c5280' : '#365f8d';
        for (let i = 1; i < points.length - 1; i++) body.tri(points[0], points[i], points[i + 1], color);
      }
    }
  }
  for (const z of [-1.42, 1.42]) {
    beam([-.78, 2.50, z], [-.78, 2.57, z], .025, .025, petrol);
    beam([.78, 2.50, z], [.78, 2.57, z], .025, .025, petrol);
  }
}

module.exports = [
  {id: 'bivouac', name: 'Le Bivouac', width: 2.36, length: 5.56, height: 3.394,
    headlamp: [.89, 1.08, 2.80], taillamp: [.93, .98, -2.80], axles: [-1.92, -.86, 1.81], build: bivouac},
  {id: 'solaire', name: 'Navette Solaire', width: 2.20, length: 4.32, height: 2.586,
    headlamp: [.68, .98, 2.19], taillamp: [.68, .98, -2.19], axles: [-1.33, 1.30], build: solaire}
];
