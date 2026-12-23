import {spawnSync} from 'node:child_process';
import {mkdirSync, readFileSync, renameSync, unlinkSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createInterface} from 'node:readline/promises';

const remote = 'wrangler.remote.json';
const report = join(import.meta.dirname, '.wrangler', `deploy-${process.pid}.jsonl`);
const project = join(import.meta.dirname, '..', 'project.godot');
const setting = /^(\[leaderboard\]\s+url=)"[^"\r\n]*"/m;

function wrangler(args, env = {}) {
  const json = args.includes('--json');
  const child = spawnSync(process.execPath, ['node_modules/wrangler/bin/wrangler.js', ...args], {
    cwd: import.meta.dirname,
    env: { ...process.env, ...env },
    encoding: 'utf8',
    stdio: json ? ['ignore', 'pipe', 'inherit'] : 'inherit',
  });
  if (child.error) throw child.error;
  if (child.status !== 0) {
    if (args[0] === 'whoami') throw new Error('Vérifie ta connexion avec npx wrangler login.');
    throw new Error(`Échec de wrangler ${args.join(' ')}. Corrige l’erreur puis relance npm run setup.`);
  }
  if (json) return JSON.parse(child.stdout);
}

async function setup() {
  const original = readFileSync(project, 'utf8');
  if (!setting.test(original)) throw new Error('Réglage leaderboard/url introuvable dans project.godot.');
  const config = JSON.parse(readFileSync(new URL('./wrangler.json', import.meta.url), 'utf8'));
  const version = /^config\/version="([^"]+)"/m.exec(original)?.[1];
  if (!version) throw new Error('Version introuvable dans project.godot.');
  if (process.argv.includes('--local')) {
    return wrangler(['dev', '--local', '--var', 'LIVE_VERSION:' + version]);
  }
  config.vars = { ...config.vars, LIVE_VERSION: version, SYNC_RELEASES: 'true' };
  const db = config.d1_databases.find(entry => entry.binding === 'DB');
  const { accounts } = wrangler(['whoami', '--json']);
  const account = process.env.CLOUDFLARE_ACCOUNT_ID
    ? accounts.find(a => a.id === process.env.CLOUDFLARE_ACCOUNT_ID)
    : accounts.length === 1 ? accounts[0] : null;
  if (!account) {
    for (const a of accounts) console.log(`${a.name} · ${a.id}`);
    throw new Error('Choisis un compte avec CLOUDFLARE_ACCOUNT_ID=<identifiant> npm run setup.');
  }
  const env = { CLOUDFLARE_ACCOUNT_ID: account.id };
  const lookup = () => wrangler(['d1', 'list', '--json'], env).find(d => d.name === db.database_name);
  let database = lookup();

  console.log(`Compte Cloudflare · ${account.name} (${account.id})`);
  console.log(`Base D1 · ${db.database_name} · ${database ? 'réutilisation' : 'création'} et application des migrations.`);
  console.log(`Worker public · ${config.name} · création ou remplacement sur workers.dev.`);
  console.log(`Classements live · synchronisation GitHub, version de repli ${version}.`);
  console.log('Jeu local · mise à jour de l’adresse publique dans project.godot après le déploiement.');
  const prompt = createInterface({ input: process.stdin, output: process.stdout });
  try {
    const reply = await prompt.question('Tape « oui » pour déployer le classement de Bus Station 4. ');
    if (reply.trim().toLowerCase() !== 'oui') {
      console.log('Annulé. Aucune modification distante.');
      return;
    }
  } finally {
    prompt.close();
  }

  if (!database) {
    wrangler(['d1', 'create', db.database_name, '--no-update-config'], env);
    database = lookup();
  }
  if (!database?.uuid) throw new Error('Base D1 introuvable. Relance npm run setup dans quelques instants.');
  db.database_id = database.uuid;
  config.account_id = account.id;
  writeFileSync(join(import.meta.dirname, remote), JSON.stringify(config, null, 2) + '\n');
  wrangler(['d1', 'migrations', 'apply', db.binding, '--remote', '--force', '--config', remote], env);

  // Laisser le terminal à Wrangler pour le choix initial du sous-domaine workers.dev.
  mkdirSync(join(import.meta.dirname, '.wrangler'), { recursive: true });
  writeFileSync(report, '');
  wrangler(['deploy', '--config', remote, '--keep-vars'], { ...env, WRANGLER_OUTPUT_FILE_PATH: report });
  const output = readFileSync(report, 'utf8');
  unlinkSync(report);
  const deployment = output.split('\n').filter(Boolean).map(line => JSON.parse(line))
    .find(entry => entry.type === 'deploy' && entry.worker_name === config.name);
  const url = deployment?.targets?.find(target => target.startsWith(`https://${config.name}.`)
    && /^https:\/\/[a-z0-9-]+\.[a-z0-9-]+\.workers\.dev$/.test(target));
  if (!url) throw new Error('URL introuvable. Vérifie le déploiement dans Cloudflare → Workers & Pages.');
  console.log(`\nClassement public · ${url}`);
  if (readFileSync(project, 'utf8') !== original) {
    throw new Error('project.godot a changé pendant le déploiement. Relance le script pour le raccorder.');
  }
  const updated = original.replace(setting, `$1"${url}"`);
  if (updated !== original) {
    const temporary = `${project}.${process.pid}.tmp`;
    writeFileSync(temporary, updated, {flag: 'wx'});
    renameSync(temporary, project);
  }
  console.log('Le projet Godot est configuré. Rouvre le jeu pour tester le classement.');
  console.log('Les exécutables déjà distribués nécessitent une nouvelle compilation.');
}

setup().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
