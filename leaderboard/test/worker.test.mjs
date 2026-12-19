import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {DatabaseSync} from 'node:sqlite';
import test from 'node:test';
import worker from '../src/worker.mjs';

const schema = readFileSync(new URL('../migrations/0001_leaderboard.sql', import.meta.url), 'utf8');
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

function fixture(t) {
  const db = new DatabaseSync(':memory:');
  t.after(() => db.close());
  db.exec(schema);
  let now = Date.now();
  t.mock.method(Date, 'now', () => now);
  const env = {DB: d1(db), RATE_LIMITER: {limit: async () => ({success: true})}};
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
    async top() {
      const response = await request('/v1/scores');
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
  assert.deepEqual(await top(), [{name: 'BUS', score: 226, distance: 100, coach: 'alpin'}]);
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
  assert.deepEqual(await top(), [
    {name: 'AAA', score: 226, distance: 110, coach: 'alpin'},
    {name: 'BUS', score: 226, distance: 110, coach: 'lilas'},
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
    INSERT INTO scores (player_hash, coach, version, name, score, distance, duration, posted_at)
    VALUES (?, 'alpin', '0.86.0', 'TOP', ?, 100, 5, ?)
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
  for (const [path, data] of [['/v1/runs', game], ['/v1/scores', result], ['/v1/scores']]) {
    const response = await request(path, data, {headers: {'CF-Connecting-IP': '192.0.2.1'}});
    assert.equal(response.status, 429);
    assert.equal(response.headers.get('Retry-After'), '60');
  }
  assert.equal(keys.size, 3);
});
