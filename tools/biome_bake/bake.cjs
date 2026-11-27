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
for (const [name, factory] of BusBiomes.models) {
  for (let variant = 0; variant < 3; ++variant) bake(name + variant, mesh => factory(mesh, variant));
}
const village = BusBiomes.definitions.get('village');
const forest = BusBiomes.definitions.get('forest');
for (let variant = 0; variant < 3; ++variant) {
  bake('fir' + variant, mesh => forest.drawRoadside(mesh, {x: 0, y: 0, size: 1, variant}, 0));
  for (const side of [-1, 1]) {
    for (const kind of ['home', 'shop', 'mairie', 'ecole']) {
      bake(kind + side + '_' + variant, mesh => village.canvasBuilding(mesh, kind, 0, 0, 0, side, variant));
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
