# Effets de course sur le GPU

Comparaison avec [la version 0.140.1](https://github.com/francoispeyret/BusStation4/commit/939d684896016e32d866b2543ef9be11e7a846c7) sur Apple M4 Pro, Godot Standard 4.8. Les [mesures brutes](mesures.json) donnent les cumuls de chaque passage et les écarts entre captures.

## En course

Le gain le plus net concerne les **50 m de traces de pneus**. Le temps de mise à jour baisse de 55,7 % et le temps d’image de 28,5 %. Le seuil sous lequel se situent 95 % des durées d’image passe de 6,13 à 3,85 ms (médiane des douze P95). Les moyennes des douze passages vont de 4,55 à 5,11 ms avant et de 3,30 à 3,72 ms après.

Devant l’Éléphant et la Baleine, la mise à jour gagne respectivement 6,9 % et 7,8 %. Le temps de l’image entière varie de moins de 0,05 ms. Le surcoût observé devant la Baleine au premier essai, 0,46 ms sur quatre passages, se réduit à 0,048 ms sur douze. Sur route propre le temps augmente de 0,070 ms. Les plages de mesure de ces trois trajets se recouvrent. On ne peut pas en déduire un gain général de fluidité.

Chaque version a rendu 11 520 images chronométrées. Aucune n’a dépassé 16,67 ms et Godot ne signale aucune compilation de pipeline au moment du dessin sur ces séquences.

| Trajet | Mise à jour avant | Après | Image avant | Après | Gain sur l’image |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pneus propres | 1,675 | 1,702 | 3,324 | 3,394 | -2,1 % |
| 50 m de traces | 3,875 | 1,718 | 4,738 | 3,386 | 28,5 % |
| Éléphant | 1,588 | 1,479 | 3,216 | 3,209 | 0,2 % |
| Baleine | 1,032 | 0,951 | 2,628 | 2,676 | -1,8 % |

Temps en ms par image, médiane des moyennes de douze passages par version et par trajet. Un gain positif indique un temps d’image plus court. Les exports macOS de distribution utilisent Forward+ en 1280 × 720, avec présentation, sans synchronisation verticale et avec le même terrain C++. Le pas de simulation est fixé au 1/60 s. La mise à jour couvre la simulation, la scène, le son avec pilote muet et l’interface. L’image inclut aussi le rendu et l’attente du prochain tour de boucle. Le CPU et le GPU se partagent le travail en parallèle.

Le Bloc parcourt la même route pendant 300 images par trajet, avec le trafic et les objets de la graine 27. Sur le second trajet, un contact à la première image déclenche les 50 m de traces. Chaque géant est approché en fusée pendant 180 images. Les 60 images de chauffe de chaque trajet sont exclues. Les deux versions sont lancées dans l’ordre avant, après, après, avant. Chaque lancement rejoue six fois les quatre trajets, en alternant l’ordre de la liste. Les deux versions ont les mêmes signatures de rejeu sur chaque trajet. Le calcul inclut position, vitesse, score, nombre d’objets et de marques à chaque image.

Dans [le relevé](mesures.json), `race` contient la série longue et `pilot` le premier essai sur quatre passages. Les durées de mise à jour et de rendu sont cumulées par passage. Les clés `p50_us` et `p95_us` donnent les seuils sous lesquels se situent 50 % et 95 % des durées d’image du passage. La clé `late` compte les images au-delà de 16,67 ms.

## Effets isolés

En maintenant les traces sur toute la séquence, la mise à jour des marques passe de 1,364 ms à 0,018 ms par image. Cette baisse de 98,7 % vient principalement de la réutilisation des appuis. Le calcul de courbure sur le GPU permet de les conserver quand la caméra se déplace. Les projections gagnent 71,7 % sur le CPU, les deux fumées 49,3 % et 36,4 %, les gouttes des deux géants plus de 95 %.

| Effet | CPU avant | CPU après | GPU avant | GPU après |
| --- | ---: | ---: | ---: | ---: |
| Traces continues | 1 363,94 | 17,74 | 131,73 | 91,90 |
| Éclats d’accotement | 70,16 | 19,83 | 112,31 | 105,50 |
| Échappement | 20,56 | 10,43 | 112,66 | 106,77 |
| Dérapage | 13,80 | 8,78 | 154,78 | 144,15 |
| Éléphant | 126,58 | 6,15 | 135,44 | 112,73 |
| Baleine | 90,64 | 3,18 | 116,46 | 105,47 |

Temps en µs par image sous Forward+, dans l’éditeur en 768 × 432. Chaque valeur est la médiane de quatre moyennes sur 240 images après 120 de chauffe. Le CPU mesure la préparation de l’effet et la synchronisation de sa transformation. Le GPU mesure le rendu de toute la fenêtre avec l’effet seul, sans présentation. Le compteur GPU renvoie zéro en GL Compatibility sur cette machine. Chaque scénario a sa propre caméra et sa propre charge, les gains ne s’additionnent pas.

- Les deux pneus sont salis toutes les deux secondes à 72 km/h pour maintenir les traces. Seuls les nouveaux appuis demandent un calcul du relief. Le shader courbe la bande en fonction de la caméra.
- À 100 km/h, les deux roues restent sur l’accotement. Le CPU détermine le nombre d’éclats et leur teinte. Le GPU applique le vol, la variation d’inclinaison et la réduction de taille.
- Les deux pots et les deux pneus en dérapage émettent en continu. Le shader calcule la dérive et la montée à partir des données de naissance. Le moteur en fin de course partage ce calcul.
- L’Éléphant garde les poses de trompe des 32 lâchers. Le GPU anime les 256 gouttes et leurs rebonds. La Baleine réutilise les 324 gouttes de ses deux gerbes. Le CPU conserve ses sept anneaux d’écume.

L’horloge de la course pilote les effets. Les tests couvrent les pauses, les reprises, les sauts, les animations réduites, les longues distances et la séparation des traces en coop.

## Rendu

Les 48 paires d’images passent le contrôle. Sous Forward+, les captures de traces et de jets d’eau sont identiques au pixel près. La plus grande moyenne d’écart observée est de 0,015 sur 255 pour les projections. Sous GL Compatibility, la plus grande moyenne atteint 1,53 sur 255 pour la Baleine. Le stockage des paramètres de gouttes en demi-précision peut décaler légèrement leurs contours.

Le test compare quatre captures par effet et par moteur. Il calcule la moyenne des écarts absolus des trois canaux sur l’union des pixels différents du fond uni. Il échoue si une image manque, si les dimensions changent, si moins de dix pixels sont visibles ou si la moyenne dépasse 3 sur 255. Les gros plans vérifient le rendu de l’effet seul. Ils ne contrôlent pas toutes les superpositions possibles avec les autres objets de la course.

Le test des décors vérifie 1 738 tronçons sur les 16 paysages avec chacun des deux moteurs. La suite `effects_audio.gd` valide ses assertions dans les deux cas. À sa fermeture en GL Compatibility, Godot signale deux textures de 5 460 octets chacune qui restent allouées. Le journal est identique sur la référence et sur cette branche. Ces erreurs sont absentes des comparatifs par captures.

## Reproduire sur macOS

Préparer deux worktrees, la référence 0.140.1 et cette branche. Utiliser la même bibliothèque de relief dans les deux dossiers `native/terrain/bin/`, puis importer chaque projet avec Godot 4.8. La mesure en course nécessite ses modèles d’export macOS. Le script construit des paquets temporaires à partir des fichiers suivis et utilise un profil de jeu temporaire.

Depuis cette branche, définir `REF` avec le chemin absolu du projet de référence puis exécuter les commandes suivantes.

```sh
set -eu
godot=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
out=$(mktemp -d)
sh tests/gpu_effects/race_macos.sh "$REF" "$out/race"
for renderer in forward_plus gl_compatibility; do
    for version in ref new; do
        project=$PWD
        if [ "$version" = ref ]; then project=$REF; fi
        "$godot" --path "$project" --resolution 768x432 --rendering-method "$renderer" \
            --audio-driver Dummy --fixed-fps 60 --disable-vsync \
            --script "$PWD/tests/gpu_effects/isolated.gd" -- "$out/$version-$renderer"
    done
    "$godot" --headless --script res://tests/gpu_effects/compare.gd -- \
        "$out/ref-$renderer" "$out/new-$renderer"
done
echo "$out"
```
