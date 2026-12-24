const COACHES = new Set([
  'alpin', 'lagon', 'ecolier', 'nocturne', 'imperiale', 'belvedere', 'lilas',
  'bivouac', 'solaire', 'mistral', 'bloc', 'mue', 'dragon', 'licorne', 'neon',
  'dragster', 'militaire', 'crs', 'pompier',
]);
const RUN_TTL_MS = 24 * 60 * 60 * 1000;
// Le client limite la requête de départ à 8 s et arrondit la durée à la seconde supérieure.
const START_GRACE_MS = 9_000;
const MAX_BODY_BYTES = 512;
const LATEST_RELEASE = 'https://api.github.com/repos/francoispeyret/BusStation4/releases/latest';
const RELEASES_PAGE = 'https://github.com/francoispeyret/BusStation4/releases/';
const METRICS = ['score', 'distance', 'difficulty', 'speedrun'];
const RANKING = 'priority DESC, tiebreak DESC, posted_at, id';

function json(data, status = 200, headers = {}) {
  return Response.json(data, {
    status,
    headers: {'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', ...headers},
  });
}

class RequestError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
  }
}

async function readBody(request, limit = MAX_BODY_BYTES) {
  const type = request.headers.get('Content-Type')?.split(';')[0].trim().toLowerCase();
  if (type !== 'application/json') throw new RequestError(415, 'json_required');
  if (Number(request.headers.get('Content-Length')) > limit) {
    throw new RequestError(413, 'body_too_large');
  }
  if (!request.body) throw new RequestError(400, 'invalid_json');

  // Limiter aussi les flux sans Content-Length avant de décoder le JSON.
  const reader = request.body.getReader();
  const bytes = new Uint8Array(limit);
  let length = 0;
  while (true) {
    const {value, done} = await reader.read();
    if (done) break;
    if (length + value.byteLength > limit) {
      await reader.cancel();
      throw new RequestError(413, 'body_too_large');
    }
    bytes.set(value, length);
    length += value.byteLength;
  }
  try {
    const data = JSON.parse(new TextDecoder('utf-8', {fatal: true}).decode(bytes.subarray(0, length)));
    if (data && typeof data === 'object' && !Array.isArray(data)) return data;
  } catch {
    // Le corps ne doit jamais être recopié dans une erreur ou un journal.
  }
  throw new RequestError(400, 'invalid_json');
}

function hex(bytes) {
  return Array.from(bytes, byte => byte.toString(16).padStart(2, '0')).join('');
}

async function hash(value) {
  const data = new TextEncoder().encode(value);
  return hex(new Uint8Array(await crypto.subtle.digest('SHA-256', data)));
}

function validKey(value) {
  return typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);
}

function validVersion(value) {
  if (typeof value !== 'string' || value.length > 64) return false;
  const match = /^(\d+\.\d+\.\d+)(?:-([a-z0-9.-]+))?(?:\+([a-z0-9.-]+))?$/i.exec(value);
  if (!match) return false;
  const [, core, prerelease, build] = match;
  const invalidNumber = id => /^0\d+$/.test(id);
  return !core.split('.').some(invalidNumber)
    && !prerelease?.split('.').some(id => !id || invalidNumber(id))
    && !build?.split('.').includes('');
}

// Même format que le programme de mise à jour du jeu, neuf chiffres par composante.
function stableVersion(version) {
  return validVersion(version) && /^\d{1,9}\.\d{1,9}\.\d{1,9}$/.test(version)
    ? version.split('.').map(Number) : null;
}

async function latestTag() {
  // Avec la date de compatibilité du Worker, "error" échoue avant l'envoi.
  // Ne suivre aucune redirection, y compris si l'API change d'adresse.
  const headers = {'User-Agent': 'BusStation4-Leaderboard'};
  const response = await fetch(LATEST_RELEASE, {
    headers: {...headers, Accept: 'application/json'},
    redirect: 'manual', signal: AbortSignal.timeout(5000),
  });
  if ([403, 429].includes(response.status) || response.status >= 500) {
    // Le quota anonyme de l'API peut être partagé. Lire uniquement la cible
    // du lien public de la dernière release, jamais le contenu de cette cible.
    await response.body?.cancel();
    const page = await fetch(RELEASES_PAGE + 'latest', {
      method: 'HEAD', headers, redirect: 'manual', signal: AbortSignal.timeout(5000),
    });
    const location = page.headers.get('Location');
    const prefix = RELEASES_PAGE + 'tag/';
    if (page.status === 302 && location?.startsWith(prefix)) return location.slice(prefix.length);
    throw new RequestError(page.status, 'github_latest_redirect');
  }
  if (response.status !== 200) throw new RequestError(response.status, 'github_latest');
  const release = await readBody(response, 256 * 1024);
  if (release.draft === false && release.prerelease === false) return release.tag_name;
}

