# Bus Station 4 · Démo Steam

Au volant d’un bus, traversez six paysages et affrontez trois boss en neuf tours. Jouez en solo, à deux sur le même écran ou en réseau local avec deux exemplaires de la démo.

## Premier départ

Au premier lancement, le billet de bienvenue présente les commandes du clavier ou de la manette. Choisissez **Prendre le volant** pour démarrer aussitôt ou **Menu** pour choisir un autre bus et jouer à deux. Aux lancements suivants, vous arrivez directement au tableau de bord.

Le **Guidage** suit les virages et vous laisse changer de voie. Il est actif par défaut sur une installation neuve. Changez ce réglage sur le billet ou à gauche du volant. En coop, chaque pilote choisit son guidage dans le catalogue.

- Freinez à l’approche d’un arrêt pour prendre des passagers et retrouver vos trois cœurs.
- Lancez les pouvoirs dans l’ordre du toit. Un tremplin puis des figures en vol peuvent rapporter un autre pouvoir grâce à AIRSTYLE.
- Consultez le **Hangar** pour découvrir les pouvoirs et le **Garage** pour dépenser vos points de talent. Quatre bus sont prêts au départ et deux autres se gagnent en course.
- En haut de l’écran, le drapeau à damier indique le tour, le kilométrage apparaît au centre et le bras indique la difficulté. Chaque point doré sous le numéro du tour représente une victoire. Au tour 8, prenez à droite au péage pour viser les **100 %** en finale.

Le cadran indique votre vitesse. Les trois cœurs se vident par quarts et l’icône bleue signale un bouclier ou un pare-choc. En solo, le score, le combo et les bonus apparaissent en bas à droite. En coop, chaque pilote retrouve ses points et ses vies de son côté du cadran commun.

## Après le neuvième tour

Une fois les trois boss battus, choisissez **Continuer à l’infini** ou **Voir le bilan**. Si vous continuez, le symbole ∞ remplace les trois points sous le numéro du tour. Le lien vers Steam est facultatif. En réseau local, l’hôte choisit la suite pour les deux pilotes.

Sur la route infinie, les bus retrouvent leurs trois cœurs. Vous conservez le trajet, le score, le combo et le temps réalisé contre les trois boss. Les six paysages et les trois géants reviennent sans autre combat de boss. Tous les huit tours, choisissez la difficulté au péage, de 10 à 100 %. Vous pouvez sauvegarder depuis la pause ou terminer la course pour signer votre score.

La démo fonctionne hors ligne, sans création de profil. Le dossier utilisateur Godot **Bus Station 4 Demo** conserve les réglages, la progression et les courses de l’ancien premier emplacement. Les autres emplacements restent sur disque. Leurs scores sont toujours visibles au classement local. En LAN, utilisez la même version de la démo des deux côtés.

<details>
<summary>Parcours et récompenses à vérifier pendant la recette</summary>

| Tour | Paysage | Rencontre |
| --- | --- | --- |
| 1 | Collines | Moutmout |
| 2 | Village | Arrêt avant la ville |
| 3 | Grande ville | Taxi de Malik |
| 4 | Neige | Lapin |
| 5 | Collines | Trafic |
| 6 | Neige | Chasse-neige |
| 7 | Désert | Fennec |
| 8 | Village | Péage |
| 9 | Mésa | Alien et choix de poursuivre |

Chaque boss a quatre points de vie. Après le taxi et le chasse-neige, le bus est réparé et reçoit une fusée puis un flocon lors du premier passage. La fusée est accessible dès le départ. Le chasse-neige débloque le flocon et l’Alien débloque l’OVNI. Ce sont les trois seuls sorts rares parmi les dix-huit fiches du Hangar.

Pendant les neuf premiers tours, la difficulté part de 10 % et gagne dix points par tour. Au péage, la gauche retire dix points et la droite en ajoute dix. Une première victoire à 80 % donne l’OVNI dès la reprise. Les trois victoires dans la même course à 100 % de difficulté finale débloquent ensemble les trois ULTRA. La difficulté retenue est celle du combat contre l’Alien. Les péages suivants ne modifient plus les gains. Au retour sur la route à 100 %, Moutmout est sur le toit et les trois ULTRA peuvent être gagnés en AIRSTYLE. Au rejeu, Moutmout arrive au départ, le Lapin après le taxi et le Fennec après le chasse-neige. Les récompenses AIRSTYLE respectent le même verrou.

