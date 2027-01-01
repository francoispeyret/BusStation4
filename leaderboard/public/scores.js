const number = new Intl.NumberFormat('fr-FR');
const clock = new Intl.DateTimeFormat('fr-FR', {hour: '2-digit', minute: '2-digit'});
const metrics = {
  score: {
    title: 'Score', format: number.format,
    rule: 'À score égal, la plus longue distance l’emporte.',
  },
  distance: {
    title: 'Distance', format: value => number.format(value) + ' m',
    rule: 'La plus longue distance parcourue en une course l’emporte.',
  },
  difficulty: {
    title: 'Difficulté', format: value => number.format(value) + ' %',
    rule: 'Seule la difficulté maximale atteinte pendant la course compte.',
  },
  speedrun: {
    title: 'Temps', format: formatTime,
    rule: 'Le chrono s’arrête à la victoire sur les huit boss différents, Michu compris, dans une même course.',
  },
};
const filters = document.querySelector('#filters');
const scope = document.querySelector('#scope');
const stat = document.querySelector('#stat');
const versionHeader = document.querySelector('#version');
const rule = document.querySelector('#rule');
const table = document.querySelector('#scores');
const refresh = document.querySelector('#refresh');
const message = document.querySelector('#message');
const empty = document.querySelector('#empty');
const updated = document.querySelector('#updated');
let currentRequest;

function formatTime(ms) {
  const two = n => String(n).padStart(2, '0');
  const seconds = Math.floor(ms / 1000);
  return [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, seconds % 60]
    .map(two).join(':') + ',' + String(ms % 1000).padStart(3, '0');
}

function validVersion(value) {
  return typeof value === 'string' && value.length <= 64 && /^\d+\.\d+\.\d+[-+.a-z0-9]*$/i.test(value);
}

function showScores({scores, version, resumed = false}, metric, legacy, requestedResume) {
  if (resumed !== requestedResume || !Array.isArray(scores) || scores.length > 100 || !validVersion(version)) throw new Error();
  const rows = document.createDocumentFragment();
  for (const [index, result] of scores.entries()) {
    const {name, version: release} = result;
    const value = result[metric];
    if (typeof name !== 'string' || !/^[A-Z]{3}$/.test(name) || !validVersion(release)
        || (!legacy && version !== release)
        || !Number.isSafeInteger(value) || value < (metric === 'speedrun' || metric === 'difficulty' ? 1 : 0)) {
      throw new Error();
    }
    const row = document.createElement('tr');
    const cell = (className, text) => {
      const td = row.insertCell();
      td.className = className;
      td.textContent = text;
    };
    cell('rank', String(index + 1).padStart(2, '0'));
    cell('name', name);
    cell('stat', metrics[metric].format(value));
    if (legacy) cell('version', release);
    rows.append(row);
  }
  table.replaceChildren(rows);
  scope.textContent = legacy ? 'Toutes versions' : 'v' + version;
  empty.hidden = scores.length > 0;
  message.textContent = scores.length ? '' : 'La première place est libre.';
  updated.textContent = 'Mis à jour à ' + clock.format(new Date());
}

async function loadScores() {
  currentRequest?.abort();
  const controller = new AbortController();
  currentRequest = controller;
  const metric = filters.elements.metric.value;
  const legacy = filters.elements.legacy.checked;
  const resumed = filters.elements.resumed.value === '1';
  const query = new URLSearchParams({metric});
  if (legacy) query.set('legacy', '1');
  if (resumed) query.set('resumed', '1');
  stat.textContent = metrics[metric].title;
  rule.textContent = metrics[metric].rule;
  versionHeader.hidden = !legacy;
  refresh.disabled = true;
  empty.hidden = true;
  message.textContent = 'Chargement du classement…';
  const timeout = setTimeout(() => controller.abort(), 10000);
  try {
    const response = await fetch('/v1/scores?' + query, {
      mode: 'same-origin', credentials: 'omit', cache: 'no-store', signal: controller.signal,
    });
    if (controller !== currentRequest) return;
    if (response.status === 429) {
      message.textContent = 'Trop de demandes. Réessaie dans une minute.';
      return;
    }
    if (!response.ok) throw new Error();
    const data = await response.json();
    if (controller === currentRequest) showScores(data, metric, legacy, resumed);
  } catch {
    if (controller === currentRequest) {
      message.textContent = 'Le classement est indisponible. Réessaie dans un instant.';
    }
  } finally {
    clearTimeout(timeout);
    if (controller === currentRequest) refresh.disabled = false;
  }
}

filters.addEventListener('change', () => {
  table.replaceChildren();
  scope.textContent = '';
  updated.textContent = '';
  loadScores();
});
refresh.addEventListener('click', loadScores);
loadScores();
