# Accueil en vue conducteur

Depuis la racine du projet, avec Blender 5.1 et Godot 4.8, lancer les commandes suivantes pour reconstruire les deux ressources et conserver les scènes de travail.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/cockpit/build.py -- build/Cockpit.blend
blender -b --factory-startup --python-exit-code 1 -P tools/cockpit/horizon.py -- build/Massif.blend
godot --headless --import
sh tests/run_headless.sh cockpit visor profile_switch coach_camera
godot --rendering-method forward_plus --script res://tests/cockpit.gd
godot --rendering-method gl_compatibility --script res://tests/cockpit.gd
```

Le script `build.py` produit `assets/cockpit.glb` à partir des contours de `icons.svg` et de [Quicksand](https://github.com/google/fonts/tree/main/ofl/quicksand) à la graisse 700. La police et sa licence sont dans `assets/fonts/` et `credits/`. Les lettres sont des faces en relief, les touches sont biseautées et les parties fixes partagent leurs couleurs de sommet. Le modèle complet compte 20 806 triangles, variantes et fiches repliées comprises. Le massif de 360 triangles est dans `assets/cockpit-horizon.glb`.

Le repère de dessin fait 1 670 × 940 unités. Les UV de chaque pièce reprennent ce repère, sauf ceux du rétroviseur qui cadrent le portrait. Les pivots permettent de déplacer chaque pièce indépendamment. Le script `ui/cockpit/cockpit.gd` retrouve ces pièces par nom, cale les zones de clic sur leur projection orthographique et désactive la vue à la fin du trajet ou au départ en course. Les contrôles natifs transmettent toujours les actions au menu. La caméra en perspective de `view/coach_camera.gd` suit la route derrière le pare-brise transparent.

Pour modifier les dimensions d’une touche, ajuster également son rectangle dans `arrange` ou `_key_rows`. Les coordonnées du regard de chaque avatar figurent dans `ui/cockpit/reflection.gd`. Les textes des fiches, les boutons de pagination et les statistiques sont gérés par `ui/cockpit/visor.gd`.

## Éclairage et transitions

`ui/cockpit/lighting.gd` reprend l’exposition de la route et exprime la direction du soleil dans le repère du conducteur. La cabine échantillonne la couverture des nuages au siège avec la même projection que le décor. Les ombres de proximité sur le tableau de bord sont calculées dans `enamel.gdshader`. En cas de déplacement du volant dans Blender, actualiser aussi le centre et le rayon de son ombre. Le pare-brise ajoute deux triangles dans Godot et garde le centre du champ dégagé.

`StationTravel` pilote le défilement latéral du monde et le recul apparent des bords de la cabine avec la même horloge. Les commandes de bord restent inactives pendant le trajet. Le bandeau redevient accessible une fois le pare-soleil dégagé. Les six trajets, le demi-tour et le changement de cible passent dans le test sans fenêtre. En fenêtre, le même test compare la luminance de la touche Réglages et du portrait au soleil, sous les nuages et la nuit.
