// L'oracle exécute les sources BS3 dans leur environnement de test sans navigateur.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const gameRuntime = require('../../tests/game-runtime.cjs');

// Adapter les collisions, le placement et le régulateur dans le moteur BS3 pour comparer les
// trajectoires, les contacts et le score avec les règles de BS4.
const drivePath = require.resolve('../../dist/drive.js');
let drive = fs.readFileSync(drivePath, 'utf8');
const placement = `      const sway = slideDirection * Math.sin(state.slip * 8.3) * Math.sin(Math.PI * state.slip / 1.6);
      const steer = state.slip ? clamp(0.55 * (steeringInput + sway), -1, 1)
        : state.flat ? 0.74 * steeringInput : steeringInput;
      // Vector2 stocke ses composantes en simple précision dans Godot Standard.
      const inputX = Math.fround(steer), inputZ = Math.fround(state.depthInput);
      const squaredLength = Math.fround(Math.fround(inputX * inputX) + Math.fround(inputZ * inputZ));
      const norm = Math.max(1, Math.fround(Math.sqrt(squaredLength)));
      const step = Math.fround(PLACEMENT_SPEED * dt);
      const across = Math.fround(Math.fround(inputX / norm) * step);
      const forward = Math.fround(Math.fround(inputZ / norm) * step);
      const before = state.depthOffset;
      state.depthOffset = clamp(before + forward, 0, MAX_DEPTH_OFFSET);
      const depthTravel = state.depthOffset - before;
      if (forward) {
        const heldAtLimit = 1 - clamp(depthTravel / forward, 0, 1);
        state.targetSpeed = clamp(state.targetSpeed + state.depthInput * 40 * dt * heldAtLimit, 0, 90);
      }
`;
for (const [oldRule, newRule] of [
  ['  const MAX_HEADING_FROM_ROAD = 0.54;', `  const MAX_HEADING_FROM_ROAD = 0.54;
  const PLACEMENT_SPEED = 8;
  const MAX_DEPTH_OFFSET = 2.5 * 5.23;
  const PLACEMENT_SIDE_LIMIT = DRIVABLE_HALF_WIDTH - BUS_HALF_WIDTH - 0.16;`],
  ['  function routeProgressAt(z) {\n    if (z <= 0) return 0;', '  function roadDistanceAt(z) {'],
  [`    // Roundoff from the inverse lookup must not leave the bus on the previous lap at its sign.
    return (metres + 1e-8) / LAP_METRES;
  }`, `    return metres;
  }
  function routeProgressAt(z) {
    // Corrige l'arrondi du calcul inverse au franchissement de la borne.
    return z <= 0 ? 0 : (roadDistanceAt(z) + 1e-8) / LAP_METRES;
  }`],
  ['state.speed *= 0.75;', ''], // cône
  ['state.health = Math.max(0, state.health - 1);\n      state.boost = 0;',
    'state.health = Math.max(0, state.health - 0.25);'],
  ["state.speed = Math.max(28, state.speed * (type === 'barrier' ? 0.52 : 0.68));", ''],
  ['const LAUNCH_SPEED = 48;', 'const LAUNCH_SPEED = 70;'],
  ['gear: 3, rpm: 2200, braking: false',
    'gear: 4, rpm: 2810, braking: false, targetSpeed: 70, depthInput: 0, depthOffset: 0'],
  ['Math.min(3, window.BusHandling.gearAt(state.speed))', 'window.BusHandling.gearAt(state.speed)'],
  ['      state.speed = Math.min(ROCKET_SPEED, state.speed + RAMP_KICK_KMH);\n', ''],
  [`      if (powered) {
        const target = state.braking ? 34 : ROCKET_SPEED;
        const change = (state.braking ? ROCKET_BRAKING : ROCKET_ACCELERATION) * dt;
        state.speed += clamp(target - state.speed, -change, change);
      } else if (state.jump) {
        state.speed = Math.max(state.jump.entrySpeed, state.speed - RAMP_KICK_KMH * dt / RAMP_KICK_SECONDS);
      } else {
        const cruise = Math.min(114, 78 + state.distance * 0.012);
        let target = (state.flat ? cruise * 0.70 : cruise) + (state.boost ? turbo.speedBonus : 0);
        if (state.braking) target = Math.min(34, target);
        target *= 1 - state.shoulderContact * (1 - SHOULDER_SPEED_FACTOR);`,
  placement + `      if (powered) {
        const change = ROCKET_ACCELERATION * dt;
        state.speed += clamp(ROCKET_SPEED - state.speed, -change, change);
      } else {
        const target = state.boost ? Math.max(state.speed, 129) :
          state.braking ? Math.min(34, state.targetSpeed) : state.targetSpeed;`],
  ['onFinish = () => {} } = {})', 'onFinish = () => {}, onShoulderTravel = () => {} } = {})'],
  ['updateWheelContact(state);\n      const progress = routeProgressAt(state.roadZ);',
    `updateWheelContact(state);
      if (state.shoulderContact > 0) onShoulderTravel(path);
      const courseZ = state.depthOffset ? roadZAtDistance(roadDistanceAt(state.roadZ) - state.depthOffset) : state.roadZ;
      const progress = routeProgressAt(courseZ);`],
  ['} else if (object.z < -4.5) {', '} else if (object.z + state.roadZ - courseZ < -4.5) {'],
  ['object.z > -14 && !object.collected', 'object.z + state.roadZ - courseZ > -14 && !object.collected'],
  ['let step = Math.min(remaining, 1 / 40, secondsPerMetre);',
    'let step = Math.min(remaining, 1 / 40, 3.6 / (Math.max(1, state.speed) + PLACEMENT_SPEED * 3.6));'],
]) {
  assert.ok(drive.includes(oldRule), 'Règle de référence BS3 introuvable : ' + oldRule);
  drive = drive.replace(oldRule, newRule);
}
const steeringStart = drive.indexOf('      // Bicycle steering in world coordinates.');
const steeringEnd = drive.indexOf('      state.distance += path;', steeringStart);
assert.ok(steeringStart >= 0 && steeringEnd > steeringStart, 'Placement de référence BS3 introuvable');
drive = drive.slice(0, steeringStart) + `      const path = (powered ? previousSpeed : state.speed) * dt / 3.6;
      const oldZ = state.roadZ;
      const forwardMetres = path + depthTravel;
      if (forwardMetres) state.roadZ = roadZAtDistance(roadDistanceAt(oldZ) + forwardMetres);
      const travel = state.roadZ - oldZ;
      const offset = state.laneX * LANE_WIDTH;
      state.laneX = clamp(offset + across, -PLACEMENT_SIDE_LIMIT, PLACEMENT_SIDE_LIMIT) / LANE_WIDTH;
      state.steer += (steeringInput - state.steer) * (1 - Math.exp(-(steeringInput ? 9 : 15) * dt));
      if (!steeringInput && Math.abs(state.steer) < 0.0001) state.steer = 0;
      const room = clamp((PLACEMENT_SIDE_LIMIT - offset * Math.sign(steeringInput)) / 0.8, 0, 1);
      const turn = state.steer * room * room * (3 - 2 * room);
      state.heading = clamp(Math.atan2(turn * PLACEMENT_SPEED, Math.max(PLACEMENT_SPEED, state.speed / 3.6))
        + sway * 0.35, -MAX_HEADING_FROM_ROAD, MAX_HEADING_FROM_ROAD);
      state.worldHeading = Math.atan(roadSlope(state.roadZ)) + state.heading;
` + drive.slice(steeringEnd);
const roadsideStart = drive.indexOf('      const newRoadAngle = Math.atan(roadSlope(state.roadZ));');
const roadsideEnd = drive.indexOf('      advanceJump(dt);', roadsideStart);
assert.ok(roadsideStart >= 0 && roadsideEnd > roadsideStart, 'Alignement de référence BS3 introuvable');
drive = drive.slice(0, roadsideStart) + drive.slice(roadsideEnd);
const driveWithBS4Rules = new vm.Script(drive, {filename: drivePath});
const BASE_COMBO = 100;
const COMBO_GAINS = {jump: 10, spin: 5, boost: 5, repair: 5, rocket: 5};

