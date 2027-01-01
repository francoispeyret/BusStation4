import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {DatabaseSync} from 'node:sqlite';
import test from 'node:test';
import worker from '../src/worker.mjs';

const schema = readFileSync(new URL('../migrations/0001_leaderboard.sql', import.meta.url), 'utf8');
const rankings = readFileSync(new URL('../migrations/0002_rankings.sql', import.meta.url), 'utf8');
const liveRelease = readFileSync(new URL('../migrations/0003_live_release.sql', import.meta.url), 'utf8');
const checkpoints = readFileSync(new URL('../migrations/0004_checkpoints.sql', import.meta.url), 'utf8');
const player = randomBytes(32).toString('hex');
const game = {player, coach: 'alpin', version: '0.86.0'};
const result = {name: 'BUS', score: 226, distance: 100, duration: 5};

// Exécuter le vrai SQL et reproduire l'atomicité de D1.batch en mémoire.
function d1(db) {
  function prepare(sql, params = []) {
    const stmt = db.prepare(sql);
    return {
      bind: (...values) => prepare(sql, values),
      run: () => stmt.run(...params),
      first: () => stmt.get(...params) ?? null,
      all: () => ({results: stmt.all(...params)}),
    };
  }
  return {
    prepare,
    batch(statements) {
      db.exec('BEGIN');
      try {
        const responses = statements.map(stmt => stmt.all());
        db.exec('COMMIT');
        return responses;
      } catch (error) {
        db.exec('ROLLBACK');
        throw error;
      }
    },
  };
}

function fixture(t, seed, beforeCheckpoints) {
  const db = new DatabaseSync(':memory:');
  t.after(() => db.close());
  db.exec(schema);
  seed?.(db);
  db.exec(rankings);
  db.exec(liveRelease);
  beforeCheckpoints?.(db);
  db.exec(checkpoints);
  let now = Date.now();
  t.mock.method(Date, 'now', () => now);
  const env = {LIVE_VERSION: game.version, DB: d1(db), RATE_LIMITER: {limit: async () => ({success: true})}};
  const request = (path, data, options = {}) => worker.fetch(new Request('https://example.test' + path, {
    method: data === undefined ? 'GET' : 'POST',
    headers: {'Content-Type': 'application/json; charset=utf-8'},
    body: JSON.stringify(data),
    ...options,
  }), env);
  return {
    db, env, request,
    advance(seconds) { now += seconds * 1000; },
    async start(values = {}) {
      const response = await request('/v1/runs', {...game, ...values});
      assert.equal(response.status, 201);
      assert.equal(response.headers.get('Cache-Control'), 'no-store');
      const {token} = await response.json();
      assert.match(token, /^[a-f0-9]{64}$/);
      return token;
    },
    post: (token, values = {}) => request('/v1/scores', {...result, token, ...values}),
    save: (token, checkpoint, duration) => request('/v1/checkpoints', {token, checkpoint, duration}),
    async top(query = '') {
      const response = await request('/v1/scores?' + query);
      assert.equal(response.status, 200);
      return (await response.json()).scores;
    },
  };
}

test('clés hachées, score public minimal et jeton à usage unique', async t => {
  const {db, start, post, top} = fixture(t);
  assert.deepEqual(await top(), []);
  const token = await start();
  const run = db.prepare('SELECT * FROM runs').get();
  assert.match(run.player_hash, /^[a-f0-9]{64}$/);
  assert.match(run.token_hash, /^[a-f0-9]{64}$/);
  assert.doesNotMatch(JSON.stringify(run), new RegExp(player + '|' + token));
  const responses = await Promise.all([post(token), post(token)]);
  assert.deepEqual(responses.map(r => r.status).sort(), [200, 410]);
  assert.deepEqual(await responses.find(r => r.ok).json(), {improved: true});
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM runs').get().n, 0);
  assert.deepEqual(await top(), [{
    name: 'BUS', score: 226, distance: 100, coach: 'alpin', version: game.version, difficulty: null, speedrun: null,
  }]);
});

