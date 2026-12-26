# Hangar des bus

Depuis la racine du projet, avec Blender 5.1 et Godot 4.8, reconstruire le décor et vérifier l’intégration avec ces commandes.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/hangar/build.py
godot --headless --import
sh tests/run_headless.sh scene_smoke gamepad fleet cabinet_options
```

Le script produit `assets/hangar.glb` pour le jeu et `build/hangar/Hangar.blend` pour inspecter les objets, le cadrage et les quatre suspensions. `workbench.py` regroupe l’outillage et les meubles par matériau. Les coordonnées Blender sont en mètres, avec Z vers le haut et le mur du fond en Y positif. À l’export, un point (x, y, z) devient (x, z, −y) dans Godot.

Le GLB contient le tableau `Board` et les pièces d’une seule clé. Dans `view/hangar/hangar.gd`, chaque crochet reçoit un exemplaire avec une coque teintée, une silhouette de bus ou un cadenas. Après un changement de format, `ui/hangar/key_board.gd` projette les crochets et les extrémités de la plaque avec la caméra du hangar. La lumière des verrières, les faisceaux, les ombres et les poussières sont calculés dans Godot.

L’allée devant la fosse doit rester libre pour les manœuvres. Dans `view/hangar/maneuver.gd`, les deux trajectoires se mesurent depuis la position garée, le long du trajet de l’essieu arrière. À la sortie, la distance augmente. À l’entrée, elle diminue jusqu’à zéro. Chaque roue tourne selon la distance parcourue par son moyeu et le braquage des roues avant dépend de l’empattement. Si l’orientation de la fosse change dans Blender, mettre à jour `PARK` et vérifier le dégagement de La Mue dans les deux sens.

Les bus utilisent les pièces de la flotte. Pour les jantes et les illustrations de L’Alpin, voir [le guide de reconstruction des variantes](../alpin/README.md).