const cases = [
  {
    name: 'Placement, butées, freinage, quatre roues et accotements', seed: 27,
    actions: [
      {objects: true}, {frames: 62, steer: -0.65, depth_input: 1}, {frames: 80, steer: -1, depth_input: 1},
      {frames: 50, brake: true}, {frames: 85, steer: 1, depth_input: -1}, {frames: 95, steer: 0.22, depth_input: -1},
      {frames: 50}, {frames: 1, restart: true, objects: true},
    ],
  },
  {
    name: 'Vagues et kilomètres de ligne centrale', seed: 41, events: ['lap'],
    // Les deux moteurs reçoivent la même route déjà annoncée en amont par le rendu.
    route: ['hills', 'bridge', 'city', 'snow'],
    actions: [
      {objects: true}, ...[1800, 2400, 2400, 2400].map(frames => ({frames, ignore: true, objects: true})),
    ],
  },
  {
    name: 'Dégâts, réparations, score et fin de partie', seed: 27,
    events: ['cone', 'boost', 'oil', 'barrier', 'pothole', 'repair', 'dodge'],
    actions: [
      {spawn: 'cone'}, {spawn: 'boost'}, {frames: 45}, {spawn: 'pothole'},
      {spawn: 'oil'}, {frames: 15, steer: 0.6}, {spawn: 'repair'},
      {spawn: 'cone', lane: 1.9, frames: 75}, {spawn: 'barrier'},
      {spawn: 'oil'}, {spawn: 'pothole'}, {spawn: 'barrier', steer: 0.5},
      {spawn: 'pothole'}, {spawn: 'barrier'}, {spawn: 'repair'},
      // Les cinq quarts perdus et le cœur réparé laissent onze quarts avant l'arrêt.
      ...Array.from({length: 11}, (_, i) => ({spawn: i % 2 ? 'pothole' : 'barrier'})),
      {frames: 192}, {frames: 96},
      {restart: true, objects: true},
    ],
  },
  {
    name: 'Départ, reprise après pause et freinage demandé en course', seed: 31, cinematic: true,
    actions: [
      {frames: 32}, {frames: 64, steer: 1}, {pause: true}, {frames: 106, steer: -0.6},
      {frames: 14, steer: 1}, {frames: 62}, {end: true}, {frames: 80},
      {pause: true}, {frames: 110, brake: true}, {frames: 100}, {restart: true},
    ],
  },
  {
    name: 'Arrêt volontaire avant la fin du départ', seed: 71, cinematic: true,
    actions: [{frames: 91}, {end: true}, {frames: 191}, {frames: 96}, {frames: 3}],
  },
  {
    name: 'Fusée sur 400 mètres et protection de deux secondes', seed: 99,
    events: ['rocket', 'barrier'],
    actions: [
      {speed: 78, spawn: 'rocket'}, {frames: 100, ignore: true},
      {spawn: 'barrier'}, {frames: 178, ignore: true}, {frames: 150, ignore: true},
      {spawn: 'pothole'}, {frames: 170, ignore: true}, {spawn: 'barrier'},
      {spawn: 'rocket'}, {brake: true, frames: 40, ignore: true},
    ],
  },
  {
    name: 'Grand saut, figure, protection en vol et atterrissage', seed: 27,
    events: ['jump', 'spin', 'dodge', 'barrier'],
    actions: [
      {speed: 95, spawn: 'ramp', z: 0}, {steer: -1}, {steer: 1, frames: 12},
      {spawn: 'barrier', frames: 20}, {frames: 100, ignore: true}, {spawn: 'barrier'},
      {speed: 36, spawn: 'ramp', z: 0}, {steer: -1}, {frames: 80, ignore: true},
    ],
  },
];

