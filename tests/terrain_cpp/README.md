# Génération du terrain en course

Le jeu utilise la GDExtension C++ pour le relief des 16 paysages, leurs raccords, les appuis et les rives des 16 géants, les terre-pleins et les zones de péage. Le générateur GDScript reste disponible pour la comparaison et en cas d’absence de la bibliothèque.

## Course avec affichage en 1280 × 720

Sur Apple M4 Pro, le C++ réduit de **8,0 %** le temps de mise à jour et de **1,5 %** le temps moyen d’une image avec rendu. Le jeu répartit la création d’un tronçon sur plusieurs images. L’économie observée en course atteint 0,090 ms par image sur cette machine. Le [gain de 40 % du prototype](prototype.md) concernait la préparation complète d’un tronçon.

Sur quatre passages, les moyennes varient de 6,030 à 6,059 ms en GDScript et de 5,935 à 5,982 ms en C++. L’inverse des durées médianes correspond à environ 166 et 168 images/s de calcul avec présentation demandée, sans limite de débit. Les deux versions respectent le budget de 16,67 ms des 60 images/s sur les **18 144 images** de chaque version. Aucun des 272 changements de tronçon par version ne nécessite de finir la construction en urgence.

| Temps par image (ms) | GDScript | C++ | Temps gagné |
| --- | ---: | ---: | ---: |
| Image, moyenne | 6,040 | 5,950 | 1,5 % |
| Image, P95 | 8,611 | 8,413 | 2,3 % |
| Image, P99 | 10,959 | 10,871 | 0,8 % |
| Mise à jour, moyenne | 1,725 | 1,588 | 8,0 % |
| Mise à jour, P95 | 3,433 | 3,109 | 9,4 % |
| Mise à jour, P99 | 4,349 | 4,214 | 3,1 % |

### Par trajet

Les temps sont exprimés en millisecondes par image. GD désigne GDScript. La mise à jour gagne du temps sur les 19 trajets. La plus forte baisse se situe entre la Caldeira et la Géode. Sur Village → Forêt, le coût de l’image entière augmente de 0,010 ms. Les [mesures détaillées](mesures/macos-affichage.json) permettent de relire chaque passage.

| Scénario | Image GD | Image C++ | Gain | Mise à jour GD | Mise à jour C++ | Gain |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Solo avec terre-plein | 4,685 | 4,574 | 2,4 % | 1,861 | 1,827 | 1,8 % |
| Le Bélier | 7,296 | 7,129 | 2,3 % | 2,731 | 2,591 | 5,1 % |
| Péage | 4,756 | 4,717 | 0,8 % | 0,986 | 0,893 | 9,4 % |
| Collines → Prairies fleuries | 7,032 | 6,937 | 1,4 % | 2,596 | 2,439 | 6,1 % |
| Prairies fleuries → Village | 10,603 | 10,556 | 0,4 % | 2,006 | 1,676 | 16,4 % |
| Village → Forêt | 7,708 | 7,718 | -0,1 % | 1,656 | 1,516 | 8,5 % |
| Forêt → Mésa | 6,613 | 6,520 | 1,4 % | 1,699 | 1,517 | 10,7 % |
| Mésa → Désert | 6,164 | 6,095 | 1,1 % | 1,705 | 1,488 | 12,7 % |
| Désert → Plage | 6,059 | 5,923 | 2,3 % | 1,915 | 1,695 | 11,5 % |
| Plage → Pont | 6,462 | 6,326 | 2,1 % | 2,190 | 1,983 | 9,4 % |
| Pont → Grande ville | 6,340 | 6,285 | 0,9 % | 1,602 | 1,469 | 8,3 % |
| Grande ville → Neige | 7,991 | 7,960 | 0,4 % | 1,842 | 1,705 | 7,4 % |
| Neige → Canyon | 6,330 | 6,240 | 1,4 % | 1,832 | 1,698 | 7,3 % |
| Canyon → Caldeira | 5,812 | 5,765 | 0,8 % | 1,267 | 1,068 | 15,8 % |
| Caldeira → Géode | 5,858 | 5,801 | 1,0 % | 1,265 | 1,041 | 17,7 % |
| Géode → Salines roses | 4,771 | 4,642 | 2,7 % | 1,183 | 0,992 | 16,1 % |
| Salines roses → Savane des baobabs | 5,613 | 5,553 | 1,1 % | 1,290 | 1,134 | 12,1 % |
| Savane des baobabs → Port des grues | 6,206 | 6,144 | 1,0 % | 1,537 | 1,384 | 10,0 % |
| Port des grues → Collines | 6,220 | 6,206 | 0,2 % | 1,507 | 1,372 | 8,9 % |

