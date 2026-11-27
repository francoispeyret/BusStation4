// Les carrosseries sont dessinées en mètres, l'avant du bus vers +Z.
function belvedere(body, {pane, beam, endPanel, sidePanel, signboard}) {
  const turquoise = '#22898a', ivory = '#ffedc4', rail = '#ffe0a0', deck = '#aa7147';
  body.shell([[1.02, .32, 2.91, .20], [1.19, .57, 3.11, .23],
    [1.19, 1.30, 3.11, .23]], turquoise);
  body.shell([[1.19, 1.30, 3.11, .23], [1.19, 1.43, 3.11, .23]], ivory);

  for (const side of [-1, 1]) {
    body.box(side * 1.12, 1.43, 0, .14, 1.04, 5.78, turquoise);
    for (const sign of [-1, 1]) {
      const x = side * 1.19, z = sign * 3.108;
      body.quad([x, 1.43, sign * 2.89], [side * 1.04, 1.43, z],
        [side * 1.04, 2.47, z], [x, 2.47, sign * 2.89], turquoise, .87);
    }
    for (const z of [-2.20, -1.11, -.02, 1.07, 2.16])
      pane(true, side * 1.194, z, 1.51, 1.02, .81, '#4c8293');
    // Le ruban remonte vers le pont panoramique à l'arrière.
    for (const [start, end, low, high] of [[-2.81, -2.13, 1.16, 1.16],
      [-2.13, -1.49, 1.16, .96], [-1.49, 2.82, .96, .96]]) {
      sidePanel(side * 1.197, [[start, low], [end, high],
        [end, high + .08], [start, low + .08]], '#ffd078');
    }
  }
  // Deux vantaux vitrés pour la montée à bord, juste derrière la cabine.
  for (const z of [.54, 1.07, 1.60])
    body.box(1.215, .56, z, .024, 1.77, .031, '#35555b');
  body.box(1.215, .55, 1.07, .024, .035, 1.09, ivory);
  for (const sign of [-1, 1]) {
    body.box(0, 1.43, sign * 3.028, 2.08, 1.04, .16, turquoise);
    pane(false, sign * 3.115, 0, 1.50, 1.98, .84, '#4c8293');
    body.box(0, 1.54, sign * 3.135, .043, .75, .018, '#2b424a');
    body.box(0, .48, sign * 3.10, 2.11, .105, .12, ivory);
    signboard(sign, sign * 3.123, 1.06, 'TOUR', .040);
  }
  for (const x of [-.43, .43])
    endPanel(3.14, [[x - .27, 1.62], [x - .25, 1.59], [x + .22, 1.70],
      [x + .22, 1.73]], '#304752');
  for (const y of [.70, .78, .86])
    body.box(0, y, -3.124, .82, .033, .022, '#376969');

  // Plancher découpé au-dessus de l'escalier, côté droit de la plate-forme arrière.
  body.box(0, 2.40, .72, 2.26, .13, 4.53, deck);
  body.box(-.46, 2.40, -2.26, 1.34, .13, 1.43, deck);
  for (let step = 0; step < 7; step++) {
    const y = 1.40 + step * .16, z = -2.88 + step * .20;
    body.box(.67, y, z, .87, .15, .21, '#975f41');
    body.box(.67, y + .135, z - .092, .87, .018, .025, ivory);
  }
  beam([.21, 2.62, -2.83], [.21, 3.11, -1.54], .035, .035, rail);
  for (const [z, height] of [[-2.83, .15], [-1.54, .60]])
    body.box(.21, 2.51, z, .05, height, .05, rail);

  for (const side of [-1, 1]) {
    const x = side * 1.11;
    body.box(x, 2.43, 0, .115, .39, 5.94, turquoise);
    for (const z of [-2.92, -1.48, 0, 1.48, 2.92])
      body.box(x, 2.79, z, .055, .42, .055, rail);
    body.box(x, 3.18, 0, .075, .055, 5.90, ivory);
  }
  body.box(0, 2.43, -2.98, 2.22, .39, .11, turquoise);
  body.box(0, 3.18, -2.93, 2.22, .055, .075, ivory);
  body.box(0, 2.79, -2.94, .055, .43, .055, rail);

  // Sièges jumelés de part et d'autre de l'allée. Le dossier penche vers l'arrière.
  for (const [row, z] of [-.99, -.05, .89, 1.83].entries()) {
    const upholstery = row % 2 ? '#eb7547' : '#f7ae4e';
    for (const x of [-.61, .61]) {
      body.box(x, 2.53, z, .31, .20, .28, '#394f55');
      body.box(x, 2.72, z, .85, .105, .43, upholstery);
      beam([x, 2.78, z - .17], [x, 3.12, z - .26], .047, .047, '#876847');
      const back = (dx, y, offset = 0) => [x + dx, y, z - .22 - (y - 2.78) * .22 + offset];
      body.quad(back(-.43, 2.80), back(.43, 2.80), back(.39, 3.15), back(-.39, 3.15), upholstery);
      body.quad(back(-.39, 3.15), back(.39, 3.15), back(.35, 3.20), back(-.35, 3.20), ivory);
      body.quad(back(-.43, 2.80, .03), back(-.39, 3.15, .03),
        back(.39, 3.15, .03), back(.43, 2.80, .03), upholstery);
    }
  }

  // Saute-vent avant à trois pans, plus haut que les mains courantes.
  body.box(0, 2.43, 2.97, 2.22, .40, .12, turquoise);
  endPanel(3.043, [[-1.06, 2.83], [1.06, 2.83], [.96, 3.46],
    [.76, 3.51], [-.76, 3.51], [-.96, 3.46]], '#446879');
  endPanel(3.051, [[-.99, 2.89], [.99, 2.89], [.91, 3.42], [.74, 3.46],
    [-.74, 3.46], [-.91, 3.42]], '#80b7bd');
  body.box(0, 2.84, 3.053, .052, .63, .02, ivory);
}

