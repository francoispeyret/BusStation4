# Génération du terrain de Bus Station 4 en C++

Sur les 16 paysages, le prototype réduit de **40,0 %** le temps de préparation d’un tronçon de 72 m, de **18,53 à 11,12 ms** en Release. Le relief seul passe de 7,75 à 0,34 ms, soit une accélération de **23,1 fois**. La chaussée et les décors restent en GDScript.

La Caldeira profite le plus du changement en proportion, avec 73,1 % de temps gagné. Les Salines roses économisent 9,94 ms par tronçon. La Plage reste le paysage le plus lent à préparer, à 26,92 ms malgré les 0,33 ms du relief. Pour réduire encore ce coût, il faudrait mesurer séparément le placement des objets et la construction du reste du décor.

## Mesures Release par paysage

Bus Station 4 v0.140.0 (`6346f1c`), Godot Standard 4.8, macOS sur Apple M4 Pro, Apple Clang 21, C++17 avec `-O3 -ffp-contract=off`. Le moteur d’export macOS arm64 exécute le jeu sans affichage. Les temps sont exprimés en **millisecondes par tronçon**. Le facteur compare les deux générateurs de relief. Le pourcentage indique la réduction de durée pour le tronçon complet.

| Paysage | Relief GDScript | Relief C++ | Facteur | Tronçon GDScript | Tronçon hybride | Temps gagné |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Caldeira | 9,10 | 0,41 | ×22,33 | 12,10 | 3,26 | 73,1 % |
| Canyon | 6,81 | 0,30 | ×22,56 | 13,75 | 7,19 | 47,7 % |
| Collines | 6,44 | 0,37 | ×17,32 | 18,92 | 12,78 | 32,5 % |
| Désert | 9,16 | 0,38 | ×23,89 | 15,98 | 7,24 | 54,7 % |
| Forêt | 6,45 | 0,35 | ×18,30 | 21,79 | 15,50 | 28,9 % |
| Grande ville | 6,18 | 0,29 | ×21,51 | 14,75 | 8,86 | 39,9 % |
| Géode | 8,68 | 0,35 | ×24,96 | 15,72 | 7,58 | 51,8 % |
| Mésa | 8,87 | 0,35 | ×25,63 | 15,72 | 7,02 | 55,3 % |
| Neige | 7,00 | 0,33 | ×20,94 | 15,04 | 8,20 | 45,5 % |
| Plage | 10,00 | 0,33 | ×30,38 | 36,42 | 26,92 | 26,1 % |
| Pont | 5,41 | 0,26 | ×20,56 | 10,49 | 5,19 | 50,5 % |
| Port des grues | 8,28 | 0,27 | ×30,15 | 13,05 | 4,96 | 62,0 % |
| Prairies fleuries | 7,90 | 0,36 | ×21,74 | 31,21 | 23,46 | 24,8 % |
| Salines roses | 9,95 | 0,26 | ×38,29 | 15,00 | 5,06 | 66,3 % |
| Savane des baobabs | 6,38 | 0,36 | ×17,95 | 18,12 | 12,01 | 33,7 % |
| Village | 7,49 | 0,35 | ×21,64 | 29,90 | 22,48 | 24,8 % |
| **Ensemble** | 7,75 | 0,34 | ×23,12 | 18,53 | 11,12 | 40,0 % |

Sur les six passages, le temps moyen par tronçon complet varie de 18,38 à 19,32 ms en GDScript et de 10,94 à 11,46 ms en hybride. Chaque passage traite 144 tronçons.

Le même protocole avec l’exécutable de l’éditeur donne 22,83 ms contre 13,57 ms par tronçon, soit 40,6 % de temps gagné. Les chronométrages bruts sont disponibles pour [le moteur Release](mesures/macos-release.json) et [l’éditeur](mesures/macos-editeur.json).

## Ce qui a été testé

