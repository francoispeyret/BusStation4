# Bus Station 4 · Démo Steam

Au volant d’un bus, traversez six paysages et affrontez trois boss en neuf tours. Jouez en solo, à deux sur le même écran ou en réseau local avec deux exemplaires de la démo.

## Premier départ

Choisissez un profil, sélectionnez un bus au tableau de bord puis appuyez sur **Jouer**. Pour vous concentrer sur les obstacles, activez le **Guidage** à gauche du volant. Le bus suivra les virages pendant que vous changerez de voie. En coop, chaque pilote choisit son guidage dans le catalogue.

- Freinez à l’approche d’un arrêt pour prendre des passagers et retrouver vos trois cœurs.
- Lancez les pouvoirs dans l’ordre du toit. Un tremplin puis des figures en vol peuvent rapporter un autre pouvoir grâce à AIRSTYLE.
- Consultez le **Hangar** pour découvrir les pouvoirs et le **Garage** pour dépenser vos points de talent. Quatre bus sont prêts au départ et deux autres se gagnent en course.
- Suivez le compteur au-dessus de la distance. Chaque point doré représente une victoire. Au tour 8, prenez à droite au péage pour viser les **100 %** en finale.

Les données des trois profils et les classements locaux sont enregistrés dans le dossier utilisateur Godot **Bus Station 4 Demo**. La démo fonctionne hors ligne. Elle dispose de son propre protocole LAN.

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
| 9 | Mésa | Alien et fin de la démo |

Chaque boss a quatre points de vie. Après le taxi et le chasse-neige, le bus est réparé et reçoit une fusée puis un flocon lors du premier passage. La fusée est accessible dès le départ. Le chasse-neige débloque le flocon et l’Alien débloque l’OVNI. Ce sont les trois seuls sorts rares parmi les dix-huit fiches du Hangar.

La difficulté part de 10 % et gagne dix points par tour. Au péage, la gauche retire dix points et la droite en ajoute dix. Une victoire à 80 % permet de rejouer avec l’OVNI. Les trois victoires dans la même course à 100 % de difficulté finale débloquent ensemble les trois ULTRA. Au rejeu, Moutmout arrive au départ, le Lapin après le taxi et le Fennec après le chasse-neige. Les récompenses AIRSTYLE respectent le même verrou.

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

Cette branche suit sa propre progression à partir de [main](https://github.com/francoispeyret/BusStation4/tree/main). Intégrer les correctifs du jeu complet sur `demo` puis vérifier les limites du catalogue, les deux choix au péage et l’isolation des profils. Ne pas publier de tag de la version complète depuis cette branche.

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

Le test `demo_route` conduit à 60 Hz avec le guidage activé, sauvegarde après le péage, reprend la course et vérifie le rejeu. Les scénarios historiques du jeu complet restent disponibles sur [main](https://github.com/francoispeyret/BusStation4/tree/main/tests).

| Plateforme | Contenu à déposer | Lancement |
| --- | --- | --- |
| Windows x86-64 | `build/windows/` | `BusStation4.exe` |
| Linux x86-64 | `build/linux/` | `BusStation4.x86_64` |
| macOS universel | `build/macos/` | `BusStation4.app` |

Le workflow manuel de cette branche vérifie les trois plateformes et produit des archives de validation. Les identifiants de l’application et des dépôts, la signature de distribution et la publication Steamworks restent séparés de la construction locale.
