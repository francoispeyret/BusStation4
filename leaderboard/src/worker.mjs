const COACHES = new Set([
  'alpin', 'lagon', 'ecolier', 'nocturne', 'imperiale', 'belvedere', 'lilas',
  'bivouac', 'solaire', 'mistral', 'bloc', 'mue', 'dragon', 'licorne', 'neon',
  'dragster', 'militaire', 'crs', 'pompier',
]);
const RUN_TTL_MS = 24 * 60 * 60 * 1000;
// Le client limite la requête de départ à 8 s et arrondit la durée à la seconde supérieure.
const START_GRACE_MS = 9_000;
const MAX_BODY_BYTES = 512;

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

async function readBody(request) {
  const type = request.headers.get('Content-Type')?.split(';')[0].trim().toLowerCase();
  if (type !== 'application/json') throw new RequestError(415, 'json_required');
  if (Number(request.headers.get('Content-Length')) > MAX_BODY_BYTES) {
    throw new RequestError(413, 'body_too_large');
  }
  if (!request.body) throw new RequestError(400, 'invalid_json');

  // Limiter aussi les flux sans Content-Length avant de décoder le JSON.
  const reader = request.body.getReader();
  const bytes = new Uint8Array(MAX_BODY_BYTES);
  let length = 0;
  while (true) {
    const {value, done} = await reader.read();
    if (done) break;
    if (length + value.byteLength > MAX_BODY_BYTES) {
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
  const {token, name, score, distance, duration} = data;
  if (Object.keys(data).length !== 5 || !validKey(token)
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

  const tokenHash = await hash(token);
  const now = Date.now();
  const earliest = now - RUN_TTL_MS;
  const latest = now - duration * 1000 + START_GRACE_MS;
  // D1 exécute batch dans une transaction. Même deux envois simultanés ne
  // peuvent utiliser qu'une fois le jeton, y compris pour un score inférieur.
  const [saved, consumed] = await db.batch([
    db.prepare(`
      INSERT INTO scores (player_hash, coach, version, name, score, distance, duration, posted_at)
      SELECT player_hash, coach, version, ?, ?, ?, ?, ?
      FROM runs WHERE token_hash = ? AND started_at > ? AND started_at <= ?
      ON CONFLICT(player_hash) DO UPDATE SET
          coach = excluded.coach, version = excluded.version, name = excluded.name,
          score = excluded.score, distance = excluded.distance,
          duration = excluded.duration, posted_at = excluded.posted_at
      WHERE scores.hidden = 0 AND (excluded.score, excluded.distance) > (scores.score, scores.distance)
      RETURNING id
    `).bind(name, score, distance, duration, now, tokenHash, earliest, latest),
    db.prepare('DELETE FROM runs WHERE token_hash = ? RETURNING started_at').bind(tokenHash),
  ]);
  const run = consumed.results[0];
  if (!run || run.started_at <= earliest) throw new RequestError(410, 'run_unavailable');
  if (run.started_at > latest) throw new RequestError(422, 'run_too_short');
  return json({improved: saved.results.length === 1});
}

async function getScores(db) {
  const {results} = await db.prepare(`
    SELECT name, score, distance, coach FROM scores WHERE hidden = 0
    ORDER BY score DESC, distance DESC, posted_at, id LIMIT 100
  `).all();
  return json({scores: results});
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
  if (read) return getScores(env.DB);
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
  },
};
