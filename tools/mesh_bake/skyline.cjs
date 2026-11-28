// Relief alpin de BS3. Le shader du ciel dessine les nuages.
function skyline({Mesh, random, turn}) {
  const mesh = new Mesh();
  const rng = random(83);
  const sides = 8;
  for (let i = -9; i <= 9; i++) {
    const x = i * 44 + rng() * 16;
    const z = 247 + rng() * 12;
    const height = 31 + rng() * 39;
    const peak = [x + 6 * rng() - 3, height, z + 3];
    const base = [], ridge = [], snow = [];
    for (let j = 0; j < sides; j++) {
      const angle = turn * j / sides;
      const rx = 38 + rng() * 13;
      const rz = 17 + rng() * 9;
      const cos = Math.cos(angle);
      const sin = Math.sin(angle);
      base.push([x + rx * cos, -4, z + rz * sin]);
      ridge.push([x + rx * 0.54 * cos, height * (0.37 + rng() * 0.08), z + rz * 0.52 * sin]);
      snow.push([x + rx * 0.24 * cos, height * (0.65 + rng() * 0.15), z + rz * 0.25 * sin]);
    }
    for (let j = 0; j < sides; j++) {
      const next = (j + 1) % sides;
      const shade = 0.80 + 0.20 * Math.max(0, Math.cos(turn * (j + 0.5) / sides));
      mesh.quad(base[j], base[next], ridge[next], ridge[j], '#95869d', shade);
      mesh.tri(ridge[j], ridge[next], snow[j], '#b39ba6', shade);
      mesh.tri(ridge[next], snow[next], snow[j], '#a493a2', shade);
      mesh.tri(snow[j], snow[next], peak, '#ffe3cc', shade);
    }
  }
  for (let i = -12; i <= 12; i++) {
    const x = i * 25 + rng() * 15;
    const height = 9 + rng() * 17;
    mesh.rings(x, -4, 188 + rng() * 17, [[34, 0, 19], [27, height * 0.41, 14],
      [17, height * 0.74, 7], [4, height, 3]], sides, '#8e977a', rng());
  }
  return mesh;
}

module.exports = {skyline};