</details>

## Commandes au clavier

En coop sur un même clavier, J1 joue à gauche et J2 à droite. En solo ou en LAN, chaque pilote peut utiliser les deux ensembles de touches. Le pavé numérique offre une seconde touche pour chaque commande de J2.

| Action | J1 · AZERTY | J1 · QWERTY | J2 · Clavier droit | J2 · Pavé numérique |
| --- | :---: | :---: | :---: | :---: |
| Tourner à gauche | Q | A | ← | 4 |
| Tourner à droite | D | D | → | 6 |
| Ralentir | S | S | ↓ | 5 |
| Accélérer | Z | W | ↑ | 8 |
| Drift à gauche | A | Q | J | 7 |
| Drift à droite | E | E | L | 9 |
| Freiner | B | B | Entrée | Entrée |
| Lancer un sort | Espace | Espace | 0 | 0 |
| Accès direct aux pouvoirs | 1, 2, 3 | 1, 2, 3 | 7, 8, 9 | 1, 2, 3 |

Avec le talent **Accès direct**, chaque touche lance le pouvoir de l’emplacement correspondant sur le toit. Dans **Réglages → Commandes → Clavier**, les trois boutons de chaque groupe suivent l’ordre des emplacements.

Au premier lancement et après réinitialisation, J1 accélère avec la touche située au-dessus de S. Le jeu détecte la disposition active du clavier pour afficher **Z** sur AZERTY ou **W** sur QWERTY.

En carrière, un **drift** déplace le bus de 0,5 voie au départ. Chaque point investi dans **Esquive** ajoute 0,1 voie, jusqu’à une voie au rang 5. Chaque drift effectué dans les cinq dernières secondes réduit la portée du suivant de 0,1 voie, avec un minimum de 0,5 voie.

## Construire la branche demo

Cette branche suit sa propre progression à partir de [main](https://github.com/francoispeyret/BusStation4/tree/main). Intégrer les correctifs du jeu complet sur `demo` puis vérifier les limites du catalogue, les deux choix au péage et l’isolation des sauvegardes. Ne pas publier de tag de la version complète depuis cette branche.

Dans `project.godot`, renseigner `demo/full_game_app_id` avec l’identifiant numérique du **jeu complet** pour que le bouton de victoire ouvre sa fiche Steam. Avec la valeur `0`, le bouton ouvre la recherche « Bus Station 4 » dans la boutique. L’ajout à la liste de souhaits reste à l’initiative du joueur.

Avec Godot Standard 4.8 et ses modèles d’export, depuis la racine du projet, exécuter les commandes suivantes.

```sh
export GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --import
sh tests/run_headless.sh
mkdir -p build/linux build/windows build/macos
"$GODOT_BIN" --headless --export-release Linux
"$GODOT_BIN" --headless --export-release Windows
"$GODOT_BIN" --headless --export-release macOS
```

Le test `demo_flow` vérifie le premier lancement, la victoire et la reprise depuis le menu. Le test `demo_route` conduit à 60 Hz jusqu’au péage du tour 16 puis simule les franchissements jusqu’au tour 128. Le test `coop_finale` couvre les deux choix de fin de course et la synchronisation en réseau local. Les scénarios historiques du jeu complet restent disponibles sur [main](https://github.com/francoispeyret/BusStation4/tree/main/tests).

| Plateforme | Contenu à déposer | Lancement |
| --- | --- | --- |
| Windows x86-64 | `build/windows/` | `BusStation4.exe` |
| Linux x86-64 | `build/linux/` | `BusStation4.x86_64` |
| macOS universel | `build/macos/` | `BusStation4.app` |

Le workflow manuel de cette branche vérifie les trois plateformes et produit des archives de validation. Les identifiants de l’application et des dépôts, la signature de distribution et la publication Steamworks restent séparés de la construction locale.
