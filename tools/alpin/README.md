# L’Alpin dans le hangar

Depuis la racine du projet, avec Blender 5.1 et Godot 4.8, relancer ces commandes pour reconstruire les pièces et leurs deux planches de miniatures.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/alpin/build.py
godot --headless --script res://tools/alpin/bake.gd
godot --headless --import
sh tests/run_headless.sh fleet
```

Le script Blender conserve une scène de travail dans `build/alpin/Alpin.blend`. La première case des deux planches reprend la roue et les montagnes du modèle de la flotte. Les neuf nouvelles roues utilisent un profil de révolution et des reliefs sur la jante. Les neuf nouveaux autocollants sont des découpes de couleur superposées entre les passages de roue. Cycles rend les miniatures de face sur fond transparent.

Le GLB intermédiaire `build/alpin/parts.glb` contient les pièces droites à leur pivot d’assemblage. Le convertisseur les fait pivoter de 180° pour le côté gauche et sépare les garnitures, les tôles et les montagnes de la caisse d’origine. Le jeu charge `view/styles/alpin.res`. Le rayon des pneus reste de 46 cm pour conserver l’appui sur la chaussée.

Dans `view/coach_paints.gd`, chaque teinte associe une couleur à une finition qui règle la rugosité, la part métallique et les reflets. L’ordre des trois catalogues détermine les indices enregistrés dans le profil. Ajouter les nouveautés à leur fin et mettre à jour `CabinetStore.STYLE_COUNTS` en cas d’extension.

Les autres bus disposent de [leur propre générateur](../fleet/README.md). Les 19 bibliothèques utilisent le même assemblage dans `view/coach_style.gd`.
