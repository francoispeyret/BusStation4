# Classement mondial solo de Bus Station 4

Un seul Worker **bs4-classement** héberge la [page publique](public/index.html) et l’[API du jeu](src/worker.mjs). Le Worker accède à une base D1 du même nom par la liaison `DB`. Le jeu n’embarque aucune clé Cloudflare. Un compte [Cloudflare](https://dash.cloudflare.com/) avec Workers Free et un sous-domaine [workers.dev](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/) suffit pour démarrer. Aucune configuration de Pages ni achat de domaine à prévoir.

## Mise en ligne sur Mac

1. Crée un compte Cloudflare si nécessaire et valide ton adresse électronique. Garde **Workers Free**. Ferme l’éditeur Godot pour éviter qu’il écrase le réglage pendant le déploiement.
2. Double-clique sur [installer.command](installer.command) dans le Finder. Il utilise Node.js 22.19 ou plus récent et npm. Il installe la version de Wrangler verrouillée dans ce dossier si nécessaire.
3. Si Wrangler le demande, connecte-toi dans le navigateur, autorise l’accès au compte, aux Workers et à D1 puis reviens au Terminal. La première connexion sur Mac utilise le trousseau. [Connexion OAuth de Wrangler](https://developers.cloudflare.com/workers/wrangler/commands/general/#login).
4. Vérifie le compte et les noms indiqués. Tape **oui** et valide. L’installation crée ou réutilise la base, applique les migrations manquantes et crée ou remplace le Worker **bs4-classement**. Si Cloudflare le demande, choisis un sous-domaine libre pour le compte. Si plusieurs comptes sont proposés, relance depuis ce dossier avec `CLOUDFLARE_ACCOUNT_ID=identifiant npm run setup` en remplaçant `identifiant` par celui du compte choisi.
5. Ouvre l’adresse affichée à la fin. La page affiche les records de la version live dès la fin de la propagation. Rouvre [le projet de cette branche](../project.godot) dans Godot et lance le jeu avec **F5**. Dans **Classement**, vérifie que **Publier mes prochains scores solo** est coché. Lance une course, termine-la et signe le résultat. Vérifie **Mondial solo**, puis **Actualiser** sur le site.

Le script de déploiement renseigne `leaderboard/url` dans [project.godot](../project.godot) avec l’URL HTTPS publique. **Pour les joueurs**, inclure cette modification dans la prochaine compilation distribuée. Un exécutable déjà construit garde son ancienne configuration. On peut le tester sans recompilation en définissant la variable d’environnement `BS4_LEADERBOARD_URL` au lancement avec l’origine HTTPS, sans chemin. Une adresse vide laisse le jeu en mode local.

Conserver `wrangler.remote.json` sur ce Mac. Ce fichier ignoré par Git contient les identifiants du compte et de la base. Seule l’URL du Worker est nécessaire à la distribution du jeu. Ne communiquer ni clé API, ni jeton de connexion, ni fichier de profil des joueurs.

## Classements et versions

Le site propose un top 100 par statistique. **Score** départage les égalités par la distance. **Distance** retient le plus grand nombre de mètres conduits en une course et **Difficulté** le pourcentage maximal atteint. **Speedrun all boss** retient le temps le plus court pour vaincre les huit boss différents, Michu compris, dans une même course. Si deux records restent à égalité, le premier établi l’emporte.

Chaque statistique propose quatre tableaux. Le jeu enregistre automatiquement des checkpoints. Une course reste **sans reprise** tant que le joueur continue sans en charger un. Dès la première reprise, le résultat de cette tentative relève du classement **avec reprise**, y compris après plusieurs chargements.

| Course | Version live | Legacy, toutes versions |
|---|---|---|
| Sans reprise | `GET /v1/scores` | `GET /v1/scores?legacy=1` |
| Avec reprise | `GET /v1/scores?resumed=1` | `GET /v1/scores?legacy=1&resumed=1` |

Chaque profil peut figurer une fois par tableau. Les initiales, le bus et la version correspondent à la course qui a établi le record de cet onglet. **Legacy** compare toutes les versions, live comprise, et conserve le meilleur record du profil pour le type de course choisi.

Le paramètre `metric` accepte `score`, `distance`, `difficulty` et `speedrun`. Les filtres `resumed` et `legacy` acceptent chacun `0` (par défaut) ou `1`. Pour consulter une version précise, utiliser `version` sans `legacy=1`. La réponse contient la version sélectionnée (la version live en Legacy) et la liste `scores`. Si `resumed=1`, le champ `resumed` vaut `true` à la racine pour confirmer la prise en compte du filtre. Chaque ligne indique sa propre version. Une donnée absente vaut `null` et ne participe pas au classement correspondant.

## Maintenance

Le site et le jeu suivent automatiquement la [dernière version stable publique](https://github.com/francoispeyret/BusStation4/releases/latest). Toutes les deux minutes, la tâche planifiée du Worker interroge l’API GitHub sans jeton et conserve dans D1 le numéro du dernier tag stable `vMAJEUR.MINEUR.CORRECTIF`. Si l’API répond 403, 429 ou 5xx, le Worker lit la redirection du lien public de la dernière release. Il accepte uniquement un tag stable de ce dépôt, sans suivre la redirection. La consultation des classements ne déclenche aucun appel à GitHub. Les versions déclarées par les joueurs n’interviennent jamais dans ce choix.

La migration [0003_live_release.sql](migrations/0003_live_release.sql) ajoute la table `live_release`. En cas de panne, de réponse invalide ou de version plus ancienne, le Worker garde la dernière version connue. La version du projet au déploiement (`LIVE_VERSION`) sert de repli et de minimum. Déployer le Worker depuis une version déjà publiée pour éviter d’afficher un classement en avance.

Après la publication des archives, le [workflow de release](../.github/workflows/release.yml) compare la dernière release stable à `GET /v1/scores` pendant cinq minutes au maximum. Le job `check-leaderboard` utilise le jeton GitHub en lecture seule et ne demande aucun secret Cloudflare. S’il échoue, les archives restent publiées. Vérifier les événements planifiés de **bs4-classement**, la variable `SYNC_RELEASES=true` et la ligne `SELECT * FROM live_release;` dans D1, puis relancer le job. Le Worker continue ses tentatives indépendamment du workflow.

Pour mettre à jour le code du Worker ou la page web, relancer l’installateur. Les scores restent dans la même base. La commande équivalente depuis ce dossier, une fois connecté avec Wrangler, est `npm run setup`. La configuration [wrangler.json](wrangler.json) utilise un identifiant fictif pour les essais locaux. Le script génère la configuration distante avant d’appliquer les [migrations D1](https://developers.cloudflare.com/d1/reference/migrations/).

La migration [0002_rankings.sql](migrations/0002_rankings.sql) conserve les records existants et leurs identifiants de modération. Pour chaque profil, seule la distance de l’ancien meilleur score était disponible. Elle sert de premier record de distance. Les anciennes parties ne fournissent ni difficulté maximale ni chrono de victoire.

La migration [0004_checkpoints.sql](migrations/0004_checkpoints.sql) affecte tous les anciens records et les tickets en cours aux courses sans reprise. Elle conserve les identifiants et les masquages. Elle ajoute le temps déjà validé aux tickets et la table `checkpoints`. Déployer la migration et le Worker ensemble avant de distribuer les versions du jeu qui proposent la reprise en ligne.

Dans **Cloudflare → Stockage et bases de données → D1 → bs4-classement → Console**, cette requête permet de repérer un record par son identifiant interne, même quand deux pilotes ont les mêmes initiales.

```sql
SELECT id, name, metric, resumed, score, distance, difficulty, speedrun, coach, duration, version, hidden,
       datetime(posted_at / 1000, 'unixepoch') AS date_utc
FROM scores WHERE metric = 'score' AND resumed = 0
ORDER BY priority DESC, tiebreak DESC, posted_at, id LIMIT 100;
```

Pour consulter un autre tableau, remplacer `score` dans le filtre `metric` et utiliser `resumed = 1` pour les reprises. Pour masquer le profil dans tous les classements et toutes les versions, remplacer `123` par son identifiant dans `UPDATE scores SET hidden = 1 WHERE id = 123;`. Les futures améliorations de ce profil restent bloquées. Remettre `hidden = 0` sur chaque ligne masquée de ce profil pour restaurer ses records. Aucun point d’accès public ne permet de modérer le tableau.

### Participation et limites

- Le partage est coché par défaut. Chaque profil peut le désactiver et le jeu conserve ce choix. Une course solo guidée reste locale, même si le partage est coché. Le jeu ne demande aucun ticket pour cette course et ne transmet aucun résultat à la signature. En consultation seule, la page et le jeu demandent uniquement le top 100. Les scores ne sont jamais récupérés dans les fichiers du top local pour être publiés.
- Au premier départ partagé du profil, le jeu crée un identifiant aléatoire dans `world-player.json` dans le dossier du joueur (`user://`, `user://profile-2/` ou `user://profile-3/`). Chaque nouvelle course solo partagée transmet cet identifiant, le bus et la version par HTTPS. Le serveur date le départ et retourne un ticket à usage unique, conservé en mémoire. Les tickets expirent après 24 h, pauses comprises. La tâche planifiée purge les tickets expirés à chaque passage.
- À chaque checkpoint partagé, `POST /v1/checkpoints` reçoit le ticket `token`, une clé aléatoire `checkpoint` de 64 caractères hexadécimaux minuscules et le temps de jeu total `duration` en secondes arrondi au supérieur. Le Worker vérifie le temps écoulé et mémorise le dernier checkpoint validé du profil sans consommer son ticket de score. Le fichier de sauvegarde reste sur l’ordinateur du joueur.
- Pour reprendre en ligne, `POST /v1/runs` reçoit la clé `checkpoint` en plus de `player`, `coach` et `version`. Les quatre doivent correspondre au checkpoint enregistré. La réponse fournit un nouveau ticket de 24 h associé au temps de jeu déjà validé. Ce checkpoint reste utilisable après expiration du ticket initial et pour plusieurs essais, jusqu’au prochain checkpoint enregistré. Chaque essai dispose de son propre ticket à usage unique. La durée cumulée de jeu peut dépasser 24 h.
- À la signature, le jeu transmet le ticket, les trois lettres, le score, les mètres, la durée de course en secondes, la difficulté maximale et le chrono en millisecondes (ou `null` si tous les boss n’ont pas été vaincus). D1 conserve uniquement les empreintes des identifiants et des tickets. L’API publique renvoie les trois lettres, le bus, la version et les quatre statistiques de la course retenue. Les anciens clients peuvent encore publier leurs points et leur distance. Le profil 01 conserve l’identifiant des versions précédentes. Chaque autre profil dispose de son propre identifiant et choisit séparément de partager ses résultats.
- Le serveur vérifie notamment la durée, la vitesse moyenne et un plafond de points adapté aux combos. Enregistrer un résultat et consommer son ticket forment une seule transaction. Le ticket détermine le classement, sans choix du joueur à la signature. La reprise d’une ancienne sauvegarde ou d’un checkpoint sans validation en ligne, la coop et les tests restent locaux. Une panne réseau laisse le classement local disponible. Le jeu ne remet pas les envois échoués en file d’attente.
- La [limitation de fréquence](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/) vise 24 appels par minute par adresse IP, méthode et chemin, par site Cloudflare. Elle est approximative et plusieurs joueurs peuvent partager une IP. L’application n’enregistre aucune adresse IP dans D1. Un client modifié peut encore déclarer un score plausible ou recréer un profil. Les records ne sont pas certifiés par relecture des commandes.
- Surveiller les requêtes [Workers](https://developers.cloudflare.com/workers/platform/pricing/) et les lignes [D1](https://developers.cloudflare.com/d1/platform/pricing/) dans le tableau de bord. Sur l’offre gratuite, les plafonds journaliers sont de 100 000 requêtes Worker, 5 millions de lignes lues et 100 000 lignes écrites. Chaque partie peut écrire plusieurs lignes, index compris. La base est limitée à [500 Mo](https://developers.cloudflare.com/d1/platform/limits/). Un quota journalier épuisé peut suspendre le service jusqu’à minuit UTC.

## Vérification hors production

Dans ce dossier, installer les dépendances, lancer les tests puis démarrer le service local.

```sh
npm ci --ignore-scripts
npm test
npx wrangler d1 migrations apply DB --local
npm run dev
```

Ouvrir [la page locale](http://127.0.0.1:8787). En local, `npm run dev` utilise `config/version` de [project.godot](../project.godot) et la synchronisation GitHub reste désactivée. Les tests simulent les réponses de GitHub. Miniflare exécute la tâche planifiée, les migrations et une publication avec et sans reprise dans le moteur du Worker avec la date de compatibilité de Wrangler et une base D1 temporaire. Dans un deuxième terminal à la racine Godot, lancer les tests du jeu. Seul le dernier appelle le Worker local et inscrit un résultat de test dans D1 locale.

```sh
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
"$GODOT_BIN" --headless --import
"$GODOT_BIN" --headless --script res://tests/cabinet_options.gd
"$GODOT_BIN" --headless --script res://tests/world_scores.gd
"$GODOT_BIN" --headless --script res://tests/world_scores.gd -- --local-worker
```

Pour piloter sur l’émulateur, lancer `BS4_LEADERBOARD_URL=http://127.0.0.1:8787 "$GODOT_BIN" --path .` depuis la racine. Seul l’éditeur autorise cette adresse HTTP. Le dossier `leaderboard/` est exclu des ressources du jeu par `.gdignore`.
