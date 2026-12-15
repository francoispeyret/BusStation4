// Les sections successives donnent sa forme à la caisse. Trois pans par coin
// gardent une grande face plane pour poser les vitres et les décors.
function join(mesh, lower, upper, color) {
  for (let i = 0; i < lower.length; i++) {
    const j = (i + 1) % lower.length;
    mesh.quad(lower[i], lower[j], upper[j], upper[i], color);
  }
}

function close(mesh, ring, color) {
  for (let i = 1; i < ring.length - 1; i++) mesh.tri(ring[0], ring[i], ring[i + 1], color);
}

function coachBody(BusMesh) {
  const mesh = new BusMesh.Mesh();
  // Comme pour les phares, le rouge transporte le matériau jusqu’à bake.gd.
  function tag(start, material) {
    for (let i = start + 3; i < mesh.data.length; i += 6) mesh.data[i] += 2 * material;
  }
  mesh.glazing = (layer, draw) => {
    const start = mesh.data.length;
    draw();
    tag(start, 5 + layer);
  };
  mesh.shell = (levels, color, center = 0) => {
    const start = mesh.data.length;
    let last;
    for (const [w, y, l, r] of levels) {
      const row = [];
      for (const [sx, sz] of [[-1,-1], [1,-1], [1,1], [-1,1]]) {
        const corner = [[0, 1], [.134, .50], [.50, .134], [1, 0]];
        if (sx !== sz) corner.reverse();
        for (const [dx, dz] of corner) row.push([sx*(w-r*dx), y, center+sz*(l-r*dz)]);
      }
      if (last) join(mesh, last, row, color);
      else if (!mesh.data.length) close(mesh, row.slice().reverse(), '#282c42');
      last = row;
    }
    close(mesh, last, color);
    tag(start, 8);
  };
  return mesh;
}

function shapes(body) {
  // Petite pièce moulée, coupée sur les douze arêtes. Y désigne la base.
  function pillow(x, y, z, width, height, length, cut, color) {
    const w = width/2, l = length/2;
    const c = Math.min(cut, w*.8, l*.8, height*.42);
    const section = (h, bevel) => {
      const a = w-bevel, b = l-bevel, k = c-bevel*.7;
      return [[-a+k,-b],[a-k,-b],[a,-b+k],[a,b-k],[a-k,b],[-a+k,b],[-a,b-k],[-a,-b+k]]
        .map(([u,v]) => [x+u,y+h,z+v]);
    };
    const loops = [section(0,c*.66), section(c,0), section(height-c,0), section(height,c*.66)];
    for (let i = 1; i < loops.length; i++) join(body, loops[i-1], loops[i], color);
    close(body, loops[0].reverse(), color);
    close(body, loops[3], color);
  }

  function orb(x, y, z, rx, ry, rz, color, count = 10) {
    // Les pôles plats évitent les triangles minuscules aux deux extrémités.
    const loops = [-.96, -.58, 0, .58, .96].map(t => Array.from({length: count}, (_, i) => {
      const a = 2*Math.PI*i/count, r = Math.sqrt(1-t*t);
      return [x+rx*r*Math.cos(a), y+ry*t, z+rz*r*Math.sin(a)];
    }));
    for (let i = 1; i < loops.length; i++) join(body, loops[i-1], loops[i], color);
    close(body, loops[0].reverse(), color);
    close(body, loops.at(-1), color);
  }
  return {pillow, orb};
}

// Flanc épais, jante ivoire et cinq ajours décalés du moyeu pour lire la rotation.
function wheel(BusMesh, side, radius, accent = '#5798ae') {
  const mesh = new BusMesh.Mesh();
  const point = (d, r, a) => [side*d, radius*r*Math.cos(a), radius*r*Math.sin(a)];
  const ring = (d, r) => Array.from({length: 14}, (_, i) => point(d,r,Math.PI*i/7));
  let last = ring(-.18,.85);
  close(mesh, last, '#222337');
  for (const [depth, size, color] of [
    [-.12,1,'#29293c'], [.10,1,'#242638'], [.155,.89,'#37394d'],
    [.16,.68,'#242438'], [.17,.52,'#fff6db'], [.15,.31,accent],
    [.19,.25,'#25304a'], [.205,.20,'#ffe5a0']
  ]) {
    const next = ring(depth, size);
    join(mesh, last, next, color);
    last = next;
  }
  close(mesh, last, '#fff0bd');
  for (let i = 0; i < 5; i++) {
    const angle = 2*Math.PI*i/5;
    mesh.quad(...[[.34,-.14], [.44,-.21], [.44,.21], [.34,.14]]
      .map(([r,a]) => point(.169, r, angle+a)), '#343044');
  }
  return mesh;
}

module.exports = {coachBody, shapes, wheel};