test('un seul record par installation, départagé par distance puis ancienneté du record', async t => {
  const {start, post, top, advance} = fixture(t);
  await post(await start());
  advance(1);
  await post(await start({player: randomBytes(32).toString('hex')}), {name: 'AAA', distance: 110});
  advance(1);
  assert.deepEqual(await (await post(await start({coach: 'lilas'}), {distance: 110})).json(), {improved: true});
  for (const change of [{score: 225, distance: 112}, {distance: 110}, {distance: 109}]) {
    const token = await start();
    assert.deepEqual(await (await post(token, {...change, name: 'ZZZ'})).json(), {improved: false});
    assert.equal((await post(token, {score: 227})).status, 410);
  }
  const old = {version: game.version, difficulty: null, speedrun: null};
  assert.deepEqual(await top(), [
    {...old, name: 'AAA', score: 226, distance: 110, coach: 'alpin'},
    {...old, name: 'BUS', score: 226, distance: 110, coach: 'lilas'},
  ]);
  assert.deepEqual(await (await post(await start(), {score: 227, distance: 99})).json(), {improved: true});
  assert.equal((await top())[0].name, 'BUS');
});

test('limite à 100 et modération persistante par installation', async t => {
  const {db, start, post, top} = fixture(t);
  await post(await start());
  db.exec('UPDATE scores SET hidden = 1');
  assert.deepEqual(await (await post(await start(), {score: 228, name: 'XXX'})).json(), {improved: false});
  assert.deepEqual(await top(), []);
  const insert = db.prepare(`
    INSERT INTO scores (player_hash, metric, coach, version, name, score, distance, duration, posted_at)
    VALUES (?, 'score', 'alpin', '0.86.0', 'TOP', ?, 100, 5, ?)
  `);
  for (let i = 1; i <= 105; i++) insert.run(i.toString(16).padStart(64, '0'), i, Date.now());
  const rows = await top();
  assert.deepEqual(rows.map(row => row.score), Array.from({length: 100}, (_, i) => 105 - i));
});

test('tous les bus du garage et les versions SemVer sont acceptés', async t => {
  const {start} = fixture(t);
  const store = readFileSync(new URL('../../ui/cabinet_store.gd', import.meta.url), 'utf8');
  const coaches = JSON.parse(/const COACHES := (\[[^\]]+\])/.exec(store)[1]);
  for (const coach of coaches) await start({coach, version: '1.0.0-rc.1+test'});
});

test('validation stricte du format des parties et des résultats', async t => {
  const {request, start, post, top} = fixture(t);
  for (const bad of [
    {player: 'a'.repeat(63)}, {player: 'F'.repeat(64)}, {player: [player]},
    {coach: 'unknown'}, {coach: ['alpin']}, {version: '1'}, {version: '00.86.1'},
    {version: '1.2.3-00'}, {version: '1.2.3-a..b'}, {version: '1.2.3+a.'}, {score: 10},
  ]) {
    assert.equal((await request('/v1/runs', {...game, ...bad})).status, 400);
  }
  const token = await start();
  for (const bad of [
    {token: 'xyz'}, {name: ['BUS']}, {name: 'abc'}, {name: 'AïE'}, {name: 'ABCD'}, {name: "A'B"},
    {score: -1}, {score: 2 ** 53}, {score: '100'}, {distance: -1}, {distance: 0.1},
    {duration: null}, {duration: 0}, {duration: 1.5}, {duration: false}, {player}, {coach: 'lilas'},
  ]) {
    assert.equal((await post(token, bad)).status, 400);
  }
  assert.equal((await post(randomBytes(32).toString('hex'))).status, 410);
  assert.deepEqual(await top(), []);
});

test('durée réelle, pauses, pénalités, fusée à 300 km/h et longs combos', async t => {
  const {start, post, top, advance} = fixture(t);
  assert.equal((await post(await start(), {duration: 10})).status, 422);
  assert.equal((await post(await start(), {distance: 0, score: 1})).status, 422);
  assert.equal((await post(await start(), {distance: 501})).status, 422);
  assert.equal((await post(await start(), {score: 10_000_000})).status, 422);
  assert.deepEqual(await top(), []);
  assert.equal((await post(await start(), {distance: 500, score: 400})).status, 200);
  const token = await start();
  advance(6 * 3600);
  assert.equal((await post(token, {duration: 3600, distance: 75_000, score: 5_000_000})).status, 200);
});

