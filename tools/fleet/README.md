# Les ateliers des 18 autres bus

Les trois premières commandes reconstruisent les modèles et les vignettes à partir des sources Blender et des GLB de la flotte. Depuis la racine du projet, avec Blender 5.1 et Godot 4.8, utiliser les commandes suivantes.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/fleet/wheels.py
blender -b --factory-startup --python-exit-code 1 -P tools/fleet/stickers.py
godot --headless --script res://tools/fleet/bake.gd
godot --headless --import
sh tests/run_headless.sh fleet scene_smoke cabinet_options profile_switch coop_scene gamepad
```

Le jeu utilise les bibliothèques natives de `view/styles/` et les deux planches `assets/fleet-*.png`. Les fichiers de travail `Roues.blend`, `Autocollants.blend` et leurs GLB intermédiaires sont produits dans `build/fleet/`. [L’Alpin](../alpin/README.md) a ses propres sources et vignettes.

## Organisation

- `view/coach_paints.gd` contient les 19 palettes. Chaque rangée de six teintes correspond à une finition, définie par sa rugosité, sa part de métal et ses reflets.
- `wheels.py` produit les profils de pneus et les jantes en relief à partir d’une roue droite de rayon 46 cm. Le convertisseur utilise les pivots, rayons et côtés des essieux de la flotte. Il adapte séparément les deux diamètres du Dragster.
- `sticker_art.py` décrit les illustrations en aplats. `stickers.py` les transforme en maillages avec des couleurs de sommet et sépare les aplats qui se chevauchent. Chaque planche suit l’ordre de `tools/mesh_bake/fleet.json`, en omettant L’Alpin. Les deux scripts écrivent aussi les noms français des pièces dans `view/`.
- `coachwork.gd` définit les pigments de tôle et les zones à remplacer sur les flancs. Les mesures sont en mètres. Contrôler ces valeurs après une modification des GLB de série. Les portes du Belvédère et du Bloc imposent un décalage côté droit. Les illustrations de La Mue suivent la remorque.
- `bake.gd` sépare les garnitures, les tôles de série, les tôles à teinter et le décor. `view/coach_style.gd` les assemble pour la sélection en cours, conserve les vitrages et les feux du modèle et laisse chaque pièce mobile à son pivot.

Le profil conserve les indices de peinture, de roues et d’autocollants pour chaque identifiant de bus. L’indice zéro de chaque catégorie correspond à l’équipement d’origine. Garder l’ordre des variantes pour préserver les choix des joueurs. La suite `fleet` contrôle les catalogues, le montage des deux flancs et l’appui des pneus en course.
