// Le Mistral, car panoramique des années cinquante.
module.exports = {
  id: 'mistral',
  name: 'Le Mistral',
  width: 2.32, length: 6.30, height: 2.92,
  headlamp: [.81, 1.04, 3.17],
  taillamp: [.84, .95, -3.17],
  axles: [-1.94, 1.98],
  build(body, {pane, sidePanel, endPanel, signboard, beam, disc, pillow}) {
    const coral = '#ff5d52', berry = '#ba3554', cream = '#fff2c9', chrome = '#cdf6f0';
    const glass = '#317da0', sky = '#6bd3df', navy = '#204566';
    body.shell([[.91, .34, 2.85, .36], [1.09, .51, 3.06, .34],
      [1.14, .68, 3.13, .33]], berry);
    body.shell([[1.14, .68, 3.13, .33], [1.16, .91, 3.15, .31],
      [1.16, 1.37, 3.15, .31]], coral);
    body.shell([[1.16, 1.37, 3.15, .31], [1.15, 1.48, 3.12, .30],
      [1.15, 2.39, 2.85, .32], [1.08, 2.54, 2.74, .36],
      [.90, 2.64, 2.57, .38]], cream);

    // Toit panoramique bombé, vitré jusqu'aux épaules de la caisse.
    body.shell([[.95, 2.59, 2.43, .22], [.74, 2.81, 2.22, .20],
      [.51, 2.90, 2.04, .18]], cream);
    for (const side of [-1, 1]) {
      const shoulder = (z, t, lift = 0) =>
        [side * (.95 - .21 * t + lift), 2.59 + .22 * t + lift, z];
      const top = (z, t) => [side * (.75 - .23 * t), 2.82 + .09 * t, z];
      for (let bay = 0; bay < 5; bay++) {
        const a = -1.96 + bay * .80, b = a + .72;
        body.glazing(0, () => body.quad(shoulder(a, .12, .01), shoulder(b, .12, .01),
          top(b, 0), top(a, 0), glass));
        body.glazing(1, () => body.quad(shoulder(a + .07, .56, .016), shoulder(b - .15, .56, .016),
          shoulder(b - .07, .86, .016), shoulder(a + .15, .86, .016), sky));
        body.glazing(1, () => body.quad(top(a, 0), top(b, 0), top(b, 1), top(a, 1), '#50b4cd'));
        body.glazing(0, () => body.quad(top(a, 1), top(b, 1), [side * .045, 2.91, b],
          [side * .045, 2.91, a], glass));
        body.glazing(1, () => body.quad([side * .24, 2.92, a], [side * .32, 2.92, a],
          [side * .49, 2.92, b], [side * .41, 2.92, b], sky));
      }
      for (let bay = 0; bay < 6; bay++)
        pane(true, side * 1.159, -2.135 + bay * .854, 1.49, .789, .86, glass);

      // L'aileron rétro prolonge le double ruban de chrome et porte un œil de chat.
      const fin = [[-3.13, 1.02], [-3.15, 2.14], [-3.06, 2.33],
        [-2.88, 2.28], [-2.35, 1.61], [-1.12, 1.13]];
      const inner = side * 1.035, outer = side * 1.20;
      sidePanel(outer, fin, coral);
      sidePanel(inner, fin, coral);
      for (let edge = 0; edge < fin.length; edge++) {
        const [a, u] = fin[edge], [b, v] = fin[(edge + 1) % fin.length];
        body.quad([inner, u, a], [outer, u, a], [outer, v, b], [inner, v, b],
          edge === 0 || edge === 5 ? berry : chrome);
      }
      sidePanel(side * 1.21, [[-3.02, 2.08], [-2.34, 1.46], [-2.34, 1.26],
        [-3.02, 1.77]], cream);
      sidePanel(side * 1.21, [[-2.34, 1.46], [-1.39, 1.14], [-2.34, 1.26]], cream);
      pillow(side * 1.12, 1.70, -3.135, .165, .42, .12, .05, '#ffb333');
      const ribbon = [[-1.74, 1.16], [-.08, .95], [1.52, 1.13], [2.78, 1.32]];
      for (let i = 1; i < ribbon.length; i++) {
        const [a, u] = ribbon[i - 1], [b, v] = ribbon[i];
        sidePanel(side * 1.168, [[a, u], [b, v], [b, v + .092], [a, u + .092]], chrome);
        sidePanel(side * 1.168, [[a, u - .07], [b, v - .07], [b, v - .035], [a, u - .035]], berry);
      }
      disc(true, side * 1.177, -.10, 1.04, .22, .22, cream);
      disc(true, side * 1.185, -.10, 1.04, .16, .16, '#15b2b5');
      beam([side * 1.12, 1.91, 2.48], [side * 1.33, 2.04, 2.59], .033, .031, chrome);
      pillow(side * 1.33, 1.95, 2.59, .168, .234, .15, .067, coral);
      disc(false, 2.511, side * 1.33, 2.065, .065, .093, glass, 8);
    }

    for (const sign of [-1, 1]) {
      for (const side of [-1, 1]) {
        // Pare-brise en deux parties inclinées sous le pavillon crème.
        const panel = (points, inset, color) => {
          const v = points.map(([x, y]) =>
            [side * x, y, sign * (3.12 - (y - 1.48) * .27 / .91 + inset)]);
          for (let i = 1; i < v.length - 1; i++) body.tri(v[0], v[i], v[i + 1], color);
        };
        panel([[.027, 1.51], [.72, 1.51], [.835, 1.65], [.79, 2.24],
          [.68, 2.36], [.027, 2.36]], .008, navy);
        body.glazing(0, () => panel([[.065, 1.55], [.70, 1.55], [.79, 1.67], [.75, 2.22],
          [.66, 2.32], [.065, 2.32]], .017, glass));
        body.glazing(1, () => panel([[.065, 1.87], [.76, 2.06], [.75, 2.22], [.66, 2.32],
          [.065, 2.32]], .024, sky));
        body.glazing(2, () => panel([[.18, 2.05], [.3, 2.08], [.55, 2.26], [.44, 2.26]], .031, '#c6fbf3'));
        endPanel(sign * 3.16, [[0, 1.17], [side * .77, 1.34],
          [side * .77, 1.27], [0, 1.07]], chrome);
      }
      disc(false, sign * 3.167, 0, 1.24, .12, .12, cream);
      disc(false, sign * 3.174, 0, 1.24, .077, .077, '#15b2b5');
      pillow(0, .49, sign * 3.065, 2.04, .205, .27, .083, chrome);
      body.box(0, .56, sign * 3.20, 1.14, .045, .013, '#5294a1');
    }
    for (let i = 0; i < 3; i++)
      pillow(0, .755 + i * .10, -3.142, .81 + i * .11, .061, .07, .026, berry);
    signboard(1, 3.165, .756, 'MISTRAL', .034);
  }
};
