# Bus Station 4

Conduite arcade en 3D avec **19 bus** et **9 biomes**. Jouez en solo ou en **coop à deux** (local ou LAN).

[**Télécharger**](https://github.com/francoispeyret/BusStation4/releases) (Windows, macOS, Linux) · [Bande-annonce (30 s)](docs/media/bande-annonce.mp4)

[![Voir la bande-annonce de Bus Station 4](docs/media/affiche.jpg)](docs/media/bande-annonce.mp4)

## Départ express

Choisissez **Jouer en solo** ou **Jouer à deux** dès l’accueil. Les flèches de la fiche **Bus**, en bas à droite, font défiler les véhicules. Cliquez sur le nom du bus pour parcourir les 19 modèles et choisir un véhicule débloqué.

Le bouton orange **Garage**, en bas à gauche, ouvre l’atelier de nuit. Survolez les pneus, le moteur ou les sièges pour éclairer le contour du poste correspondant. Au clavier ou à la manette, utilisez les flèches gauche et droite. **Retour** ou **Échap** ramène à l’accueil en conservant le bus affiché.

Le moteur oscille au bout de ses chaînes, les lampes se balancent et l’aiguille du compresseur indique la montée en pression. L’option **Réduire les animations** immobilise l’atelier et conserve les contours au survol.

Le menu **Plus** regroupe le mode cinématique, le guide **Comment jouer**, les mises à jour, les performances et les crédits. En course, appuyez sur **P** ou **Échap**, puis sélectionnez **Commandes** pour consulter ou modifier les touches.

![L’Écolier sur la route à côté du menu de départ](docs/media/accueil-depart-express.png)

## Sauvegarder et reprendre une course

En solo, appuyez sur **P** ou **Échap**, puis choisissez **Sauvegarder la course**. Chaque sauvegarde crée une nouvelle entrée sur cet appareil. La course et les commandes restent suspendues pendant l’écriture.

À l’accueil, cliquez sur la **disquette** à droite de **Jouer en solo**. Les courses apparaissent de la plus récente à la plus ancienne, avec une capture, la date, le bus, le tour, la difficulté, le temps de jeu, le score, la distance et la graine. Choisissez une course, puis **Reprendre** quand vous êtes prêt à conduire.

## Sergeant Michu

Au bout de **20 infractions** (excès de vitesse ou panneaux STOP percutés), Sergeant Michu vous attend en Grande ville au prochain tour sans boss programmé. En coop, les infractions des deux bus s’additionnent.

Visez les portiques verts et roulez **strictement sous la limite affichée** pour lui enlever un point de vie. Après chaque coup, son bouclier le protège pendant six secondes. Profitez-en pour esquiver les jets d’eau et les panneaux STOP. Après deux coups, surveillez la zone d’explosion. Après trois, écartez-vous du bras articulé.

Pour essayer le combat directement, ouvrez **Plus → Crédits → 🛰️ → Sergeant Michu**.

## Les géants de la ligne

À partir du tour 5, vous croisez un géant tous les dix tours. À mi-parcours, la caméra recule pour vous laisser le contempler pendant que vous conduisez.

| Tour | Géant et paysage | Rencontre |
| ---: | --- | --- |
| 5 | Le Bélier · Collines | Le Bélier veille sur son pâturage. |
| 15 | Le Chat · Village | Depuis les toits, le Chat tend la patte vers l’horloge. |
| 25 | Le Cerf · Forêt | Le Cerf se penche vers la route, une forêt miniature sur ses bois. |
| 35 | La Tortue · Mésa | La Tortue soulève une patte au-dessus du lac, ses pitons de grès et ses cactus sur le dos. |
| 45 | Le Fennec · Désert | Enroulé autour d’une oasis, le Fennec dort le museau posé sur sa queue. |
| 55 | Le Bernard-l’ermite · Plage | À droite, le Bernard-l’ermite lève une pince au-dessus de l’écume. Dès le crépuscule, le phare sur sa coquille balaie le rivage. |
| 65 | La Baleine · Pont | La Baleine surgit de l’océan sur votre gauche, franchit le pont au-dessus du bus puis replonge à droite. |
| 75 | Le Papillon de nuit · Grande ville | Sur la droite, le Papillon s’accroche aux vitres d’un gratte-ciel. Ses ailes aux croissants dorés couvrent plusieurs étages. |
| 85 | Le Lapin · Neige | Assis sur le talus à droite, le Lapin tend les oreilles sous les aurores boréales. |

Le cycle reprend avec le Bélier au tour 95. Pour voir directement une rencontre, choisissez son nom dans **Plus → Crédits → 🗿**. Ce test démarre 225 m avant le géant et ne modifie ni le classement ni les récompenses.

Le faisceau du phare fait un tour en six secondes. Avec **Réduire les animations**, il reste fixe, comme le Bernard-l’ermite.

Dans **Plus → Crédits → 🗿 → La Baleine · Pont**, le bus arrive au crépuscule. Le saut suit votre progression sur 180 m et dure environ neuf secondes à 70 km/h. En turbo ou en fusée, la caméra élargit son champ si elle manque de recul. Avec les animations réduites, la Baleine reste à la surface sur la gauche et la caméra garde son cadrage de conduite.

Dans **Plus → Crédits → 🗿 → Le Papillon de nuit · Grande ville**, longez le boulevard à la tombée du jour. Le Papillon frémit des antennes, entrouvre les ailes puis les replie sans lâcher la façade. Avec **Réduire les animations**, il reste immobile et la caméra conserve la vue de conduite.

Dans **Plus → Crédits → 🗿 → Le Lapin · Neige**, le bus arrive de nuit au pied du chalet. En course, la nuit tombe progressivement à l’approche du Lapin. Les aurores éclairent ses oreilles pendant que vous conduisez. À la sortie, le paysage retrouve la lumière et la météo de l’heure en cours. Avec **Réduire les animations**, le Lapin et les aurores restent immobiles et la caméra garde son cadrage de conduite.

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

## Réglages graphiques

Dans **Réglages → Affichage**, l’**anticrénelage (MSAA)** lisse les contours des modèles. En mode **Auto**, il suit les détails graphiques. Il est désactivé au niveau Bas, réglé sur 4× en Moyen et Haut, et sur 8× en Extrême. Vous pouvez aussi fixer ce réglage indépendamment des détails.

Pour gagner en fluidité, gardez la **résolution 3D à 1×** et essayez le MSAA 2×. Si votre carte graphique le permet, comparez le rendu en résolution 2× dans le menu **Plus → Performances**.

## Technique

**Godot Standard 4.8** · **GDScript** · **Forward+** sur Windows, Linux et Mac Apple Silicon. Sur Mac Intel, le jeu démarre en **GL Compatibility**. Les options `--rendering-method gl_compatibility` et `--rendering-method forward_plus` permettent de choisir le moteur au lancement.

Ouvrez [project.godot](project.godot) dans Godot et appuyez sur **F5**.

[Guide de développement](AGENTS.md) · [Simulation](arcade/run.gd) · [Exports](export_presets.cfg) · [GitHub Actions](.github/workflows/release.yml) · [Crédits](credits/)
