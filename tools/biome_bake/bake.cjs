// Bake the original mesh factories, including both street-facing sides of each village façade.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');

const project = path.resolve(__dirname, '../..');
const dist = path.resolve(project, '../dist');
const context = vm.createContext({window: {}});
const sources = fs.readFileSync(path.join(dist, 'index.html'), 'utf8')
  .matchAll(/<script src="([^"?]+)/g);
for (const [, file] of sources) {
  if (file === 'mesh.js' || (file.startsWith('biomes/') && file !== 'biomes/route.js')) {
    vm.runInContext(fs.readFileSync(path.join(dist, file), 'utf8'), context, {filename: file});
  }
}
const {BusBiomes, BusMesh, BusCountryside} = context.window;
const models = {};
function bake(name, build) {
  const mesh = new BusMesh.Mesh();
  build(mesh);
  if (!mesh.data.length) throw new Error('Empty mesh ' + name);
  models[name] = mesh.data;
}
function fixtures(mesh, name) {
  const start = mesh.data.length;
  switch (name) {
    case 'bridgePortal':
      mesh.box(0, 10.27, 0, 2.10, .12, .43, '#fff0c1');
      break;
    case 'bridgePost':
      mesh.box(0, 1.17, 0, .224, .10, .252, '#f0ce88');
      break;
    case 'snowPole':
      mesh.box(0, 1.14, 0, .116, .14, .116, '#ffdc9b');
      break;
    case 'metroEntrance':
      for (const x of [-.67,.67]) mesh.box(x, 2.65, .94, .24, .24, .24, '#95efbb');
      break;
    case 'sailboat':
    case 'fishingBoat':
      mesh.box(-.82, .68, .34, .15, .13, .18, '#fc664e');
      mesh.box(.82, .68, .34, .15, .13, .18, '#73e6b1');
      mesh.box(0, name === 'sailboat' ? 6.46 : 3.32, .30, .13, .13, .13, '#ffe4ad');
      break;
  }
  for (let i = start + 3; i < mesh.data.length; i += 6) mesh.data[i] += 6;
}
for (const [name, factory] of BusBiomes.models) {
  for (let variant = 0; variant < 3; ++variant) bake(name + variant, mesh => {
    factory(mesh, variant);
    fixtures(mesh, name);
  });
}
const village = BusBiomes.definitions.get('village');
const forest = BusBiomes.definitions.get('forest');
for (let variant = 0; variant < 3; ++variant) {
  bake('fir' + variant, mesh => forest.drawRoadside(mesh, {x: 0, y: 0, size: 1, variant}, 0));
  for (const side of [-1, 1]) {
    for (const kind of ['home', 'shop', 'mairie', 'ecole']) {
      bake(kind + side + '_' + variant, mesh => {
        // Only glazing uses this swatch in the BS3 factory. Frames and signs keep their pigments.
        const quad = mesh.quad.bind(mesh);
        let pane = 0;
        mesh.quad = (a, b, c, d, color, shade) => {
          const lit = color === '#527f86' && (pane++ + variant) % 3 !== 2;
          const start = mesh.data.length;
          quad(a, b, c, d, lit ? (kind === 'ecole' ? '#d2dcbb' : '#f1ca8e') : color, shade);
          if (lit) for (let i = start + 3; i < mesh.data.length; i += 6) mesh.data[i] += 6;
        };
        village.canvasBuilding(mesh, kind, 0, 0, 0, side, variant);
      });
    }
  }
  bake('tree' + variant, mesh => BusCountryside.tree(mesh, 0, 0, 1, variant, BusMesh.random(843)));
}

for (const [k, color] of ['#bdbe76', '#a5b466'].entries()) {
  bake('meadowPatch' + k, m => m.ellipse(0, 0, 0, 1.5, 0.8, color, 6));
}
bake('meadowRock', m => m.rings(0, 0, 0, [[.49, 0, .4], [.51, .28, .38], [.23, .48, .24]], 6, '#a1afa0'));
for (const [k, color] of ['#ffe5a0', '#8b9e53'].entries()) {
  bake('meadowGrass' + k, m => {
    const random = BusMesh.random(843 + k);
    for (let j = 0; j < 3; j++) m.tri([-.12 + j*.12, 0, 0], [j*.12, 0, .06],
      [-.08 + j*.16, .16 + random()*.18, .04], color);
  });
}
bake('fencePost', m => m.box(0, 0, 0, .19, 1.12, .2, '#b88c61'));
bake('fenceRail', m => m.quad([0, 0, 0], [0, .14, 0], [0, .14, 1], [0, 0, 1], '#cfab77'));

const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'bs4-biomes-'));
try {
  const input = path.join(directory, 'biomes.json');
  fs.writeFileSync(input, JSON.stringify(models));
  execFileSync(process.env.GODOT_BIN || 'godot', ['--headless', '--log-file', path.join(directory, 'bake.log'),
    '--path', project, '--script', path.join(__dirname, 'bake.gd'), '--', input], {stdio: 'inherit'});
} finally {
  fs.rmSync(directory, {recursive: true, force: true});
}
