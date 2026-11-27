// L'oracle exécute les sources BS3 dans leur environnement de test sans navigateur.
const assert = require('node:assert/strict');
const gameRuntime = require('../../tests/game-runtime.cjs');

const cases = [
  {
    name: 'Direction, freinage, quatre roues et accotements', seed: 27,
    actions: [
      {objects: true}, {frames: 62, steer: -0.65}, {frames: 80, steer: -1},
      {frames: 50, brake: true}, {frames: 85, steer: 1}, {frames: 95, steer: 0.22},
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

function snapshot(s, events, objects) {
  const state = {
    road_z: s.roadZ, lane_x: s.laneX, world_heading: s.worldHeading, heading: s.heading,
    steer: s.steer, speed: s.speed, gear: s.gear, rpm: s.rpm, distance: s.distance,
    shoulder_contact: s.shoulderContact, score: s.score, health: s.health,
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
  return {state: structuredClone(state), events: events.splice(0).map(e => [e.type, e.points])};
}

function newRace({seed, cinematic, route}) {
  const runtime = gameRuntime();
  runtime.Math.random = () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 2 ** 32;
  };
  let frame, time = 0;
  runtime.window.matchMedia = () => ({matches: !cinematic});
  runtime.requestAnimationFrame = callback => { frame = callback; return 1; };
  runtime.cancelAnimationFrame = () => {};
  runtime.clearTimeout = clearTimeout;

  // BS3 détecte chaque contact et appelle onEvent avant de décider si le bus doit s'arrêter.
  // Lui rendre la vitesse d'entrée du cône et le solde de quarts dès le contact permet
  // à sa conduite, son score et ses cinématiques de repartir de l'état attendu dans BS4.
  let quarters = 12;
  const events = [];
  const game = runtime.window.BusDrive.create({onEvent(event, state) {
    if (event.type === 'cone') {
      const impact = state.impacts.at(-1);
      assert.equal(impact.type, 'cone');
      state.speed = impact.speed * 3.6;
    } else if (event.type === 'barrier' || event.type === 'pothole') {
      quarters = Math.max(0, quarters - 1);
      state.health = quarters / 4;
    } else if (event.type === 'repair') {
      quarters = Math.min(12, quarters + 4);
      state.health = quarters / 4;
    }
    events.push(event);
  }});
  game.start();
  frame(0);
  if (route) game.state.lapBiomes.splice(0, 1, ...route);
  return {game, state: game.state, events, step(ms) { frame(time += ms); }};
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
      // 15,625 ms est représentable en binaire aussi bien dans l'horloge JS que dans Godot.
      race.step(1000 / 64);
    }
    action.expected = snapshot(s, race.events, action.objects);
    for (const [kind] of action.expected.events) seen.add(kind);
  }
  for (const kind of scenario.events ?? []) assert.ok(seen.has(kind), scenario.name + ' : ' + kind);
}

process.stdout.write(JSON.stringify(cases));