## Contrôle en 960 × 540 sans présentation

Le rendu reste actif et les images ne sont pas présentées à l’écran. Le temps de mise à jour baisse de 7,9 % et celui de l’image entière de 2,0 %. Le P99 de l’image augmente de 0,051 ms. Les deux versions restent sous 16,67 ms sur les 18 144 images chacune, sans retard sur les 272 changements de tronçon. Les [mesures de cette série](mesures/macos-course.json) comprennent aussi les résultats par scénario.

| Temps par image (ms) | GDScript | C++ | Temps gagné |
| --- | ---: | ---: | ---: |
| Image, moyenne | 4,788 | 4,691 | 2,0 % |
| Image, P95 | 7,665 | 7,494 | 2,2 % |
| Image, P99 | 8,877 | 8,928 | -0,6 % |
| Mise à jour, moyenne | 1,623 | 1,495 | 7,9 % |
| Mise à jour, P95 | 3,336 | 2,976 | 10,8 % |
| Mise à jour, P99 | 4,117 | 4,016 | 2,5 % |

## Ce que mesure le comparatif

Le jeu v0.140.0 tourne sur un Apple M4 Pro, avec le moteur Release arm64 de Godot Standard 4.8, Metal et Forward+. Les deux générateurs partagent le même exécutable et les mêmes modèles. Les réglages sont ceux du profil temporaire en détail moyen, à l’échelle 100 %, synchronisation verticale et limite d’images désactivées. Le pilote audio est Dummy. Les deux séries utilisent des fenêtres de tailles différentes. Les écarts GDScript / C++ se lisent à l’intérieur de chaque série.

Chaque passage rejoue 19 séquences dans les deux modes. L’ordre alterne entre les scénarios, puis s’inverse au passage suivant. La médiane porte sur les quatre passages. Pour chaque passage, on calcule la moyenne de ses 4 536 temps d’image et les percentiles sur la série entière. Une image sur cent dépasse environ le P99. Les résultats par scénario utilisent le même calcul sur les images de ce seul scénario. Un gain négatif indique un ralentissement.

- **Solo** démarre à 265 m avec la vitesse initiale du jeu. Le bus traverse le premier terre-plein pendant les 840 images mesurées. Ce terre-plein se trouve déjà dans les tronçons visibles à l’entrée en course.
- **Le Bélier** et **le péage** démarrent à 3 920 et 6 710 m. Les 480 et 720 images suivantes couvrent la préparation et le passage du premier géant et du premier péage.
- **Les 16 raccords** démarrent à 535 m. Au cours des 156 images de chaque scénario, le bus reste dans le premier paysage et le jeu prépare le raccord avec le suivant puis les tronçons au-delà de la borne. Chaque paysage apparaît une fois de chaque côté d’un raccord. Le [test de géométrie](parity.gd) traite les 256 couples ordonnés et les 16 géants, sur trois et cinq voies.

Les trajets sont automatisés en solo, graine 27 et pas de simulation fixe de 1/60 s. La santé est restaurée avant chaque pas. Les 18 scénarios rapides commencent en fusée à 300 km/h. Les collisions et le ralentissement du péage restent actifs. L’entrée en conduite, le chargement initial et les 24 premières images de chaque trajet sont exclus. Le test contrôle les positions du bus, la vitesse, le score, le nombre d’objets et la progression des tronçons. Il échoue en cas de divergence du rejeu.

