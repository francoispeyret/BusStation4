const TAU = 2 * Math.PI;

function offset(point, direction, distance) {
  return point.map((value, i) => value + direction[i] * distance);
}

// Repère orthonormé commun aux sections des tubes et aux pointes inclinées.
function frame(start, end) {
  const delta = end.map((value, i) => value - start[i]);
  const length = Math.hypot(...delta);
  const axis = delta.map(value => value / length);
  const ref = Math.abs(axis[1]) < 0.9 ? [0, 1, 0] : [0, 0, 1];
  const dot = ref[0] * axis[0] + ref[1] * axis[1] + ref[2] * axis[2];
  const projection = offset(ref, axis, -dot);
  const span = Math.hypot(...projection);
  const u = projection.map(value => value / span);
  const v = [axis[1]*u[2] - axis[2]*u[1], axis[2]*u[0] - axis[0]*u[2], axis[0]*u[1] - axis[1]*u[0]];
  return {axis, u, v, length};
}

function ring(center, axes, radius, sides, bevel = 0) {
  return Array.from({length: sides}, (_, i) => {
    const angle = TAU * i / sides;
    const c = Math.cos(angle), s = Math.sin(angle);
    return center.map((value, j) => value + radius * (c * axes.u[j] + s * axes.v[j]) + c * bevel * axes.axis[j]);
  });
}

function band(mesh, first, next, color) {
  for (let i = 0; i < first.length; i++) {
    const j = (i + 1) % first.length;
    mesh.quad(first[i], first[j], next[j], next[i], color, 0.90 + 0.08 * Math.cos(TAU*i/first.length));
  }
}

function cap(mesh, loop, color) {
  for (let i = 1; i + 1 < loop.length; i++) mesh.tri(loop[0], loop[i], loop[i+1], color);
}

function markSteel(mesh, start) {
  // Le bake Godot lit l'indice de matériau dans le canal rouge du flux BS3.
  for (let i = start + 3; i < mesh.data.length; i += 6) mesh.data[i] += 6;
}

function scrapKit(body, BusMesh) {
  function spike(base, tip, radius, color) {
    const axes = frame(base, tip);
    const foot = ring(base, axes, radius * 1.18, 5);
    const collar = ring(offset(base, axes.axis, radius * 0.24), axes, radius, 5);
    band(body, foot, collar, '#8e644a');
    for (let i = 0; i < collar.length; i++) {
      body.tri(collar[i], collar[(i+1) % collar.length], tip, color, [1, .82, .7, .87, .96][i]);
    }
  }

  function exhaust(start, end, radius, metalColor, lipColor) {
    const axes = frame(start, end);
    const section = (distance, size, bevel = 0) =>
      ring(offset(start, axes.axis, distance), axes, radius * size, 14, bevel);
    const length = axes.length;
    const first = section(0, .85);
    let previous = first;
    // Le profil continu forme les deux brides, puis redescend à l'intérieur de la bouche.
    for (const [distance, size, bevel, color] of [
      [.06*length, 1, 0, metalColor],
      [.19*length, 1, 0, metalColor], [.20*length, 1.065, 0, lipColor],
      [.26*length, 1.065, 0, '#907458'], [.27*length, 1, 0, lipColor],
      [.71*length, 1, 0, metalColor], [.72*length, 1.055, 0, lipColor],
      [.76*length, 1.055, 0, '#776553'], [.77*length, 1, 0, lipColor],
      [.93*length, 1.01, .13*radius, metalColor], [length, 1.045, .20*radius, lipColor],
      [length, .86, .20*radius, '#c5ada1'], [.90*length, .85, .10*radius, '#564945'],
      [.56*length, .80, 0, '#302e30']
    ]) {
      const next = section(distance, size, bevel);
      band(body, previous, next, color);
      previous = next;
    }
    cap(body, previous, '#191b20');
    cap(body, first.reverse(), '#534c46');
  }

  function barbedWire(points) {
    let covered = 0;
    let nextBarb = .14;
    for (let i = 1; i < points.length; i++) {
      const a = points[i-1], b = points[i];
      if (a.every((value, j) => value === b[j])) continue;
      const axes = frame(a, b);
      BusMesh.beam(body, a, b, .019, .019, '#b2a08b');
      for (; nextBarb < covered + axes.length; nextBarb += .35) {
        const knot = offset(a, axes.axis, nextBarb - covered);
        const rear = offset(knot, axes.axis, -.036), front = offset(knot, axes.axis, .036);
        BusMesh.beam(body, rear, front, .031, .031, '#6e574a');
        // Une paire relevée et une troisième pointe en travers restent visibles en plongée.
        spike(knot, offset(front, axes.u, .092), .025, '#d4c5ac');
        spike(knot, offset(rear, axes.u, -.081), .024, '#b8a28d');
        spike(knot, offset(rear, axes.v, .081), .022, '#a69483');
      }
      covered += axes.length;
    }
  }
  function steel(draw) {
    return (...args) => {
      const start = body.data.length;
      draw(...args);
      markSteel(body, start);
    };
  }
  return {spike: steel(spike), exhaust: steel(exhaust), barbedWire: steel(barbedWire)};
}

