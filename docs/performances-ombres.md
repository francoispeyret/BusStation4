# Ombres et préparation des décors

## Réglages en course

Le soleil et la lune utilisent deux cascades sur une carte de 4 096 × 4 096 pixels. La première couvre environ 31 m devant la caméra. **Blend Splits** adoucit la jonction et ajoute un peu de travail au rendu. Les ombres s’estompent entre 72 et 96 m. La version de référence utilisait une seule carte orthogonale de 8 192 × 8 192 pixels sur 115 m. Ces distances ont été choisies pour le jeu à partir des [recommandations de Godot sur les ombres directionnelles](https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html#directional-shadow-mapping).

La carrosserie garde ses matériaux visibles. Pour projeter son ombre, chaque pièce conserve ses triangles sur une seule surface. Les zones de visibilité des décors fixes tiennent compte de la courbure du sol et du vent. Godot recalcule celles des arbres que Gwen fait tomber.

## Mesures sur Apple M4 Pro

Référence `9c5a029`, Godot Standard 4.8 `6b1d9928d`, fenêtre de 960 × 540, graine 27. Chaque moteur parcourt les neuf paysages deux fois par processus. Les impacts et pouvoirs apparaissent à des positions imposées. Le test isole le rendu de la route et de l’interface, sans circulation ordinaire ni boss. Il mesure le temps jusqu’à l’image suivante, dessin forcé sans présentation à l’écran compris.

Les tableaux donnent la médiane de trois essais par version. Le 95ᵉ percentile (P95) indique la durée sous laquelle se trouvent 95 % des images. Le P99 applique le même calcul à 99 % des images. Chaque moteur a sa propre vitesse de référence. Les écarts comparent les deux versions sur le même moteur.

### Forward+ sur Metal à 300 km/h · 3 199 images par passage

| Mesure | Avant | Après | Écart |
| --- | ---: | ---: | ---: |
| Temps par image au premier passage, P95 | 10,725 ms | 7,733 ms | −27,9 % |
| Temps par image au second passage, P95 | 10,505 ms | 7,623 ms | −27,4 % |
| Temps par image au second passage, P99 | 11,248 ms | 8,822 ms | −21,6 % |
| Calcul de la vue et de l’interface au second passage, P95 | 5,122 ms | 4,396 ms | −14,2 % |

En fin de parcours, le compteur de mémoire vidéo de Godot indique environ 130 Mio de moins sur Metal.

### GL Compatibility à 400 km/h · 2 399 images par passage

| Mesure | Avant | Après | Écart |
| --- | ---: | ---: | ---: |
| Temps par image au premier passage, P95 | 13,744 ms | 12,469 ms | −9,3 % |
| Temps par image au second passage, P95 | 13,464 ms | 12,279 ms | −8,8 % |
| Temps par image au second passage, P99 | 15,244 ms | 15,205 ms | −0,3 % |
| Calcul de la vue et de l’interface au second passage, P95 | 5,685 ms | 5,374 ms | −5,5 % |
| Image de la première scie | 153,594 ms | 85,107 ms | −44,6 % |

La préparation de la traînée réduit le temps de rendu de la première scie. Des saccades subsistent à la première apparition de certains effets. Les mesures OpenGL sur Apple Silicon ne prédisent pas les performances sur un Mac Intel.

### Variabilité des essais

Chaque ligne correspond à une exécution dans un nouveau processus. Les deux dernières colonnes comptent les images de plus de 33,33 ms.

| Moteur | Essai | P95 du second passage | Pics au premier passage | Pics au second passage |
| --- | --- | ---: | ---: | ---: |
| Metal avant | 1 | 10,225 ms | 0 | 0 |
| Metal avant | 2 | 11,117 ms | 0 | 1 |
| Metal avant | 3 | 10,505 ms | 0 | 0 |
| Metal après | 1 | 10,876 ms | 0 | 0 |
| Metal après | 2 | 7,531 ms | 0 | 0 |
| Metal après | 3 | 7,623 ms | 0 | 1 |
| OpenGL avant | 1 | 13,464 ms | 15 | 0 |
| OpenGL avant | 2 | 13,866 ms | 15 | 0 |
| OpenGL avant | 3 | 13,244 ms | 13 | 0 |
| OpenGL après | 1 | 16,545 ms | 18 | 4 |
| OpenGL après | 2 | 12,279 ms | 14 | 0 |
| OpenGL après | 3 | 12,010 ms | 14 | 0 |

Aucun tronçon n’est arrivé en retard pendant ces 24 passages, y compris à 400 km/h.

## Préparation de la route

Une fois les modèles en mémoire, la construction de 81 tronçons sans affichage prend 2 266,7 ms avant et 1 745,9 ms après (−23,0 %). Le test chronomètre trois séries de neuf tronçons par paysage et en retient la médiane. Le calcul des neuf appuis par objet réutilise le tracé et le niveau de l’eau sur chacune des trois rangées. L’empreinte des surfaces de terrain et des transformations des instances reste identique (`3676870769`).

## Refaire les mesures

Après [l’import du projet](../AGENTS.md#lancer-le-projet), lancer les commandes séparément dans chaque version. Pour la référence, utiliser le chemin absolu du nouveau fichier `tests/stability_profile.gd` avec le projet de référence comme dossier de travail. Répéter trois fois chaque commande graphique dans un nouveau processus.

```sh
"$GODOT_BIN" --headless --script res://tests/stability_profile.gd -- --sections
"$GODOT_BIN" --resolution 960x540 --disable-vsync --fixed-fps 30 --audio-driver Dummy --rendering-method forward_plus --script res://tests/streaming_profile.gd
"$GODOT_BIN" --resolution 960x540 --disable-vsync --fixed-fps 30 --audio-driver Dummy --rendering-method gl_compatibility --script res://tests/streaming_profile.gd -- --fastest
```

Les [contrôles graphiques](../AGENTS.md#choisir-les-tests) vérifient la transition entre les deux cascades en mouvement, les nuages, les ombres sur les bus et les emprises des modèles sur 362 tronçons.