function snapshot({state: s, events, scoring}, objects) {
  const state = {
    road_z: s.roadZ, lane_x: s.laneX, depth_offset: s.depthOffset, world_heading: s.worldHeading, heading: s.heading,
    steer: s.steer, speed: s.speed, target_speed: s.targetSpeed, gear: s.gear, rpm: s.rpm, distance: s.distance,
    shoulder_contact: s.shoulderContact, health: s.health,
    score: Math.floor(s.distance) + scoring.bonus, combo_hundredths: scoring.hundredths,
    flat: s.flat, slip: s.slip, boost: s.boost, rocket_remaining: s.rocketRemaining,
    rocket_grace: s.rocketGrace, jump_height: s.jump?.height ?? 0,
    spin_angle: s.jump?.spinAngle ?? 0, lap: s.lap, lap_progress: s.lapProgress,
    biome: s.lapBiomes[s.lap - 1], finished: s.status === 'finished', phase: s.phase,
    intro_progress: s.introProgress, stop_progress: s.stopProgress, time: s.time, hit: s.hit,
    rear_wheels: s.rearWheels, impacts: s.impacts,
    jump_progress: s.jump?.progress ?? 0,
    can_spin: Boolean(s.phase === 'driving' && s.jump?.long && !s.jump.spinDirection),
  };
  if (objects) state.objects = s.objects.map(({id, type, lane, z, passed}) => ({id, type, lane, z, passed}));
  // Les positions des roues et le tableau d'impacts sont modifiés en place par la course JS.
  return {state: structuredClone(state), events: events.splice(0)};
}