function steelWheel(BusMesh, side, radius, spoked) {
  const mesh = new BusMesh.Mesh();
  const axes = {axis: [side, 0, 0], u: [0, 1, 0], v: [0, 0, side]};
  const point = (depth, size, angle) =>
    [side * radius * depth, radius * size * Math.cos(angle), side * radius * size * Math.sin(angle)];
  const circle = (depth, size) => ring([side * radius * depth, 0, 0], axes, radius * size, 20);
  // La bande extérieure est en acier poli jusque sur la surface de roulement.
  const innerEdge = circle(-.32, .78);
  const outerRim = circle(.27, .80);
  let previous = innerEdge;
  for (const [depth, size, color] of [
    [-.32, .94, '#747778'], [-.24, 1, '#a1a3a1'], [.17, 1, '#8c9398'],
    [.26, .95, '#d0cbc0'], [.28, .86, '#b9b5a9']
  ]) {
    const next = circle(depth, size);
    band(mesh, previous, next, color);
    previous = next;
  }
  band(mesh, previous, outerRim, '#e2d6bf');
  band(mesh, outerRim, innerEdge, '#726459');

  const hub = circle(.21, .33);
  if (spoked) {
    for (let i = 0; i < 7; i++) {
      const angle = TAU*i/7;
      const corners = [[.23, -.22], [.83, -.09], [.83, .08], [.23, .22]];
      const outline = depth => corners.map(([size, delta]) => point(depth, size, angle + delta));
      const back = outline(-.13), front = outline(.12);
      band(mesh, back, front, '#675e54');
      mesh.quad(...front, '#b4ada0');
      mesh.quad(...back.reverse(), '#87837a');
    }
  } else {
    const dish = circle(.075, .60);
    band(mesh, outerRim, dish, '#929596');
    band(mesh, dish, hub, '#b4ac99');
    cap(mesh, innerEdge.slice().reverse(), '#817a6f');
  }
  const axle = circle(-.33, .32);
  band(mesh, axle, hub, '#776c60');
  cap(mesh, axle.reverse(), '#655f53');
  const bevel = circle(.30, .28);
  const boss = circle(.34, .20);
  band(mesh, hub, bevel, '#827467');
  band(mesh, bevel, boss, '#c1b5a1');
  cap(mesh, boss, '#a29e94');

  for (let i = 0; i < 6; i++) {
    const location = point(.30, .248, TAU*i/6);
    const bottom = ring(location, axes, radius*.049, 6);
    const top = ring(offset(location, axes.axis, radius*.037), axes, radius*.041, 6);
    band(mesh, bottom, top, '#68615c');
    cap(mesh, top, '#d4c3aa');
  }
  markSteel(mesh, 0);
  return mesh;
}

module.exports = {scrapKit, steelWheel};
