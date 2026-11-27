// Collect the same geometry factories that BS3 passes to its Three.js renderer.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');

const project = path.resolve(__dirname, '../..');
const runtime = require('../../../tests/game-runtime.cjs')();
const {window} = runtime;
const models = {boostTrail: window.BusBoost.trail().data};
window.THREE = {WebGLRenderer: class {}, Scene: class {}, PerspectiveCamera: class {}};
window.BusSky = {...window.BusSky, createSky: () => ({})};
window.BusThreeLighting = {create: () => ({})};
window.BusThreeScene = {
  create(three, scene, {prop, PROP_TYPES}) {
    for (const name of PROP_TYPES) {
      if (!['cone', 'boost', 'jumpShade'].includes(name)) models[name] = prop(name).data;
    }
    return {};
  }
};
const world = path.join(project, '../dist/world.js');
vm.runInContext(fs.readFileSync(world, 'utf8'), runtime, {filename: world});
window.BusWorld.init({getContext: () => ({getParameter: () => 1}), addEventListener() {}});
if (!models.rocketFlame) throw new Error('La scène BS3 doit fournir les accessoires arcade.');

const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'bs4-props-'));
try {
  const input = path.join(directory, 'props.json');
  fs.writeFileSync(input, JSON.stringify(models));
  execFileSync(process.env.GODOT_BIN || 'godot', [
    '--headless', '--log-file', path.join(directory, 'bake.log'), '--path', project,
    '--script', path.join(project, 'tools/mesh_bake/bake.gd'), '--', input, 'res://view/arcade_props.res'
  ], {stdio: 'inherit'});
} finally {
  fs.rmSync(directory, {recursive: true, force: true});
}