test('expiration à 24 h même sans purge, puis purge sans toucher aux parties récentes', async t => {
  const {db, env, start, post, advance} = fixture(t);
  const expired = await start();
  await start();
  advance(24 * 3600);
  const active = await start();
  assert.equal((await post(expired)).status, 410);
  await worker.scheduled({scheduledTime: Date.now()}, env);
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM runs').get().n, 1);
  assert.equal((await post(active)).status, 200);
});

test('une panne pendant la transaction ne publie rien et laisse le jeton intact', async t => {
  const {db, start, post, top} = fixture(t);
  const token = await start();
  db.exec("CREATE TRIGGER fail BEFORE DELETE ON runs BEGIN SELECT RAISE(ABORT, 'private'); END");
  const response = await post(token);
  assert.equal(response.status, 503);
  assert.deepEqual(await response.json(), {error: 'service_unavailable'});
  assert.deepEqual(await top(), []);
  db.exec('DROP TRIGGER fail');
  assert.equal((await post(token)).status, 200);
});

test('routage, HTTPS, format et taille du JSON avec ou sans Content-Length', async t => {
  const {request, env} = fixture(t);
  assert.equal((await worker.fetch(new Request('http://example.test/v1/scores'), env)).status, 403);
  assert.equal((await worker.fetch(new Request('http://127.0.0.1/v1/scores'), env)).status, 200);
  assert.equal((await request('/v1/admin')).status, 404);
  assert.equal((await request('/v1/runs')).status, 405);
  assert.equal((await request('/v1/scores', {}, {method: 'DELETE'})).status, 405);
  assert.equal((await request('/v1/runs', game, {headers: {'Content-Type': 'text/plain'}})).status, 415);
  for (const body of ['null', '[]', 'not json', '']) {
    assert.equal((await request('/v1/runs', {}, {body})).status, 400);
  }
  assert.equal((await request('/v1/runs', game, {
    headers: {'Content-Type': 'application/json', 'Content-Length': '513'},
  })).status, 413);
  assert.equal((await request('/v1/runs', {payload: 'é'.repeat(300)})).status, 413);
});

test('la limitation réseau précède tout accès à D1', async t => {
  const {request, env} = fixture(t);
  const keys = new Set();
  env.RATE_LIMITER = {limit: ({key}) => {
    keys.add(key);
    return {success: false};
  }};
  env.DB = null;
  for (const [path, data] of [['/v1/runs', game], ['/v1/checkpoints', {}], ['/v1/scores', result], ['/v1/scores']]) {
    const response = await request(path, data, {headers: {'CF-Connecting-IP': '192.0.2.1'}});
    assert.equal(response.status, 429);
    assert.equal(response.headers.get('Retry-After'), '60');
  }
  assert.equal(keys.size, 4);
});

test('migration des anciens scores, des distances connues et de la modération', async t => {
  const {db, top} = fixture(t, db => db.exec(`
    INSERT INTO scores (id, player_hash, coach, version, name, score, distance, duration, posted_at, hidden)
    VALUES (41, 'old', 'alpin', '0.85.0', 'HIS', 980, 670, 40, 100, 0),
           (42, 'excluded', 'lagon', '0.84.0', 'BAN', 999, 700, 41, 101, 1)
  `));
  assert.deepEqual(await top(), []);
  const rows = await top('legacy=1');
  assert.deepEqual(rows, [{
    name: 'HIS', score: 980, distance: 670, coach: 'alpin', version: '0.85.0', difficulty: null, speedrun: null,
  }]);
  assert.deepEqual(await top('metric=distance&legacy=1'), rows);
  assert.deepEqual(await top('metric=difficulty&legacy=1'), []);
  assert.deepEqual(await top('metric=speedrun&legacy=1'), []);
  db.exec('UPDATE scores SET hidden = 0 WHERE id = 42');
  assert.deepEqual((await top('metric=distance&legacy=1')).map(row => row.name), ['BAN', 'HIS']);
  assert.deepEqual(await top('metric=distance&legacy=1&resumed=1'), []);
});

