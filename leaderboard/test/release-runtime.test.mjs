import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {Miniflare} from 'miniflare';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const config = JSON.parse(read('wrangler.json'));

function runtime(t, handler) {
  const [limiter] = config.ratelimits;
  const mf = new Miniflare({
    cf: false,
    workers: [{
      config: {
        name: config.name,
        compatibilityDate: config.compatibility_date,
        compatibilityFlags: config.compatibility_flags,
        manifest: {
          mainModule: config.main,
          modules: {[config.main]: {type: 'esm', contents: read(config.main)}},
        },
        env: {
          DB: {type: 'd1', id: 'DB'},
          RATE_LIMITER: {type: 'rate-limit', namespace: limiter.namespace_id, simple: limiter.simple},
          LIVE_VERSION: {type: 'text', value: '1.0.0'},
          SYNC_RELEASES: {type: 'text', value: 'true'},
        },
      },
      dev: {outboundService: {type: 'fetcher', handler}},
    }],
  });
  t.after(() => mf.dispose());
  return mf;
}

// Un mock de fetch dans Node ne vérifie pas les options acceptées par workerd.
test('le cron Cloudflare contacte GitHub et met à jour D1 dans le moteur du Worker', async t => {
  const calls = [];
  const replies = [
    Response.json({draft: false, prerelease: false, tag_name: 'v0.112.0'}),
    new Response('Quota', {status: 429}),
    Response.redirect('https://github.com/francoispeyret/BusStation4/releases/tag/v0.112.1', 302),
  ];
  const mf = runtime(t, request => {
    calls.push(request.url);
    return replies.shift();
  });
  const db = await mf.getD1Database('DB');
  await db.prepare('CREATE TABLE runs (started_at INTEGER)').run();
  await db.prepare(read('migrations/0003_live_release.sql')).run();
  const worker = await mf.getWorker();
  const sync = () => worker.scheduled({cron: config.triggers.crons[0]});
  await sync();
  assert.deepEqual(calls, ['https://api.github.com/repos/francoispeyret/BusStation4/releases/latest']);
  assert.deepEqual(await db.prepare('SELECT * FROM live_release').first(),
    {id: 1, major: 0, minor: 112, patch: 0});
  await sync();
  assert.equal(calls.length, 3);
  assert.equal(calls[2], 'https://github.com/francoispeyret/BusStation4/releases/latest');
  assert.equal(await db.prepare('SELECT patch FROM live_release').first('patch'), 1);
});

test('D1 migre les tables et publie séparément une course directe et une reprise', async t => {
  const mf = runtime(t, () => assert.fail('Aucun accès extérieur attendu'));
  const db = await mf.getD1Database('DB');
  for (const migration of ['0001_leaderboard', '0002_rankings', '0003_live_release', '0004_checkpoints']) {
    const statements = read('migrations/' + migration + '.sql').trim().split(/;\s*/).filter(Boolean);
    await db.batch(statements.map(sql => db.prepare(sql)));
  }
  const api = async (path, data) => {
    const response = await mf.dispatchFetch('https://example.test/v1/' + path, data && {
      method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(data),
    });
    const body = await response.json();
    assert.ok(response.ok, path + ' ' + JSON.stringify(body));
    return body;
  };
  const player = {player: 'a'.repeat(64), coach: 'alpin', version: '1.0.0'};
  const checkpoint = 'b'.repeat(64);
  const score = {score: 125, distance: 100, duration: 6, difficulty: 5, speedrun: null};
  const {token} = await api('runs', player);
  await api('checkpoints', {token, checkpoint, duration: 5});
  await api('scores', {...score, token, name: 'BUS'});
  const retry = await api('runs', {...player, checkpoint});
  await api('scores', {...score, token: retry.token, name: 'REP'});
  assert.equal((await api('scores')).scores[0].name, 'BUS');
  const resumed = await api('scores?metric=difficulty&legacy=1&resumed=1');
  assert.equal(resumed.resumed, true);
  assert.equal(resumed.scores[0].name, 'REP');
});
