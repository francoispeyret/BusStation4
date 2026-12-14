# Bus Station 4

Conduite arcade en 3D avec **19 bus** et **9 biomes**. Jouez en solo ou en **coop à deux** (local ou LAN).

[**Télécharger**](https://github.com/francoispeyret/BusStation4/releases) (Windows, macOS, Linux) · [Bande-annonce (30 s)](docs/media/bande-annonce.mp4)

[![Voir la bande-annonce de Bus Station 4](docs/media/affiche.jpg)](docs/media/bande-annonce.mp4)

## Les géants de la ligne

Au tour 5, vous croisez le Bélier des Collines. Au tour 15, le Chat du Village tend la patte vers l’horloge depuis les toits. Au tour 25, le Cerf de la Forêt se penche vers la route, une forêt miniature sur ses bois. Au tour 35, la Tortue de la Mésa soulève une patte au-dessus du lac, ses pitons de grès et ses cactus sur le dos. Au tour 45, le Fennec du Désert dort enroulé autour d’une oasis, le museau posé sur sa queue. Le cycle reprend avec le Bélier au tour 55, à raison d’une rencontre tous les dix tours. À mi-parcours, la caméra recule pour vous laisser contempler le géant pendant que vous conduisez.

Dans **Crédits → 🗿**, choisissez **Le Bélier · Collines**, **Le Chat · Village**, **Le Cerf · Forêt**, **La Tortue · Mésa** ou **Le Fennec · Désert**. Ce test démarre 225 m avant le géant et ne modifie ni le classement ni les récompenses.

Pour ajouter une rencontre, déclarez son identifiant, son nom, son biome, son côté (−1 à gauche, +1 à droite) et l’heure de départ du test dans [le catalogue](arcade/giants.gd). Associez cet identifiant à son [décor](view/giants/scenery.gd) en suivant [l’exemple du pâturage](view/giants/ram_meadow.gd). Chaque décor définit la longueur de son approche et de sa sortie, le relief, les éléments de bord de route et son modèle animé. Le jeu parcourt le catalogue dans l’ordre et en déduit la liste des crédits.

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

Au premier lancement et après réinitialisation, J1 accélère avec la touche située au-dessus de S. Le jeu détecte la disposition active du clavier pour afficher **Z** sur AZERTY ou **W** sur QWERTY.

Un appui sur une touche de **drift** fait changer le bus d’une voie pour esquiver un obstacle.

Pour modifier une commande, ouvrez **Réglages → Clavier**, sélectionnez la touche à remplacer et appuyez sur la nouvelle touche. **Échap** annule la saisie. Le jeu refuse les touches déjà attribuées et réserve **P** et **Échap** à la pause en course. Vos choix sont enregistrés sur cet appareil. Pour retrouver les touches par défaut, réinitialisez le clavier dans le même onglet.

## Technique

**Godot Standard 4.7.2** · **GDScript** · **GL Compatibility**

Ouvrez [project.godot](project.godot) dans Godot et appuyez sur **F5**.

[Guide de développement](AGENTS.md) · [Simulation](arcade/run.gd) · [Exports](export_presets.cfg) · [GitHub Actions](.github/workflows/release.yml) · [Crédits](credits/)