test('migration des quatre statistiques, de la modération et des tickets déjà émis', async t => {
  const {db, top} = fixture(t, null, db => {
    const insert = db.prepare(`
      INSERT INTO scores (id, player_hash, metric, coach, version, name, score, distance,
                          difficulty, speedrun, duration, posted_at, hidden)
      VALUES (?, 'history', ?, 'lagon', '0.86.0', 'HIS', 156000, 85000, 175, 2700123, 3000, 100, ?)
    `);
    ['score', 'distance', 'difficulty', 'speedrun'].forEach((metric, i) => insert.run(42 + i, metric, i === 3 ? 1 : 0));
    db.exec("INSERT INTO runs VALUES ('token', 'history', 'lagon', '0.86.0', 12345)");
  });
  assert.equal(db.prepare('SELECT base_duration FROM runs').get().base_duration, 0);
  assert.deepEqual(await top(), []);
  assert.deepEqual(db.prepare('SELECT id, resumed, priority, tiebreak FROM scores ORDER BY id').all()
    .map(row => Object.values(row)), [
    [42, 0, 156000, 85000], [43, 0, 85000, 0], [44, 0, 175, 0], [45, 0, -2700123, 0],
  ]);
  db.exec('UPDATE scores SET hidden = 0 WHERE id = 45');
  assert.equal((await top('metric=speedrun'))[0].name, 'HIS');
  assert.deepEqual(await top('metric=speedrun&resumed=1'), []);
});

test('sans et avec reprise, quatre classements par statistique et modération commune', async t => {
  const {db, request, start, save, post, advance, top} = fixture(t);
  const old = '0.85.0';
  for (const [version, direct, resumed, extra] of [[old, 'OLD', 'REP', 1000], [game.version, 'NEW', 'CHK', 0]]) {
    const checkpoint = randomBytes(32).toString('hex');
    const token = await start({version});
    advance(1800);
    const response = await save(token, checkpoint, 1800);
    assert.equal(response.status, 201);
    assert.deepEqual(await response.json(), {saved: true});
    assert.equal(db.prepare('SELECT COUNT(*) AS n FROM checkpoints').get().n, 1);
    const entry = db.prepare('SELECT * FROM checkpoints').get();
    assert.doesNotMatch(JSON.stringify(entry), new RegExp([checkpoint, token, player].join('|')));
    const stats = {duration: 3000, score: 200000 + extra, distance: 80000 + extra,
      difficulty: 150 + extra, speedrun: 2400000 - extra};
    advance(1200);
    assert.equal((await post(token, {...stats, name: direct})).status, 200);
    const retry = await start({version, checkpoint});
    advance(1200);
    assert.deepEqual(await (await post(retry, {...stats, name: resumed})).json(), {improved: true});
    assert.equal((await post(retry, {...stats, name: direct})).status, 410);
    advance(1);
  }
  for (const metric of ['score', 'distance', 'difficulty', 'speedrun']) {
    for (const [query, name] of [
      ['', 'NEW'], ['resumed=0', 'NEW'], ['resumed=1', 'CHK'], ['legacy=1', 'OLD'],
      ['legacy=1&resumed=1', 'REP'], ['version=' + old + '&resumed=1', 'REP'],
    ]) {
      const {scores, resumed} = await (await request('/v1/scores?metric=' + metric + '&' + query)).json();
      assert.deepEqual(scores.map(row => row.name), [name]);
      assert.equal(resumed, query.includes('resumed=1') ? true : undefined);
    }
  }
  db.exec("UPDATE scores SET hidden = 1 WHERE metric = 'score' AND name = 'REP'");
  assert.deepEqual(await top(), []);
  assert.deepEqual(await top('resumed=1&legacy=1&metric=distance'), []);
});