function newRace({seed, cinematic, route}) {
  const runtime = gameRuntime();
  driveWithBS4Rules.runInContext(runtime);
  runtime.Math.random = () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 2 ** 32;
  };
  let frame, time = 0;
  runtime.window.matchMedia = () => ({matches: !cinematic});
  runtime.requestAnimationFrame = callback => { frame = callback; return 1; };
  runtime.cancelAnimationFrame = () => {};
  runtime.clearTimeout = clearTimeout;

  const events = [];
  const scoring = {hundredths: BASE_COMBO, bonus: 0, health: 3, shoulderMetres: 0};
  const game = runtime.window.BusDrive.create({onShoulderTravel(metres) {
    scoring.shoulderMetres += metres;
    const penalty = Math.floor(scoring.shoulderMetres / 10) * 10;
    scoring.hundredths = Math.max(BASE_COMBO, scoring.hundredths - penalty);
    scoring.shoulderMetres %= 10;
  }, onEvent({type, points}, state) {
    if (state.health < scoring.health) {
      scoring.hundredths = BASE_COMBO;
      scoring.shoulderMetres = 0;
    }
    scoring.health = state.health;
    scoring.hundredths += type === 'lap' && state.health === 3 ? 10 : COMBO_GAINS[type] ?? 0;
    if (type === 'dodge') {
      // BS3 regroupe ses esquives à 10 points par obstacle. BS4 arrondit chaque récompense.
      points = (points / 10) * Math.round(10 * scoring.hundredths / 100);
    } else if (points > 0) {
      points = Math.round(points * scoring.hundredths / 100);
    }
    scoring.bonus += points;
    events.push([type, points]);
  }});
  game.start();
  frame(0);
  if (route) game.state.lapBiomes.splice(0, 1, ...route);
  return {game, state: game.state, events, scoring, step(ms) { frame(time += ms); }};
}

for (const scenario of cases) {
  let race = newRace(scenario);
  const seen = new Set();
  for (const action of scenario.actions) {
    if (action.restart) race = newRace(scenario);
    const s = race.state;
    if (action.end) race.game.endRun();
    if (action.pause) {
      race.game.pause();
      race.step(5000);
      race.game.resume();
      race.step(0); // La première image après reprise initialise l'horloge.
    }
    if ('speed' in action) s.speed = action.speed;
    if (action.spawn) {
      s.objects.splice(0, s.objects.length, {
        id: -1, type: action.spawn, lane: action.lane ?? s.laneX, z: action.z ?? 1, passed: false,
      });
    }
    for (let i = 0; i < (action.frames ?? 1); i++) {
      if (action.ignore) for (const object of s.objects) object.passed = true;
      race.game.steer(action.steer ?? 0);
      race.game.brake(action.brake ?? false);
      s.depthInput = action.depth_input ?? 0;
      // 15,625 ms est représentable en binaire aussi bien dans l'horloge JS que dans Godot.
      race.step(1000 / 64);
    }
    action.expected = snapshot(race, action.objects);
    for (const [kind] of action.expected.events) seen.add(kind);
  }
  for (const kind of scenario.events ?? []) assert.ok(seen.has(kind), scenario.name + ' : ' + kind);
}

process.stdout.write(JSON.stringify(cases));
