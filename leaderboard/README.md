# Classement mondial solo de Bus Station 4

Un seul Worker **bs4-classement** héberge la [page publique](public/index.html) et l’[API du jeu](src/worker.mjs). Le Worker accède à une base D1 du même nom par la liaison `DB`. Le jeu n’embarque aucune clé Cloudflare. Un compte [Cloudflare](https://dash.cloudflare.com/) avec Workers Free et un sous-domaine [workers.dev](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/) suffit pour démarrer. Aucune configuration de Pages ni achat de domaine à prévoir.

## Mise en ligne sur Mac

1. Crée un compte Cloudflare si nécessaire et valide ton adresse électronique. Garde **Workers Free**. Ferme l’éditeur Godot pour éviter qu’il écrase le réglage pendant le déploiement.
2. Double-clique sur [installer.command](installer.command) dans le Finder. Il utilise Node.js 22.19 ou plus récent et npm. Il installe la version de Wrangler verrouillée dans ce dossier si nécessaire.
3. Si Wrangler le demande, connecte-toi dans le navigateur, autorise l’accès au compte, aux Workers et à D1 puis reviens au Terminal. La première connexion sur Mac utilise le trousseau. [Connexion OAuth de Wrangler](https://developers.cloudflare.com/workers/wrangler/commands/general/#login).
4. Vérifie le compte et les noms indiqués. Tape **oui** et valide. L’installation crée ou réutilise la base, applique les migrations manquantes et crée ou remplace le Worker **bs4-classement**. Si Cloudflare le demande, choisis un sous-domaine libre pour le compte. Si plusieurs comptes sont proposés, relance depuis ce dossier avec `CLOUDFLARE_ACCOUNT_ID=identifiant npm run setup` en remplaçant `identifiant` par celui du compte choisi.
5. Ouvre l’adresse affichée à la fin. La page affiche le classement vide dès que le déploiement est propagé. Rouvre [le projet de cette branche](../project.godot) dans Godot et lance le jeu avec **F5**. Dans **Classement**, active **Publier mes prochains scores solo**. Lance une course, termine-la et signe le résultat. Vérifie **Mondial solo**, puis **Actualiser** sur le site.

Le script de déploiement renseigne `leaderboard/url` dans [project.godot](../project.godot) avec l’URL HTTPS publique. **Pour les joueurs**, inclure cette modification dans la prochaine compilation distribuée. Un exécutable déjà construit garde son ancienne configuration. On peut le tester sans recompilation en définissant la variable d’environnement `BS4_LEADERBOARD_URL` au lancement avec l’origine HTTPS, sans chemin. Une adresse vide laisse le jeu en mode local.

Conserver `wrangler.remote.json` sur ce Mac. Ce fichier ignoré par Git contient les identifiants du compte et de la base. Seule l’URL du Worker est nécessaire à la distribution du jeu. Ne communiquer ni clé API, ni jeton de connexion, ni fichier de profil des joueurs.

## Maintenance

Pour mettre à jour le Worker ou la page web, relancer l’installateur. Les scores restent dans la même base. La commande équivalente depuis ce dossier, une fois connecté avec Wrangler, est `npm run setup`. La configuration [wrangler.json](wrangler.json) utilise un identifiant fictif pour les essais locaux. Le script génère la configuration distante avant d’appliquer les [migrations D1](https://developers.cloudflare.com/d1/reference/migrations/).

Dans **Cloudflare → Stockage et bases de données → D1 → bs4-classement → Console**, cette requête permet de repérer un record par son identifiant interne, même quand deux pilotes ont les mêmes initiales.

```sql
SELECT id, name, score, distance, coach, duration, version, hidden,
       datetime(posted_at / 1000, 'unixepoch') AS date_utc
FROM scores ORDER BY score DESC, distance DESC, posted_at, id LIMIT 100;
```

Pour masquer la ligne concernée, remplacer `123` par son identifiant dans `UPDATE scores SET hidden = 1 WHERE id = 123;`. Les futures améliorations de ce profil restent bloquées. Remettre `hidden = 0` pour restaurer la ligne. Aucun point d’accès public ne permet de modérer le tableau.

### Participation et limites

- Le partage est facultatif. En consultation seule, la page et le jeu demandent uniquement le top 100. Les scores ne sont jamais récupérés dans les fichiers du top local pour être publiés.
- Au premier départ partagé du profil, le jeu crée un identifiant aléatoire dans `world-player.json` dans le dossier du joueur (`user://`, `user://profile-2/` ou `user://profile-3/`). Chaque nouvelle course solo partagée transmet cet identifiant, le bus et la version par HTTPS. Le serveur date le départ et retourne un ticket à usage unique, conservé en mémoire. Les tickets expirent après 24 h, pauses comprises. Une tâche horaire purge les tickets expirés.
- À la signature, le jeu transmet le ticket, les trois lettres, le score, les mètres et la durée. D1 conserve uniquement les empreintes des identifiants et des tickets. L’API publique expose les trois lettres, le score, la distance et le bus du meilleur résultat de chaque profil. Les égalités sont départagées par distance puis ancienneté. Le profil 01 conserve l’identifiant des versions précédentes. Chaque autre profil dispose de son propre identifiant et choisit séparément de partager ses résultats.
- Le serveur vérifie notamment la durée, la vitesse moyenne et un plafond de points adapté aux combos. Enregistrer un résultat et consommer son ticket forment une seule transaction. Les sauvegardes rechargées, la coop et les tests restent locaux. Une panne réseau laisse le classement local disponible. Le jeu ne remet pas les envois échoués en file d’attente.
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

Ouvrir [la page locale](http://127.0.0.1:8787). Dans un deuxième terminal à la racine Godot, lancer les tests du jeu. Seul le dernier appelle le Worker local et inscrit un résultat de test dans D1 locale.

```sh
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
"$GODOT_BIN" --headless --import
"$GODOT_BIN" --headless --script res://tests/cabinet_options.gd
"$GODOT_BIN" --headless --script res://tests/world_scores.gd
"$GODOT_BIN" --headless --script res://tests/world_scores.gd -- --local-worker
```

Pour piloter sur l’émulateur, lancer `BS4_LEADERBOARD_URL=http://127.0.0.1:8787 "$GODOT_BIN" --path .` depuis la racine. Seul l’éditeur autorise cette adresse HTTP. Le dossier `leaderboard/` est exclu des ressources du jeu par `.gdignore`.