test('seul le dernier checkpoint validé du profil, du bus et de la version autorise une reprise', async t => {
  const {request, start, save, post, advance} = fixture(t);
  const token = await start();
  const first = randomBytes(32).toString('hex');
  const checkpoint = randomBytes(32).toString('hex');
  const body = {token, checkpoint, duration: 300};
  assert.equal((await request('/v1/checkpoints')).status, 405);
  for (const invalid of [{duration: 0}, {duration: 1.5}, {duration: '300'}, {checkpoint: token},
    {checkpoint: 1}, {token: null}, {player}, {resumed: true}]) {
    assert.equal((await request('/v1/checkpoints', {...body, ...invalid})).status, 400);
  }
  for (const invalid of [{checkpoint: ''}, {checkpoint: null}, {checkpoint: 1}, {resumed: true}]) {
    assert.equal((await request('/v1/runs', {...game, ...invalid})).status, 400);
  }
  assert.equal((await save(token, first, 300)).status, 410);
  advance(300);
  assert.equal((await save(token, first, 300)).status, 201);
  advance(300);
  assert.equal((await save(token, checkpoint, 600)).status, 201);
  assert.equal((await save(token, first, 300)).status, 410);
  for (const invalid of [{checkpoint: first}, {coach: 'lilas'}, {version: '1.0.0'}, {player: 'a'.repeat(64)}]) {
    assert.equal((await request('/v1/runs', {...game, checkpoint, ...invalid})).status, 410);
  }
  const retry = await start({checkpoint});
  assert.equal((await post(retry, {duration: 599})).status, 422);
  assert.equal((await post(await start({checkpoint}), {duration: 610})).status, 422);
  const second = await start({checkpoint});
  advance(120);
  assert.equal((await save(second, first, 720)).status, 201);
  assert.equal((await save(token, checkpoint, 720)).status, 410);
  assert.equal((await post(second, {duration: 720})).status, 200);
  assert.equal((await save(second, checkpoint, 721)).status, 410);
});

test('la durée et le délai de 24 h se vérifient par segment lors des reprises successives', async t => {
  const {env, start, save, post, advance, top} = fixture(t);
  const first = randomBytes(32).toString('hex');
  const checkpoint = randomBytes(32).toString('hex');
  const token = await start();
  const halfDay = 12 * 3600;
  advance(halfDay);
  assert.equal((await save(token, first, halfDay)).status, 201);
  advance(halfDay);
  assert.equal((await save(token, checkpoint, halfDay + 1)).status, 410);
  await worker.scheduled({scheduledTime: Date.now()}, env);
  const second = await start({checkpoint: first});
  advance(halfDay);
  assert.equal((await save(second, checkpoint, 2 * halfDay)).status, 201);
  advance(halfDay);
  assert.equal((await post(second, {duration: 2 * halfDay})).status, 410);
  const third = await start({checkpoint});
  advance(120);
  assert.equal((await post(third, {duration: 2 * halfDay + 120})).status, 200);
  assert.equal((await top('resumed=1')).length, 1);
  assert.deepEqual(await top(), []);
});

test('records indépendants par onglet et version, meilleur de chaque profil en Legacy', async t => {
  const {start, post, advance, top, request, db} = fixture(t);
  const oldVersion = '0.85.0';
  const rival = randomBytes(32).toString('hex');
  async function race(who, values) {
    const token = await start(who);
    advance(3000);
    const response = await post(token, {duration: 3000, ...values});
    assert.equal(response.status, 200);
    return (await response.json()).improved;
  }
  const old = {name: 'OLD', score: 230000, distance: 90000, difficulty: 150, speedrun: 2400000};
  assert.ok(await race({version: oldVersion}, old));
  assert.deepEqual(await top(), []);
  assert.ok(await race({}, {name: 'PTS', score: 210000, distance: 80000, difficulty: 110, speedrun: null}));
  assert.deepEqual(await top('metric=speedrun'), []);
  assert.ok(await race({}, {name: 'MET', score: 160000, distance: 92000, difficulty: 95, speedrun: 2600000}));
  assert.ok(await race({}, {name: 'DIF', score: 130000, distance: 85000, difficulty: 175, speedrun: 2500000}));
  const fast = {name: 'VIT', score: 125000, distance: 76000, difficulty: 90, speedrun: 2100000};
  assert.ok(await race({}, fast));
  assert.equal(await race({}, {...fast, name: 'TIE'}), false);
  assert.ok(await race({player: rival}, {name: 'RIV', score: 220000, distance: 91000, difficulty: 175, speedrun: 2300000}));
  const order = async query => (await top(query)).map(row => row.name);
  assert.deepEqual(await order(), ['RIV', 'PTS']);
  assert.deepEqual(await order('metric=distance'), ['MET', 'RIV']);
  assert.deepEqual(await order('metric=difficulty'), ['DIF', 'RIV']);
  assert.deepEqual(await order('metric=speedrun'), ['VIT', 'RIV']);
  assert.deepEqual(await order('version=' + oldVersion), ['OLD']);
  assert.deepEqual(await order('legacy=1'), ['OLD', 'RIV']);
  assert.deepEqual(await order('legacy=1&metric=distance'), ['MET', 'RIV']);
  assert.deepEqual(await order('legacy=1&metric=speedrun'), ['VIT', 'RIV']);
  assert.deepEqual((await top('legacy=1')).map(row => row.version), [oldVersion, game.version]);
  for (const [query, expected] of [['', game.version], ['legacy=1', game.version], ['version=' + oldVersion, oldVersion]]) {
    assert.equal((await (await request('/v1/scores?' + query)).json()).version, expected);
  }
  db.exec("UPDATE scores SET hidden = 1 WHERE name = 'OLD' AND metric = 'score'");
  assert.equal(await race({version: '1.0.0'}, fast), false);
  assert.deepEqual(await order('legacy=1&metric=speedrun'), ['RIV']);
  assert.deepEqual(await order('metric=difficulty'), ['RIV']);
});

