import {strict as assert} from 'node:assert';
import {spawnSync} from 'node:child_process';
import {copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import test from 'node:test';

test('le déploiement demande confirmation, crée D1 une seule fois et publie après migration', t => {
  const root = mkdtempSync(join(tmpdir(), 'bs4-setup-'));
  t.after(() => rmSync(root, {recursive: true, force: true}));
  const dir = join(root, 'leaderboard');
  mkdirSync(dir);
  const project = '[application]\nconfig/version="1.2.3"\n\n[leaderboard]\n\nurl=""\n\n[other]\nurl="intact"\n';
  writeFileSync(join(root, 'project.godot'), project);
  const read = name => readFileSync(join(dir, name), 'utf8');
  for (const file of ['setup.mjs', 'wrangler.json']) {
    copyFileSync(new URL('../' + file, import.meta.url), join(dir, file));
  }
  const local = read('wrangler.json');
  // Le processus ne voit que ce double de Wrangler et ne reçoit aucun identifiant du poste.
  const cli = join(dir, 'node_modules/wrangler/bin');
  mkdirSync(cli, {recursive: true});
  writeFileSync(join(cli, 'wrangler.js'), `
    const fs = require('node:fs');
    const cmd = process.argv.slice(2).join(' ');
    fs.appendFileSync('calls', cmd + '\\n');
    if (cmd === 'whoami --json') console.log(JSON.stringify({accounts: [{id: 'demo', name: 'Test'}]}));
    else if (cmd === 'dev --local --var LIVE_VERSION:1.2.3') process.exit(0);
    else if (cmd === 'd1 list --json') console.log(fs.existsSync('db') ? fs.readFileSync('db','utf8') : '[]');
    else if (cmd === 'd1 create bs4-classement --no-update-config') {
      fs.writeFileSync('db', JSON.stringify([{name: 'bs4-classement', uuid: 'my-db'}]), {flag: 'wx'});
    } else if (cmd === 'd1 migrations apply DB --remote --force --config wrangler.remote.json') {
      if (process.env.FAIL_MIGRATION) process.exit(1);
    } else if (cmd === 'deploy --config wrangler.remote.json --keep-vars') {
      fs.writeFileSync(process.env.WRANGLER_OUTPUT_FILE_PATH, JSON.stringify({
        type: 'deploy', worker_name: 'bs4-classement',
        targets: ['schedule: 17 * * * *', 'https://bs4-classement.test.workers.dev'],
      }));
    } else process.exit(1);
  `);
  const run = (input, env = {}) => spawnSync(process.execPath, ['setup.mjs'], {
    cwd: dir, input: input + '\n', encoding: 'utf8', env,
  });
  assert.equal(run('non').status, 0);
  assert.equal(read('calls'), 'whoami --json\nd1 list --json\n');
  assert.equal(run('oui', {FAIL_MIGRATION: '1'}).status, 1);
  assert.equal(read('../project.godot'), project);
  assert.doesNotMatch(read('calls'), /^deploy/m);
  for (let n = 0; n < 2; n++) {
    const result = run('oui');
    assert.equal(result.status, 0, result.stderr);
    const url = 'https://bs4-classement.test.workers.dev';
    assert.ok(result.stdout.includes(url));
    assert.equal(read('../project.godot'), project.replace('url=""', `url="${url}"`));
  }
  assert.equal(read('calls').match(/^d1 create/gm).length, 1);
  assert.equal(read('calls').match(/^deploy/gm).length, 2);
  assert.equal(read('wrangler.json'), local);
  const remote = JSON.parse(read('wrangler.remote.json'));
  assert.deepEqual(remote.vars, {LIVE_VERSION: '1.2.3', SYNC_RELEASES: 'true'});
  const dev = spawnSync(process.execPath, ['setup.mjs', '--local'], {cwd: dir, env: {}});
  assert.equal(dev.status, 0);
  assert.match(read('calls'), /dev --local --var LIVE_VERSION:1.2.3\n$/);
  assert.equal(remote.account_id, 'demo');
  assert.equal(remote.d1_databases[0].database_id, 'my-db');
});
