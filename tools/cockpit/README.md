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

Le script `build.py` produit `assets/cockpit.glb` à partir des contours de `icons.svg` et de [Quicksand](https://github.com/google/fonts/tree/main/ofl/quicksand) à la graisse 700. La police et sa licence sont dans `assets/fonts/` et `credits/`. Les lettres sont des faces en relief, les touches sont biseautées et les parties fixes partagent leurs couleurs de sommet. Le modèle complet compte 26 183 triangles, les deux pages de la console et les fiches repliées comprises. Le massif de 360 triangles est dans `assets/cockpit-horizon.glb`.

Le repère de dessin fait 1 670 × 940 unités. Les UV de chaque pièce reprennent ce repère, sauf ceux du rétroviseur qui cadrent le portrait. Les pivots permettent de déplacer chaque pièce indépendamment. Le script `ui/cockpit/cockpit.gd` retrouve ces pièces par nom, cale les zones de clic sur leur projection orthographique et désactive la vue à la fin du trajet ou au départ en course. Les contrôles natifs transmettent toujours les actions au menu. La caméra en perspective de `view/coach_camera.gd` suit la route derrière le pare-brise transparent.

À l’ouverture du classement, le pare-soleil se relève selon la place disponible au-dessus de Guidage. Les touches, leurs logements et leurs zones de clic gardent leurs dimensions et leur position. Les coordonnées du regard de chaque avatar figurent dans `ui/cockpit/reflection.gd`. Les textes des fiches, les boutons de pagination et les statistiques sont gérés par `ui/cockpit/visor.gd`.

Les autres menus et le salon coop réutilisent le maillage `RankingSheet`. Leurs contrôles natifs suivent la charnière et reçoivent les ombres sur la même surface. Pour les fiches de profil, le garage, la pause et le bilan, `ui/cockpit/folder.gd` ne rend que la pochette. Cette vue est créée à la première ouverture et conserve la dernière image quand la feuille est immobile.

## Console et sélecteur

Chaque touche de la console a son pivot au centre de la face avant. Godot calcule la zone de clic à partir du bord gauche et du bord supérieur du maillage. Les touches des deux pages partagent deux glissières de 819 et 696 unités de dessin. La seconde laisse la touche Quitter fixe. Pour ajuster les glissières, modifier ensemble les logements de `controls()`, les courses de `_pose_keys()` et les limites de `strip_margin()`, communes au rendu et aux ombres. Blender masque les touches secondaires dans la scène de travail. Godot masque la page inactive à la fin de chaque glissement.

La bascule `Rocker` pivote sur son axe vertical. `GuideLamp` et le halo du support suivent le guidage du profil. La miniature de `Selector` réutilise la vue du catalogue, rendue une seule fois par changement de modèle. Le cadenas de la touche suit le bus prévisualisé. La vue extérieure avec son grand cadenas reste réservée à la remise des clés.

## Carrosserie et ombres

`coachwork.py` construit la coque commune de l’accueil à partir du gabarit de L’Alpin. Les 16,70 unités de largeur correspondent à 2,37 m. Le pavillon, les montants inclinés, les traverses, le tablier, les flancs et les rétroviseurs extérieurs forment un seul objet `Coachwork` de 708 triangles. Dans Blender, sélectionner cet objet puis passer en vue locale pour inspecter les baies. Le pare-brise reste d’un seul tenant pour conserver le champ de vision de la maquette. Les deux balais au repos font partie de `Dashboard`.

## Éclairage et transitions

`ui/cockpit/lighting.gd` reprend l’exposition de la route et exprime la direction du soleil dans le repère du conducteur. La cabine échantillonne la couverture des nuages au siège avec la même projection que le décor. Le pare-brise ajoute deux triangles dans Godot et garde le centre du champ dégagé.

`body_shadow.gd` partage les maillages Blender entre deux vues de profondeur. Il synchronise les poses et la visibilité après les animations, avant le rendu. Chaque vue est actualisée si la direction lumineuse ou une pièce qui y figure a changé. Les deux s’arrêtent quand la cabine est masquée.

- La vue solaire de 1 024 × 1 024 pixels contient `Coachwork` et les pièces de `FREE_STANDING`. Le canal rouge mesure la profondeur vers le soleil et le bleu identifie la pièce. Les rayons traversent les baies ouvertes de la coque. Le shader ignore les faces du dos de la pièce éclairée.
- La vue de 1 024 × 640 pixels estime les ombres sur la lumière indirecte qui revient du côté du conducteur. La projection oblique de `bounce_plane` suit l’azimut et la hauteur du soleil. Le canal vert mesure la profondeur vers le siège. Le volant peut ainsi ombrer les cadrans même quand le soleil est devant le bus. Le rétroéclairage des touches reste indépendant de cette ombre.

La projection utilise le repère du bus avant les décalages de cadrage. Pour ajouter une pièce en relief, vérifier son pivot et son classement dans `ROOF` et `FREE_STANDING`. Les fiches dépliées reçoivent la même ombre du pare-soleil sur le modèle 3D et sur le contenu dynamique. `ink.gdshader` retrouve la profondeur du papier à partir de la charnière et de l’angle de dépliage fournis par `_pose_sheet`.

`StationTravel` pilote le défilement latéral du monde et le recul apparent des bords de la cabine avec la même horloge. Les commandes de bord restent inactives pendant le trajet. Le bandeau redevient accessible une fois le pare-soleil dégagé. Les six trajets, le demi-tour et le changement de cible passent dans le test sans fenêtre. En fenêtre, le test compare la luminance de Réglages et de Jouer avec et sans carrosserie à trois heures du jour. Il isole aussi les ombres du rétroviseur, du volant sur les deux cadrans et du pare-soleil sur chaque fiche, puis vérifie les effets des nuages et de la nuit sur les touches et le portrait.