Le banc reprend les neuf tronçons de 72 m de chaque paysage du [test de stabilité](../stability_profile.gd), du tronçon 1 au 9 inclus, avec la graine 27 et une chaussée à trois voies. Ce sont 144 tronçons homogènes entre 72 et 720 m. Le prototype est limité à cette portion du tracé. Il exclut les raccords entre paysages, les géants, les terre-pleins et les péages. Il ne remplace aucun script en jeu.

- Pour le **relief seul**, les deux versions partent d’une grille neuve et remplissent un `SurfaceTool` Godot. Le temps inclut la création du générateur, les échanges avec l’extension, les hauteurs, la triangulation, les rives, les normales, les couleurs et les UV. Il s’arrête avant l’indexation et la création du maillage.
- Pour le **tronçon complet**, la référence utilise `RoadSection.build()`. La variante hybride remplace la génération du relief et alimente le cache utilisé par les décors. Elle conserve l’ordre des rangées, la chaussée, les marquages, l’indexation, la création du maillage et le peuplement existants. L’initialisation commune calcule encore la première rangée en GDScript avant que le C++ ne la recalcule. Ce léger surcoût est inclus.
- Avant toute mesure, le banc **compare les deux sorties** en vérifiant les 19 rangées par tronçon, les tableaux du relief brut et tous les canaux du maillage final, indices compris, sans tolérance numérique. Les 234 798 triangles de relief ont passé ce contrôle. Il compare aussi 9 674 transformations groupées par modèle avant le transfert au moteur. Une exécution séparée avec Metal Forward+ vérifie les transformations de 11 180 instances en incluant les lots imbriqués et ceux créés directement par les décors. Les deux décomptes se recouvrent.
- Un **passage de contrôle** chauffe les deux versions après préparation des modèles. Les six passages suivants alternent l’ordre des versions entre paysages et entre passages. Le chronomètre mesure le temps écoulé dans les appels de construction, hors libération des nœuds, vérifications et dessin à l’écran. Chaque valeur brute est le cumul en microsecondes des neuf tronçons. Chaque ligne donne la médiane des six cumuls divisée par neuf. Pour l’ensemble, on cumule d’abord les 16 paysages de chaque passage, puis on divise la médiane par 144. Les ratios sont calculés avant arrondi.

Les tronçons sont normalement préparés sur plusieurs images. Les temps économisés s’appliquent à 72 m de route. Ils ne mesurent ni le débit d’images ni les saccades en course. La prochaine étape utile serait de tester les raccords et le chargement progressif, puis les temps d’image aux 95ᵉ et 99ᵉ percentiles à grande vitesse.

## Reproduire sur macOS

Depuis la racine du jeu, avec Git, Clang, CMake, Ninja, Python 3, Godot Standard 4.8 et ses modèles d’export macOS. Le premier lancement récupère le [code de godot-cpp](https://github.com/godotengine/godot-cpp/tree/27d9dd23c83871e0619fca5dc2cddfbfd69e926a). L’extension optimisée est compilée dans un dossier temporaire en dehors du projet. Les exports ordinaires excluent les tests et n’ont aucune dépendance native supplémentaire.

```sh
export TERRAIN_CACHE="$(mktemp -d)"
export GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
tests/terrain_cpp/release_macos.sh
python3 tests/terrain_cpp/report.py "$TERRAIN_CACHE/release.json"
tests/terrain_cpp/run.sh
python3 tests/terrain_cpp/report.py "$TERRAIN_CACHE/results.json"
```

Le script Release utilise une copie de `HEAD` et le banc local avec une scène d’entrée temporaire. Le test avec l’exécutable de l’éditeur utilise le dossier de travail. Pour vérifier uniquement la géométrie et les placements, utiliser `tests/terrain_cpp/run.sh --verify-only`. Après compilation et import, la relecture des instances avec le moteur graphique s’effectue ainsi.

```sh
"$GODOT_BIN" --rendering-method forward_plus --resolution 480x270 --audio-driver Dummy \
    --script res://tests/terrain_cpp/benchmark.gd -- \
    "$TERRAIN_CACHE/build/terrain.gdextension" "$TERRAIN_CACHE/gpu.json" --verify-only
```