test('paramètres de classement, pourcentages et chronos invalides', async t => {
  const {request, post, start, advance} = fixture(t);
  for (const query of [
    'version=', 'version=0.1.1&legacy=1', 'legacy=all', 'metric=coach', 'version=1.02.3',
    'resumed=true', 'resumed=', 'resumed=1&resumed=0',
    'version=0.1.2&version=0.1.3', 'legacy=1&legacy=0', 'metric=score&metric=speedrun',
  ]) {
    assert.equal((await request('/v1/scores?' + query)).status, 400);
  }
  const token = await start();
  advance(120);
  for (const invalid of [
    {difficulty: 5}, {speedrun: null}, {speedrun: 80000, player},
    {difficulty: 5, speedrun: null, coach: 'alpin'}, {difficulty: 5, player},
    ...[null, -5, 0, '5', 1.5, 12, 2 ** 53].map(difficulty => ({difficulty, speedrun: null})),
    ...[0, -1, 123.4, '100000', false, 2 ** 53].map(speedrun => ({difficulty: 5, speedrun})),
  ]) {
    assert.equal((await post(token, invalid)).status, 400);
  }
  for (const invalid of [{difficulty: 500, speedrun: null}, {difficulty: 5, speedrun: 59999}, {difficulty: 5, speedrun: 120001}]) {
    assert.equal((await post(token, {...invalid, duration: 120})).status, 422);
  }
  assert.equal((await post(token, {difficulty: 5, speedrun: null})).status, 200);
});

test('la tâche planifiée suit les versions publiques, sans requête GitHub à la consultation', async t => {
  const {request, start, post, env, db} = fixture(t);
  const release = {draft: false, prerelease: false, tag_name: 'v0.99.0'};
  const github = t.mock.method(globalThis, 'fetch', async () => Response.json(release));
  const read = async (query = 'metric=score') => (await request('/v1/scores?' + query)).json();
  const sync = () => worker.scheduled({scheduledTime: Date.now()}, env);
  await sync(); // L'émulateur local reste hors ligne.
  assert.equal((await read()).version, game.version);
  assert.equal(github.mock.callCount(), 0);

  env.SYNC_RELEASES = 'true';
  await post(await start({version: '99.0.0'}), {name: 'DEV'});
  await post(await start({version: '0.100.0'}), {name: 'NEW', score: 230});
  assert.deepEqual(await read(), {version: game.version, scores: []});
  assert.equal(github.mock.callCount(), 0);
  await sync();
  assert.equal((await read()).version, '0.99.0');
  const [url, options] = github.mock.calls[0].arguments;
  assert.equal(url, 'https://api.github.com/repos/francoispeyret/BusStation4/releases/latest');
  assert.equal(options.redirect, 'manual');
  assert.ok(options.signal instanceof AbortSignal);
  assert.deepEqual([...new Headers(options.headers).keys()], ['accept', 'user-agent']);

  release.tag_name = 'v0.100.0';
  await sync();
  assert.equal((await read()).scores[0].name, 'NEW');
  assert.equal((await read('metric=distance')).version, '0.100.0');
  assert.equal((await read('metric=difficulty&legacy=1')).version, '0.100.0');
  assert.equal(github.mock.callCount(), 2);
  release.tag_name = 'v0.99.9';
  await sync();
  assert.equal((await read()).version, '0.100.0');
  assert.equal(db.prepare('SELECT count(*) AS n FROM live_release').get().n, 1);
  env.LIVE_VERSION = '1.0.0';
  assert.equal((await read()).version, '1.0.0');
});

