# Accueil en vue conducteur

Depuis la racine du projet, avec Blender 5.1 et Godot 4.8, lancer les commandes suivantes pour reconstruire les deux ressources et conserver les scènes de travail.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/cockpit/build.py -- build/Cockpit.blend
blender -b --factory-startup --python-exit-code 1 -P tools/cockpit/horizon.py -- build/Massif.blend
godot --headless --import
sh tests/run_headless.sh cockpit visor profile_switch coach_camera
```

Le script `build.py` produit `assets/cockpit.glb` à partir des contours de `icons.svg` et de [Quicksand](https://github.com/google/fonts/tree/main/ofl/quicksand) à la graisse 700. La police et sa licence sont dans `assets/fonts/` et `credits/`. Les lettres sont des faces en relief, les touches sont biseautées et les parties fixes partagent leurs couleurs de sommet. Le modèle complet compte 21 090 triangles, variantes et fiches repliées comprises. Le massif de 360 triangles est dans `assets/cockpit-horizon.glb`.

Le repère de dessin fait 1 670 × 940 unités. Le modèle conserve les pivots des pièces mobiles et les UV du verre. Le script `ui/cockpit/cockpit.gd` retrouve ces pièces par nom, cale les zones de clic sur leur projection orthographique et désactive la vue quand on quitte l’accueil. Les contrôles natifs transmettent toujours les actions au menu. La caméra en perspective de `view/coach_camera.gd` suit la route derrière le pare-brise transparent.

Pour modifier les dimensions d’une touche, ajuster également son rectangle dans `arrange` ou `_key_rows`. Les coordonnées du regard de chaque avatar figurent dans `ui/cockpit/reflection.gd`. Les textes des fiches, les boutons de pagination et les statistiques sont gérés par `ui/cockpit/visor.gd`.
