const names = new Map([
  ['alpin', 'L’Alpin'], ['lagon', 'Combi Lagon'], ['ecolier', 'L’Écolier'],
  ['nocturne', 'Nuit Express'], ['imperiale', 'L’Impériale'], ['belvedere', 'Le Belvédère'],
  ['lilas', 'Tramway des Lilas'], ['bivouac', 'Le Bivouac'], ['solaire', 'Navette Solaire'],
  ['mistral', 'Le Mistral'], ['bloc', 'Le Bloc'], ['mue', 'La Mue'],
  ['dragon', 'Dragon'], ['licorne', 'Licorne'], ['neon', 'Néon Disco'],
  ['dragster', 'Dragster'], ['militaire', 'Bus militaire'], ['crs', 'Bus CRS'], ['pompier', 'Bus pompier'],
]);
const number = new Intl.NumberFormat('fr-FR');
const clock = new Intl.DateTimeFormat('fr-FR', {hour: '2-digit', minute: '2-digit'});
const table = document.querySelector('#scores');
const refresh = document.querySelector('#refresh');
const message = document.querySelector('#message');
const empty = document.querySelector('#empty');
const updated = document.querySelector('#updated');

function showScores(scores) {
  if (!Array.isArray(scores) || scores.length > 100) throw new Error();
  const rows = document.createDocumentFragment();
  for (const [index, {name, coach, score, distance}] of scores.entries()) {
    if (typeof name !== 'string' || !/^[A-Z]{3}$/.test(name) || typeof coach !== 'string'
        || !Number.isSafeInteger(score) || score < 0
        || !Number.isSafeInteger(distance) || distance < 0) throw new Error();
    const row = document.createElement('tr');
    const cell = (className, value) => {
      const td = row.insertCell();
      td.className = className;
      td.textContent = value;
    };
    cell('rank', String(index + 1).padStart(2, '0'));
    cell('name', name);
    cell('coach', names.get(coach) ?? '—');
    cell('distance', number.format(distance) + ' m');
    cell('score', number.format(score));
    rows.append(row);
  }
  table.replaceChildren(rows);
  empty.hidden = scores.length > 0;
  message.textContent = scores.length ? '' : 'La première place est libre.';
  updated.textContent = 'Mis à jour à ' + clock.format(new Date());
}

async function loadScores() {
  refresh.disabled = true;
  empty.hidden = true;
  message.textContent = 'Chargement du classement…';
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 10000);
  try {
    const response = await fetch('/v1/scores', {
      mode: 'same-origin', credentials: 'omit', cache: 'no-store', signal: controller.signal,
    });
    if (response.status === 429) {
      message.textContent = 'Trop de demandes. Réessaie dans une minute.';
      return;
    }
    if (!response.ok) throw new Error();
    showScores((await response.json()).scores);
  } catch {
    message.textContent = 'Le classement est indisponible. Réessaie dans un instant.';
  } finally {
    clearTimeout(timeout);
    refresh.disabled = false;
  }
}

refresh.addEventListener('click', loadScores);
loadScores();