async function syncRelease(db) {
  let parts;
  try {
    const tag = await latestTag();
    parts = typeof tag === 'string' && tag.startsWith('v') && stableVersion(tag.slice(1));
  } catch (error) {
    // Garder le dernier classement et signaler l'échec sans journaliser de réponse.
    console.warn('Synchronisation GitHub impossible', error instanceof RequestError
      ? `${error.message} (${error.status})` : error.name);
    return;
  }
  if (!parts) {
    console.warn('Version publique GitHub invalide');
    return;
  }
  // Comparaison numérique et atomique même si deux tâches finissent dans le désordre.
  await db.prepare(`
    INSERT INTO live_release (id, major, minor, patch) VALUES (1, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET major = excluded.major, minor = excluded.minor, patch = excluded.patch
    WHERE (excluded.major, excluded.minor, excluded.patch) > (major, minor, patch)
  `).bind(...parts).run();
}

async function liveVersion(db, fallback) {
  const row = await db.prepare(`
    SELECT major || '.' || minor || '.' || patch AS version FROM live_release
    WHERE id = 1 AND (major, minor, patch) >= (?, ?, ?)
  `).bind(...(stableVersion(fallback) ?? [0, 0, 0])).first();
  return row?.version ?? fallback;
}

async function startRun(db, data) {
  const {player, coach, version} = data;
  if (Object.keys(data).length !== 3 || !validKey(player) || !COACHES.has(coach) || !validVersion(version)) {
    throw new RequestError(400, 'invalid_run');
  }
  const token = hex(crypto.getRandomValues(new Uint8Array(32)));
  const [tokenHash, playerHash] = await Promise.all([hash(token), hash(player)]);
  await db.prepare(
    'INSERT INTO runs (token_hash, player_hash, coach, version, started_at) VALUES (?, ?, ?, ?, ?)'
  ).bind(tokenHash, playerHash, coach, version, Date.now()).run();
  return json({token}, 201);
}

async function postScore(db, data) {
  const {token, name, score, distance, duration, difficulty = null, speedrun = null} = data;
  const classic = !Object.hasOwn(data, 'difficulty') && !Object.hasOwn(data, 'speedrun');
  if (Object.keys(data).length !== (classic ? 5 : 7) || !validKey(token)
      || (!classic && (!Number.isSafeInteger(difficulty) || difficulty <= 0 || difficulty % 5 !== 0
        || !Object.hasOwn(data, 'speedrun')))
      || (speedrun !== null && (!Number.isSafeInteger(speedrun) || speedrun <= 0))
      || typeof name !== 'string' || !/^[A-Z]{3}$/.test(name)
      || !Number.isSafeInteger(score) || score < 0
      || !Number.isSafeInteger(distance) || distance < 0
      || !Number.isSafeInteger(duration) || duration < 1) {
    throw new RequestError(400, 'invalid_score');
  }

  // run.gd compte les mètres conduits (fusée à 300 km/h), sans le vol de la soucoupe.
  // Une seconde de marge couvre les arrondis. Les amendes peuvent
  // faire descendre les points sous les mètres et le combo croît sans plafond.
  if (duration * 1000 > RUN_TTL_MS || distance > (duration + 1) * 300 / 3.6) {
    throw new RequestError(422, 'invalid_distance_or_duration');
  }
  // Filtre volontairement large pour les bonus et combos, sans preuve de la partie.
  const maxScore = distance === 0 ? 0 : distance + (10 * distance + 500) * (1 + distance / 250);
  if (score > maxScore) throw new RequestError(422, 'implausible_score');

  // Marges larges. Les tours font 1 km et le premier cycle se termine au
  // plus tôt au tour 70. Le chrono est arrêté à la victoire, en millisecondes.
  if (difficulty > 20 + distance / 50 || (speedrun !== null
      && (speedrun < 60_000 || speedrun > duration * 1000))) {
    throw new RequestError(422, 'implausible_record');
  }

  const tokenHash = await hash(token);
  const now = Date.now();
  const earliest = now - RUN_TTL_MS;
  const latest = now - duration * 1000 + START_GRACE_MS;
  // D1 exécute batch dans une transaction. Même deux envois simultanés ne
  // peuvent utiliser qu'une fois le jeton, y compris pour un score inférieur.
  const metrics = METRICS.filter(metric => data[metric] != null);
  const saves = metrics.map(metric => db.prepare(`
    INSERT INTO scores (player_hash, metric, coach, version, name, score, distance,
                        difficulty, speedrun, duration, posted_at)
    SELECT player_hash, ?, coach, version, ?, ?, ?, ?, ?, ?, ?
    FROM runs WHERE token_hash = ? AND started_at > ? AND started_at <= ?
      AND NOT EXISTS (SELECT 1 FROM scores WHERE player_hash = runs.player_hash AND hidden = 1)
    ON CONFLICT(player_hash, metric, version) DO UPDATE SET
        coach = excluded.coach, name = excluded.name,
        score = excluded.score, distance = excluded.distance,
        difficulty = excluded.difficulty, speedrun = excluded.speedrun,
        duration = excluded.duration, posted_at = excluded.posted_at
    WHERE (excluded.priority, excluded.tiebreak) > (scores.priority, scores.tiebreak)
    RETURNING metric
  `).bind(metric, name, score, distance, difficulty, speedrun, duration, now, tokenHash, earliest, latest));
  const saved = await db.batch([
    ...saves,
    db.prepare('DELETE FROM runs WHERE token_hash = ? RETURNING started_at').bind(tokenHash),
  ]);
  const run = saved.pop().results[0];
  if (!run || run.started_at <= earliest) throw new RequestError(410, 'run_unavailable');
  if (run.started_at > latest) throw new RequestError(422, 'run_too_short');
  // Les anciens clients n'annoncent que l'amélioration du score.
  return json({improved: saved.some(({results}) => results.some(row => !classic || row.metric === 'score'))});
}

