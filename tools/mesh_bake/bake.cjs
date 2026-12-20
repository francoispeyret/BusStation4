// Rebuild BS4's native MeshLibrary from the public BS3 geometry factories.
// GODOT_BIN=/path/to/godot node tools/mesh_bake/bake.cjs
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');
const {addCoaches, coachKit} = require('./coaches.cjs');
const {coachBody, wheel} = require('./miniatures.cjs');
const classics = require('./classics.cjs');
const {skyline} = require('./skyline.cjs');

const project = path.resolve(__dirname, '../..');
const dist = process.env.BS3_DIST || path.resolve(project, '../dist');
const context = vm.createContext({window: {}});
for (const file of ['mesh.js', 'bus-models.js', 'bus-boost.js', 'traffic-cone.js',
  'biomes/catalog.js', 'biomes/countryside.js', 'biomes/hills.js']) {
  vm.runInContext(fs.readFileSync(path.join(dist, file), 'utf8'), context, {filename: file});
}

const {BusMesh, BusModels, BusCone, BusBoost, BusBiomes, BusCountryside} = context.window;
const sheep = new BusMesh.Mesh();
BusBiomes.models.get('sheep')(sheep, 0);
const models = {
  cone: BusCone.model(),
  boost: BusBoost.model(),
  skyline: skyline(BusMesh),
  sheep
};
const fleet = BusModels.models.map(model => {
  const {wheels} = BusModels.parts(model.id);
  const axles = wheels.map(({x, z, radius, front}, i) => ({
    key: model.id + '-wheel-' + i, x, y: radius, z, radius, front
  }));
  // Le GLB de L’Alpin inclut ses roues et ses optiques. Garder les mêmes clés dans la flotte.
  if (model.id === 'alpin') {
    models.alpin = {data: 'Body'};
    for (const axle of axles) {
      const corner = (axle.front ? 'F' : 'R') + (axle.x < 0 ? 'L' : 'R');
      models[axle.key] = {data: 'Wheel_' + corner};
    }
    return {...model, wheels: axles, height: 3.461,
      headlamp: [.775, 1.128, 2.728], taillamp: [.844, .956, -2.693]};
  }
  const {build, accent} = classics[model.id];
  const body = coachBody(BusMesh);
  const kit = coachKit(body, BusMesh);
  build(body, kit);
  kit.lamps(model.headlamp, true);
  kit.lamps(model.taillamp, false);
  models[model.id] = body;
  for (const {key, x, radius} of axles) {
    models[key] = wheel(BusMesh, Math.sign(x), radius, accent);
  }
  return {...model, wheels: axles};
});
for (const [index, name] of ['pine', 'beech', 'ash'].entries()) {
  const mesh = new BusMesh.Mesh();
  BusCountryside.tree(mesh, 0, 0, 1, index, BusMesh.random(index + 1));
  models[name] = mesh;
}

// Hills also exposes its procedural roadside decoration. Bake a chalet and a
// stop on their own so the native route can place them at any curve.
for (const [name, index, z, roadCenter] of [['chalet', 1, 40, 22], ['stop', 0, 42, -12.125]]) {
  const mesh = new BusMesh.Mesh();
  BusBiomes.definitions.get('hills').details(mesh, {
    index, start: 0, length: 72, road: 9.125, roadX: () => roadCenter,
    contains: localZ => localZ === z, visible: () => true, random: BusMesh.random(index + 843)
  });
  if (!mesh.data.length) throw new Error('Décor absent : ' + name);
  for (let i = 2; i < mesh.data.length; i += 6) mesh.data[i] -= z;
  models[name] = mesh;
}

const post = new BusMesh.Mesh();
post.box(0, 0, 0, 0.16, 0.84, 0.16, '#fff2d7');
post.box(0, 0.56, -0.085, 0.14, 0.17, 0.035, '#da7352');
models.post = post;
addCoaches(BusMesh, models, fleet);

const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'bus-station-mesh-'));
try {
  const input = path.join(directory, 'meshes.json');
  const data = Object.fromEntries(Object.entries(models).map(([name, mesh]) => [name, mesh.data]));
  fs.writeFileSync(input, JSON.stringify(data));
  const catalog = path.join(directory, 'fleet.json');
  fs.writeFileSync(catalog, JSON.stringify(fleet));
  execFileSync(process.env.GODOT_BIN || 'godot', [
    '--headless', '--log-file', path.join(directory, 'bake.log'), '--path', project,
    '--script', path.join(__dirname, 'bake.gd'), '--', input, 'res://view/arcade_meshes.res', catalog
  ], {stdio: 'inherit'});
} finally {
  fs.rmSync(directory, {recursive: true, force: true});
}