function lilas(body, {pane, endPanel, sidePanel, signboard}) {
  const plum = '#78395f', cream = '#ffe4ac', brass = '#d3a454', timber = '#9f5d40';
  const glass = '#577783';
  body.shell([[.98, .34, 2.64, .22], [1.12, .54, 2.83, .24],
    [1.12, 1.23, 2.83, .24]], plum);
  body.shell([[.87, 1.22, 2.59, .14], [.87, 2.53, 2.59, .14]], timber);
  body.shell([[1.12, 1.22, 2.01, .13], [1.12, 2.50, 2.01, .13]], cream);
  body.shell([[1.14, 2.50, 2.76, .25], [1.16, 2.61, 2.79, .26]], brass);
  body.shell([[1.16, 2.61, 2.79, .26], [1.06, 2.74, 2.65, .27],
    [.87, 2.82, 2.50, .31]], '#633956');

  // Lanterneau à claire-voie et double corniche en saillie.
  body.shell([[.67, 2.81, 2.16, .16], [.67, 3.15, 2.16, .16]], timber);
  body.shell([[.73, 3.15, 2.24, .19], [.73, 3.22, 2.24, .20]], cream);
  body.shell([[.73, 3.22, 2.24, .20], [.64, 3.31, 2.15, .25],
    [.46, 3.37, 1.99, .26]], '#79495e');
  for (const side of [-1, 1]) {
    for (const z of [-1.63, -.98, -.33, .32, .97, 1.62])
      body.box(side * .674, 2.88, z, .015, .19, .52, '#97b7ae');
    for (const z of [-1.51, -.755, 0, .755, 1.51]) {
      const x = side * 1.126;
      pane(true, x, z, 1.59, .65, .80, glass);
      // Cadres à panneaux et traverses peintes sous les baies.
      body.box(x, 1.29, z, .018, .23, .65, timber);
      body.box(x + side * .012, 1.324, z, .016, .16, .57, plum);
      body.box(x + side * .014, 2.13, z, .039, .047, .62, '#ae774d');
    }
    sidePanel(side * 1.125, [[-2.55, 1.09], [2.55, 1.09],
      [2.55, 1.15], [-2.55, 1.15]], brass);
    for (const sign of [-1, 1]) {
      const z = sign * 2.32;
      pane(true, side * .877, z, 1.66, .40, .69, glass);
      body.box(side * 1.005, 1.23, sign * 2.61, .054, 1.28, .054, brass);
      body.box(side * 1.035, 1.40, z, .05, .06, .57, cream);
    }
  }
  for (const sign of [-1, 1]) {
    const end = sign * 2.598;
    for (const x of [-.44, .44]) pane(false, end, x, 1.55, .72, .82, glass);
    body.box(0, 1.27, sign * 2.602, 1.55, .075, .032, brass);
    body.box(0, .49, sign * 2.833, 1.88, .095, .11, '#493d48');
    signboard(sign, sign * 2.618, 2.20, 'LILAS', .039);
    // Losange de la ligne sous la girouette, visible depuis la caméra de poursuite.
    const badgeZ = sign * 2.841;
    endPanel(badgeZ, [[-.23, .88], [0, .69], [.23, .88], [0, 1.07]], brass);
    endPanel(badgeZ + sign * .006, [[-.13, .88], [0, .77], [.13, .88], [0, .99]], cream);
    for (const x of [-.42, 0, .42])
      body.box(x, 2.88, sign * 2.164, .32, .19, .012, '#97b7ae');
  }
}

module.exports = [
  {id: 'belvedere', name: 'Le Belvédère', width: 2.38, length: 6.22, height: 3.51,
    headlamp: [.89, .86, 3.132], taillamp: [.90, .89, -3.132], axles: [-1.93, 1.98], build: belvedere},
  {id: 'lilas', name: 'Tramway des Lilas', width: 2.24, length: 5.66, height: 3.37,
    headlamp: [.82, .87, 2.857], taillamp: [.84, .86, -2.857], axles: [-1.71, 1.71], build: lilas}
];