La **mise à jour** chronomètre `_advance_solo`, dont la simulation, la préparation progressive du décor et l’interface. L’**image** couvre aussi le rendu forcé et l’attente de l’image suivante. La série 1280 × 720 demande la présentation à l’écran, celle en 960 × 540 s’en dispense. Ces chronométrages ne donnent ni la latence du moniteur ni une prédiction des FPS sur une autre machine. Les scènes courtes sont sensibles aux variations de charge et aux caches partagés. Comparer les résultats d’ensemble avant d’interpréter un écart de quelques centièmes de milliseconde.

## Fidélité du terrain

Le [contrôle de parité](parity.gd) a comparé 1 348 tronçons sur ce Mac, dont 132 dans les zones des géants. Il vérifie les rangées, les séparations, tous les canaux des triangles du relief et les maillages indexés avec chaussée. Les 2 292 330 triangles et les 1 348 maillages ont donné les mêmes données dans les deux générateurs. Ce test inclut les tronçons voisins touchés par les 32 m de dégradé de chaque côté d’une borne, le tracé complet, la zone avant le départ, les péages et le tour 999.

## Fonctionnement et compilation

La [grille du jeu](../../view/biomes/terrain_grid.gd) choisit une instance de [BusTerrain](../../native/terrain/terrain.cpp) par tronçon de 72 m. La GDExtension remplit les rangées du relief, puis écrit les triangles, les couleurs, les normales, les rives et les coordonnées de texture dans le même `SurfaceTool` que la chaussée. Les hauteurs tiennent compte des géants et des élargissements du péage. Le tracé de la séparation est partagé avec la chaussée et les plantations.

GDScript conserve le calendrier des rencontres, les choix de parcours, les règles de conduite, la chaussée, les modèles des géants, les barrières et le placement des décors. Le jeu garde son budget de préparation par image. Si la bibliothèque manque, le générateur GDScript prend le relais. Pour sélectionner ce dernier dès le démarrage, ajouter `-- --terrain-gdscript` à la commande du jeu.

La compilation nécessite Git, Python 3, CMake, un compilateur C++17 et Ninja sur macOS ou Linux, ou Visual Studio 2022 ou 2026 avec C++ (CMake 4.2 minimum pour Visual Studio 2026) et Git Bash sur Windows. Le premier lancement récupère la [révision épinglée de godot-cpp](https://github.com/godotengine/godot-cpp/tree/27d9dd23c83871e0619fca5dc2cddfbfd69e926a). Choisir un cache externe au projet et propre à la copie de travail.

```sh
export TERRAIN_CACHE="$(mktemp -d)"
export GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
sh native/terrain/build.sh
"$GODOT_BIN" --headless --import
sh tests/run_headless.sh terrain_cpp/parity landscapes median
"$GODOT_BIN" --path .
```

Adapter `GODOT_BIN` au système hôte. La bibliothèque installée dans `native/terrain/bin/` est locale et ignorée par Git. Le plugin d’export ajoute la version universelle au dossier `Contents/Frameworks` de l’application Mac. Sous Windows et Linux, le PCK embarque uniquement la bibliothèque de sa cible, extraite dans un dossier temporaire privé au premier usage. La CI construit chaque version sur sa plateforme.

## Reproduire sur macOS

Installer les modèles d’export de Godot 4.8. Depuis la racine du jeu, avec les variables précédentes, utiliser les commandes ci-dessous. Le script crée une copie temporaire des fichiers suivis par Git et y remplace la scène d’entrée. Laisser la fenêtre visible sans piloter le bus. Le profil de test est temporaire.

```sh
tests/terrain_cpp/release_macos.sh --present
python3 -B tests/terrain_cpp/race_report.py "$TERRAIN_CACHE/present.json"
tests/terrain_cpp/release_macos.sh --race
python3 -B tests/terrain_cpp/race_report.py "$TERRAIN_CACHE/race.json"
```

Pour isoler le coût de création de 144 tronçons homogènes et vérifier les placements, utiliser le banc sans affichage. Les [mesures du prototype](prototype.md) ont été conservées séparément.

```sh
tests/terrain_cpp/run.sh --verify-only
tests/terrain_cpp/release_macos.sh
python3 tests/terrain_cpp/report.py "$TERRAIN_CACHE/release.json"
```
