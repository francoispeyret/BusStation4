import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {Miniflare} from 'miniflare';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const config = JSON.parse(read('wrangler.json'));

// Un mock de fetch dans Node ne vérifie pas les options acceptées par workerd.
test('le cron Cloudflare contacte GitHub et met à jour D1 dans le moteur du Worker', async t => {
  const calls = [];
  const replies = [
    Response.json({draft: false, prerelease: false, tag_name: 'v0.112.0'}),
    new Response('Quota', {status: 429}),
    Response.redirect('https://github.com/francoispeyret/BusStation4/releases/tag/v0.112.1', 302),
  ];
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
          SYNC_RELEASES: {type: 'text', value: 'true'},
        },
      },
      dev: {
        outboundService: {type: 'fetcher', handler(request) {
          calls.push(request.url);
          return replies.shift();
        }},
      },
    }],
  });
  t.after(() => mf.dispose());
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