async function getScores(db, params, fallback) {
  const metric = params.get('metric') ?? 'score';
  const selected = params.get('version');
  const legacy = params.get('legacy') ?? '0';
  if (!METRICS.includes(metric) || (selected !== null && !validVersion(selected)) || !['0', '1'].includes(legacy)
      || (legacy === '1' && params.has('version'))
      || ['metric', 'version', 'legacy'].some(key => params.getAll(key).length > 1)) {
    throw new RequestError(400, 'invalid_ranking');
  }
  const version = selected ?? await liveVersion(db, fallback);
  // Parcourir l'index du classement et ne garder en Legacy que le meilleur
  // record par profil, toutes versions confondues, avant de limiter à 100.
  const scope = legacy === '1' ? `id = (
    SELECT id FROM scores WHERE player_hash = s.player_hash AND metric = s.metric
    ORDER BY ${RANKING} LIMIT 1
  )` : 'version = ?';
  const {results} = await db.prepare(`
    SELECT name, score, distance, difficulty, speedrun, coach, version
    FROM scores AS s WHERE metric = ? AND ${scope}
      AND NOT EXISTS (SELECT 1 FROM scores WHERE player_hash = s.player_hash AND hidden = 1)
    ORDER BY ${RANKING} LIMIT 100
  `).bind(...(legacy === '1' ? [metric] : [metric, version])).all();
  return json({scores: results, version});
}

async function handle(request, env) {
  const url = new URL(request.url);
  if (url.protocol !== 'https:' && !['localhost', '127.0.0.1', '[::1]'].includes(url.hostname)) {
    throw new RequestError(403, 'https_required');
  }
  const {pathname} = url;
  if (pathname !== '/v1/runs' && pathname !== '/v1/scores') {
    throw new RequestError(404, 'not_found');
  }
  const read = request.method === 'GET' && pathname === '/v1/scores';
  if (!read && request.method !== 'POST') {
    return json({error: 'method_not_allowed'}, 405, {Allow: pathname === '/v1/runs' ? 'POST' : 'GET, POST'});
  }

  // Aucun compte joueur. L'adresse réseau sert uniquement au compteur Cloudflare.
  const ip = request.headers.get('CF-Connecting-IP') || 'local';
  const key = [request.method, pathname, ip].join(':');
  if (!(await env.RATE_LIMITER.limit({key})).success) {
    return json({error: 'rate_limited'}, 429, {'Retry-After': '60'});
  }
  if (read) return getScores(env.DB, url.searchParams, env.LIVE_VERSION);
  const data = await readBody(request);
  return pathname === '/v1/runs' ? startRun(env.DB, data) : postScore(env.DB, data);
}

export default {
  async fetch(request, env) {
    try {
      return await handle(request, env);
    } catch (error) {
      if (error instanceof RequestError) return json({error: error.message}, error.status);
      return json({error: 'service_unavailable'}, 503);
    }
  },

  async scheduled(controller, env) {
    await env.DB.prepare('DELETE FROM runs WHERE started_at <= ?')
      .bind(controller.scheduledTime - RUN_TTL_MS).run();
    if (env.SYNC_RELEASES === 'true') await syncRelease(env.DB);
  },
};
