# Les douze avatars clignent des yeux

Les personnages ferment puis rouvrent les deux yeux, chacun à son tour, de gauche à droite et de haut en bas. La boucle de **8,4 secondes** laisse une pause plus longue entre deux rangées. Seuls les yeux bougent.

[![Les douze portraits animés, de la casquette turquoise au monstre violet](media/clignements.webp)](media/clignements.mp4)

[WebP animé sans perte](media/clignements.webp) · [Vidéo MP4 H.264 sans son](media/clignements.mp4) · [Scène Godot](../ui/driver_blinks.tscn)

## Lire la scène

Dans Godot Standard 4.8, ouvrir `res://ui/driver_blinks.tscn` et appuyer sur **F6**. La scène est indépendante. **F5** conserve le démarrage du jeu. Le formulaire de profil, les billets et le rétroviseur gardent leurs portraits habituels.

Depuis la racine du dépôt, avec [GODOT_BIN configuré](../AGENTS.md#lancer-le-projet), on peut aussi lancer la scène directement.

```sh
"$GODOT_BIN" --headless --import
"$GODOT_BIN" --path . res://ui/driver_blinks.tscn
```

Pour la réutiliser, instancier la scène sous un `Control`. Le [script de cadrage](../ui/driver_blinks.gd) centre la planche dans le rectangle disponible et conserve ses proportions 4∶3. La scène ignore la souris et consulte le réglage commun `ButtonWeight.reduced_motion` à son entrée dans l’arbre. Si les animations sont réduites, les douze regards restent ouverts.

Pour ralentir toute la séquence sans reconstruire les images, modifier **Speed Scale** sur `Portraits/AnimationPlayer`. La valeur 0,75 donne une boucle de 11,2 secondes. `pause()` conserve la pose en cours. `play(&"RESET")` restaure la pose de repos.

## Composition des portraits

La [planche des conducteurs](../assets/profiles/drivers.png) mesure 1 448 × 1 086 pixels. Ses douze cases de 362 × 362 suivent les indices de [driver_portrait.gd](../ui/driver_portrait.gd). Le fichier source reste partagé avec les profils. Aucun identifiant de sauvegarde ne change.

La conductrice aux lunettes rouges a les yeux fermés dans l’illustration fournie. Pour sa pose de repos, une variante aux yeux bruns ouverts a été créée avec ImageGen. Seul l’intérieur des verres a été repris. Le fragment final [glasses.png](../tools/driver_blinks/glasses.png) est fourni pour reproduire le rendu sans nouvelle génération. À la fermeture complète, on retrouve le regard de l’illustration d’origine.

La [texture des paupières](../assets/profiles/eyelids.png) de 1 920 × 1 280 pixels contient 10 colonnes et 16 rangées. Chaque case mesure 192 × 80 pixels. La numérotation commence à zéro.

| Cases | Utilisation |
| --- | --- |
| 0 | Case transparente entre deux clignements. |
| 1 | Yeux ouverts derrière les lunettes, placés en (103, 491) par le nœud `Lunettes`. |
| 2 à 154 | 153 poses successives des douze personnages. Le nœud `Paupieres` en affiche une à la fois. |
| 155 à 159 | Cases libres. |

La [bibliothèque d’animations](../assets/profiles/driver_blinks.tres) contient deux pistes discrètes, `Paupieres:position` et `Paupieres:frame`. La première aligne la case sur le visage, la seconde choisit la pose. Cette séparation évite de charger 420 images de la planche complète. Les aperçus de `docs/media/` et les sources de `tools/driver_blinks/` sont exclus de l’import Godot par leurs fichiers `.gdignore`.

## Régler le mouvement

Les deux aperçus et la scène utilisent le même calendrier, soit 420 pas de 20 ms. Le WebP regroupe les poses identiques en 166 images de durées variables. Le MP4 contient 420 images à 50 images par seconde et lit un cycle. Le WebP et la scène bouclent automatiquement.

Dans [build.cjs](../tools/driver_blinks/build.cjs), chaque ligne de `cues` donne les coordonnées du coin supérieur gauche du fragment, le pas de départ, puis les durées de fermeture, de pause et de réouverture en pas. Le départ désigne la dernière image au repos. Les temps ci-dessous indiquent le premier mouvement visible.

| Rangée | Premier portrait | Deuxième | Troisième | Quatrième |
| --- | --- | --- | --- | --- |
| 1 | Casquette turquoise · 0,30 s | Moustache · 0,92 s | Tresses rousses · 1,54 s | Dragon · 2,16 s |
| 2 | Lunettes rouges · 2,98 s | Casquette rouge · 3,60 s | Casquette jaune · 4,22 s | Renard · 4,84 s |
| 3 | Foulard jaune · 5,66 s | Barbe blanche · 6,28 s | Nœud papillon · 6,90 s | Monstre violet · 7,52 s |

Pour prolonger une fermeture de 40 ms, ajouter deux pas à la cinquième valeur de la ligne concernée. Préserver une pause avant le portrait suivant et avant le retour au début. Le générateur détecte les chevauchements, les poses hors cadre et le dépassement de capacité de la texture.

Pour retoucher un œil, modifier la paire correspondante dans [points.cjs](../tools/driver_blinks/points.cjs), œil de gauche puis de droite à l’écran. Les coordonnées sont exprimées en pixels depuis le coin supérieur gauche de la planche complète.

- `p` suit les bords de l’œil ouvert par triplets `[x, y_haut, y_bas]` dans l’ordre croissant des abscisses.
- `shut` donne les deux extrémités puis la courbure de la paupière fermée. Une valeur positive abaisse le milieu.
- `w` règle l’épaisseur du trait. `ink` précise sa couleur RVB. `tail` règle la longueur signée du cil extérieur, son ordonnée au repos et sa remontée à la fermeture.

[render.cjs](../tools/driver_blinks/render.cjs) interpole les contours, prolonge les couleurs voisines sur les paupières et dessine le trait des cils avec son ombre. [animation.cjs](../tools/driver_blinks/animation.cjs) écrit les pistes Godot. [webp.cjs](../tools/driver_blinks/webp.cjs) encode les rectangles modifiés après la première image.

## Reconstruire et vérifier

Les ressources prêtes à lire sont versionnées. La reconstruction utilise Node.js 24 et Sharp 0.35.5. L’option `--media` demande également FFmpeg avec `libx264`, dans le PATH ou indiqué par la variable `FFMPEG`.

```sh
npm install --prefix tools/driver_blinks --no-save --no-package-lock sharp@0.35.5
node tools/driver_blinks/build.cjs
```

La commande ci-dessus réécrit `eyelids.png` et `driver_blinks.tres`. Pour mettre aussi à jour les deux aperçus, exécuter la variante suivante puis réimporter les ressources.

```sh
node tools/driver_blinks/build.cjs --media
"$GODOT_BIN" --headless --import
sh tests/run_headless.sh driver_blinks player_profiles profile_switch
```

Le [test de la scène](../tests/driver_blinks.gd) parcourt les 420 pas, vérifie l’ordre des douze portraits et des poses, le retour au repos, trois formats de fenêtre et le mode réduit. Après une modification de durée ou du nombre de poses, mettre à jour les valeurs attendues dans ce test. Vérifier aussi avec **F6** que les montures, le museau du dragon et les contours des visages restent fixes.