test('si le quota GitHub est épuisé, seul le lien de release du dépôt peut avancer le Live', async t => {
  const {env, request} = fixture(t);
  env.SYNC_RELEASES = 'true';
  const page = 'https://github.com/francoispeyret/BusStation4/releases/';
  const api = 'https://api.github.com/repos/francoispeyret/BusStation4/releases/latest';
  let status = 403;
  let target = page + 'tag/v0.112.0';
  const github = t.mock.method(globalThis, 'fetch', async url => url === api
    ? new Response(null, {status}) : Response.redirect(target, 302));
  const warn = t.mock.method(console, 'warn', () => {});
  const sync = async () => {
    await worker.scheduled({scheduledTime: Date.now()}, env);
    return (await (await request('/v1/scores')).json()).version;
  };
  assert.equal(await sync(), '0.112.0');
  status = 429;
  target = page + 'tag/v0.112.1';
  assert.equal(await sync(), '0.112.1');
  assert.equal(warn.mock.callCount(), 0);
  status = 503;
  for (target of [
    'https://example.org/tag/v1.0.0', 'https://github.com/other/BusStation4/releases/tag/v1.0.0',
    page + 'tag/v1.0.0?next=1', page + 'tag/v1.0.0-rc.1', page + 'tag/v01.0.0',
  ]) {
    assert.equal(await sync(), '0.112.1');
  }
  assert.equal(warn.mock.callCount(), 5);
  for (const [index, call] of github.mock.calls.entries()) {
    const [url, options] = call.arguments;
    assert.equal(url, index % 2 ? page + 'latest' : api);
    assert.equal(options.method ?? 'GET', index % 2 ? 'HEAD' : 'GET');
    assert.equal(options.redirect, 'manual');
  }
});

test('panne GitHub ou publication invalide, conservation de la version et purge indépendante', async t => {
  const {env, request, start, db, advance} = fixture(t);
  env.SYNC_RELEASES = 'true';
  const release = {draft: false, prerelease: false, tag_name: 'v1.0.0'};
  const github = t.mock.method(globalThis, 'fetch', async () => Response.json(release));
  const warn = t.mock.method(console, 'warn', () => {});
  const sync = () => worker.scheduled({scheduledTime: Date.now()}, env);
  await sync();
  await start();
  advance(24 * 3600);
  for (const response of [
    () => { throw new Error('offline'); },
    () => new Response(null, {status: 429}),
    () => Response.redirect('https://example.org/tag/v2.0.0', 302),
    () => new Response('{', {headers: {'Content-Type': 'application/json'}}),
    () => Response.json({...release, tag_name: 'v2.0.0', body: 'x'.repeat(256 * 1024)}),
    ...[
      {tag_name: 'v2.0.0', draft: true}, {tag_name: 'v2.0.0', prerelease: true},
      {tag_name: 'v2.0.0', prerelease: null}, {tag_name: '2.0.0'}, {tag_name: 'v2.0.0-beta.1'},
      {tag_name: 'v02.0.0'}, {tag_name: 'v1000000000.0.0'}, {tag_name: ['v2.0.0']},
    ].map(fields => () => Response.json({...release, ...fields})),
  ]) {
    github.mock.mockImplementation(response);
    const warnings = warn.mock.callCount();
    await sync();
    assert.equal(warn.mock.callCount(), warnings + 1);
    assert.equal((await (await request('/v1/scores?metric=score')).json()).version, '1.0.0');
  }
  assert.equal(db.prepare('SELECT count(*) AS n FROM runs').get().n, 0);
});
