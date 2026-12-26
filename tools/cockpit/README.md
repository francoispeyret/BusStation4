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

Le script `build.py` produit `assets/cockpit.glb` à partir des contours de `icons.svg` et de [Quicksand](https://github.com/google/fonts/tree/main/ofl/quicksand) à la graisse 700. La police et sa licence sont dans `assets/fonts/` et `credits/`. Les lettres sont des faces en relief, les touches sont biseautées et les parties fixes partagent leurs couleurs de sommet. Le modèle complet compte 22 426 triangles, variantes et fiches repliées comprises. Le massif de 360 triangles est dans `assets/cockpit-horizon.glb`.

Le repère de dessin fait 1 670 × 940 unités. Les UV de chaque pièce reprennent ce repère, sauf ceux du rétroviseur qui cadrent le portrait. Les pivots permettent de déplacer chaque pièce indépendamment. Le script `ui/cockpit/cockpit.gd` retrouve ces pièces par nom, cale les zones de clic sur leur projection orthographique et désactive la vue à la fin du trajet ou au départ en course. Les contrôles natifs transmettent toujours les actions au menu. La caméra en perspective de `view/coach_camera.gd` suit la route derrière le pare-brise transparent.

Pour modifier les dimensions d’une touche, ajuster également son rectangle dans `arrange`. À l’ouverture du classement, le pare-soleil se relève selon la place disponible au-dessus de Quitter. Les touches, leurs logements et leurs zones de clic gardent leurs dimensions et leur position. Les coordonnées du regard de chaque avatar figurent dans `ui/cockpit/reflection.gd`. Les textes des fiches, les boutons de pagination et les statistiques sont gérés par `ui/cockpit/visor.gd`.

## Carrosserie et ombres

`coachwork.py` construit la coque commune de l’accueil à partir du gabarit de L’Alpin. Les 16,70 unités de largeur correspondent à 2,37 m. Le pavillon, les montants inclinés, les traverses, le tablier, les flancs et les rétroviseurs extérieurs forment un seul objet `Coachwork` de 708 triangles. Dans Blender, sélectionner cet objet puis passer en vue locale pour inspecter les baies. Le pare-brise reste d’un seul tenant pour conserver le champ de vision de la maquette. Les deux balais au repos font partie de `Dashboard`.

Godot place `Coachwork` dans une vue 3D dédiée. La caméra orthographique de `body_shadow.gd` projette la profondeur de la coque dans une texture de 1 024 × 1 024 pixels quand la direction de la lumière change par rapport au bus. Les vitres sont des ouvertures dans le maillage. Chaque pièce mobile compare sa profondeur à celle de la tôle dans `body_shadow.gdshaderinc` sur neuf échantillons pondérés. Cette comparaison laisse passer les rayons qui traversent une vitre, même si le flanc opposé apparaît au fond de la carte. La projection ignore les décalages de cadrage du menu et s’arrête quand la cabine est masquée.

## Éclairage et transitions

`ui/cockpit/lighting.gd` reprend l’exposition de la route et exprime la direction du soleil dans le repère du conducteur. La cabine échantillonne la couverture des nuages au siège avec la même projection que le décor. Les ombres de proximité sur le tableau de bord sont calculées dans `enamel.gdshader`. En cas de déplacement du volant dans Blender, actualiser aussi le centre et le rayon de son ombre. Le pare-brise ajoute deux triangles dans Godot et garde le centre du champ dégagé.

`StationTravel` pilote le défilement latéral du monde et le recul apparent des bords de la cabine avec la même horloge. Les commandes de bord restent inactives pendant le trajet. Le bandeau redevient accessible une fois le pare-soleil dégagé. Les six trajets, le demi-tour et le changement de cible passent dans le test sans fenêtre. En fenêtre, le test compare la luminance de Réglages et de Jouer avec et sans carrosserie à trois heures du jour. Il vérifie également les effets des nuages et de la nuit sur les touches et le portrait.
