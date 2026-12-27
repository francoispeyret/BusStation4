# Hangar des bus

Depuis la racine du projet, avec Blender 5.1 et Godot 4.8, reconstruire le décor et vérifier l’intégration avec ces commandes.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/hangar/build.py
godot --headless --import
sh tests/run_headless.sh scene_smoke gamepad fleet cabinet_options
```

Le script produit `assets/hangar.glb` pour le décor, `assets/pendant.glb` pour la lampe commune aux deux bâtiments et `build/hangar/Hangar.blend` pour inspecter les objets, le cadrage et les quatre suspensions. `workbench.py` regroupe l’outillage et les meubles par matériau. Les coordonnées Blender sont en mètres, avec Z vers le haut et le mur du fond en Y positif. À l’export, un point (x, y, z) devient (x, z, −y) dans Godot.

Le GLB contient le tableau `Board` et les pièces d’une seule clé. Dans `view/hangar/hangar.gd`, chaque crochet reçoit un exemplaire avec une coque teintée, une silhouette de bus ou un cadenas. Après un changement de format, `ui/hangar/key_board.gd` projette les crochets et les extrémités de la plaque avec la caméra du hangar. La lumière des verrières, les faisceaux, les ombres et les poussières sont calculés dans Godot.

Dans `turntable.py`, les rails sont découpés à la limite du tablier mobile `Turntable`. Leur prolongement et la couronne dentée appartiennent au socle fixe `Pit`. Le pivot est à (0,72 m, 0, 0) et le dessus des rails à 52 mm. Dans Godot, la rotation du bus se fait autour de ce même axe. Le retour par le chemin le plus court et la manœuvre se partagent les 1,5 seconde du changement de clé.

Dans le jeu, `view/hangar/stations.gd` remplace l’ancien établi et la servante du GLB par des maillages construits à l’ouverture du hangar. `cabinet.gd`, `posters.gd` et `paint_cans.gd` utilisent les mêmes primitives que le garage. Les tours de papier suivent une spirale continue. `THICKNESS` règle la tranche et `TURNS` le nombre de tours. Le meuble et le pot forment une seule zone de sélection. Le mur et les pots de peinture ont chacun la leur. Les pneus proviennent de `view/garage/wheels.gd`.

Le masque de `ui/hangar/station_outline.gd` partage le shader du garage. Les copies blanches dessinent le contour, les noires masquent les pièces cachées et le bus en vert protège le premier plan devant le tableau. La grille du dossier reprend les groupes de `Rules.AIRSTYLE_REWARDS`. Pour ajouter une fiche, compléter `ui/hangar/power_catalogue.gd` et vérifier son illustration dans `ui/pickup_popup.gd`.

Les lampes partagent le modèle `pendant.glb`. Dans `view/pendants.gd`, chaque câble est simulé en six tronçons avec un ancrage fixe au plafond. La zone cliquable, le faisceau et les ombres suivent l’abat-jour.

L’allée devant la fosse doit rester libre pour les manœuvres. Dans `view/hangar/maneuver.gd`, les deux trajectoires se mesurent depuis la position garée, le long du trajet de l’essieu arrière. À la sortie, la distance augmente. À l’entrée, elle diminue jusqu’à zéro. Chaque roue tourne selon la distance parcourue par son moyeu et le braquage des roues avant dépend de l’empattement. Si l’orientation de la fosse change dans Blender, mettre à jour `PARK` et vérifier le dégagement de La Mue dans les deux sens.

Les bus utilisent les pièces de la flotte. Pour les jantes et les illustrations de L’Alpin, voir [le guide de reconstruction des variantes](../alpin/README.md).
