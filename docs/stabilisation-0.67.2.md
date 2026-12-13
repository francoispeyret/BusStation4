# Bus Station 4 · Mesures de fluidité sur la préversion 0.67.2

La version 0.69.0 reprend ces optimisations avec l’écran de chargement animé et les commandes de la 0.68.0. Les chiffres ci-dessous décrivent la préversion testée avant cette intégration.

Sur le Mac M4 Pro testé, la plus longue image du premier parcours passe de 546 à 74 ms. Le premier rayon de la soucoupe reste le cas le plus lent. Le second parcours tient sous 16,7 ms par image. Le chargement du garage prend environ 3,85 s de plus dans cette mesure.

## Deux parcours consécutifs sur les neuf paysages

Godot 4.7.2 Standard, GL Compatibility sur Apple M4 Pro, fenêtre 960 × 540, détail moyen, bus Alpin, graine 27. La référence est la version 0.67.1 (`e33bb42`). Chaque version démarre dans un processus neuf et effectue deux passages de 3 199 images sans redémarrage. Le déplacement simulé vaut 300 km/h à 30 pas par seconde. Les effets et les changements de paysage arrivent aux mêmes positions.

| Mesure | 0.67.1, passage 1 | 0.67.2, passage 1 | 0.67.1, passage 2 | 0.67.2, passage 2 |
|---|---:|---:|---:|---:|
| Temps d’image au 95ᵉ percentile | 11,17 ms | 11,08 ms | 10,54 ms | 10,84 ms |
| Temps d’image au 99ᵉ percentile | 44,18 ms | 13,56 ms | 26,65 ms | 12,63 ms |
| Image la plus longue | 545,65 ms | 74,13 ms | 203,06 ms | 14,62 ms |
| Images au-dessus de 16,67 ms | 96 | 21 | 63 | 0 |
| Images au-dessus de 33,33 ms | 42 | 11 | 21 | 0 |
| Calcul de la vue et de l’interface au 99ᵉ percentile | 21,96 ms | 5,49 ms | 20,31 ms | 5,47 ms |
| Maximum de ce calcul | 44,60 ms | 10,38 ms | 42,93 ms | 7,69 ms |
| Tronçons en retard | 0 | 0 | 0 | 0 |

Le temps d’image couvre la préparation de la vue et du HUD, le dessin forcé sans présentation à l’écran et l’attente du prochain traitement de trame. Le 99ᵉ percentile indique la durée sous laquelle se trouvent 99 % des images. Le temps de calcul isole les appels à `render_run` et `_refresh_hud`.

### Image de première apparition de chaque effet

| Effet | 0.67.1 | 0.67.2 |
|---|---:|---:|
| Rayon de la soucoupe | 545,6 ms | 74,1 ms |
| Chasse-neige | 225,2 ms | 31,6 ms |
| Scie | 192,6 ms | 45,4 ms |
| Fantôme sur la route | 126,9 ms | 23,9 ms |
| Ballon | 115,9 ms | 43,7 ms |
| Fusée | 108,5 ms | 41,2 ms |
| Flaque d’huile | 99,7 ms | 29,0 ms |
| Étincelles | 89,0 ms | 21,6 ms |
| Aigle | 30,6 ms | 28,4 ms |
| Éclaboussures d’eau | 25,8 ms | 26,6 ms |

Des images lentes subsistent après l’activation, notamment 66,6 ms à l’image suivant le premier chasse-neige. Le test isole le rendu avec des événements imposés, sans trafic aléatoire, combat complet ni sortie audio réelle. La synchronisation verticale est coupée. Ces chiffres ne prédisent pas les FPS en plein écran ou sous Windows.

## Mémoire et disque

| Mesure | 0.67.1 | 0.67.2 |
|---|---:|---:|
| Préparation de la scène et 35 images du garage | 2,62 s | 6,47 s |
| Modèles statiques de paysage prêts au garage | 13 | 124 |
| Mémoire résidente au garage | 856 Mio | 1 238 Mio |
| Mémoire résidente maximale échantillonnée | 1 246 Mio | 1 344 Mio |
| Mémoire résidente en fin de passage 1 puis 2 | 1 241 puis 1 062 Mio | 1 344 puis 1 175 Mio |
| Empreinte physique macOS maximale échantillonnée | 1 791 Mio | 1 797 Mio |
| Mémoire statique Godot en fin de passage 1 puis 2 | 276,03 puis 276,03 Mio | 278,68 puis 278,68 Mio |
| Mémoire vidéo Godot maximale échantillonnée | 238 Mio | 251 Mio |
| Lectures disque du processus pendant les passages 1 puis 2 | 3,61 puis 0 Mio | 2,59 puis 0 Mio |
| Chargements de ressources signalés par Godot après le garage | 0 | 0 |

Les compteurs macOS proviennent de `proc_pid_rusage` au garage, toutes les 360 images et à la fin de chaque passage. Les maxima peuvent manquer un pic entre deux prélèvements. La mémoire résidente, l’empreinte macOS et les compteurs Godot se recoupent sur cette architecture à mémoire unifiée. Il ne faut pas les additionner. Les fins de passage de la 0.67.2 comptent chacune 1 407 nœuds, 124 modèles de paysage et le même volume vidéo. Deux passages ne suffisent pas à exclure une fuite sur une longue partie.

Les lectures correspondent à la différence du compteur cumulé entre l’image 0 et la fin du passage. Les chargements Godot correspondent aux lignes `Loading resource:` après le garage en mode détaillé. Les lectures du processus peuvent inclure des pages de code ou de données et dépendent des caches du système. Ces mesures ne permettent pas d’en identifier les fichiers. Les sauvegardes et déblocages peuvent aussi écrire en cours de jeu.

## Ce qui change

- Le garage prépare les maillages des paysages, les variantes des radars et des obstacles, les icônes et les matériaux. Une petite vue hors écran dessine les effets avec et sans éclairages locaux. Elle est ensuite libérée.
- Les bus réutilisent leurs impacts et les deux joueurs disposent chacun d’une scie et d’un aigle. Les contacts superposés peuvent encore agrandir la réserve. Les bibliothèques de modèles et les sons principaux étaient déjà préchargés.
- Le prochain tronçon de 72 m est construit par étapes sur le fil principal. Le budget cible varie de 0,9 à 5 ms selon la distance parcourue et l’avancement du bus. Une opération commencée va à son terme. Une téléportation peut encore demander une construction immédiate.
- Quand un boss arrive ou disparaît, le jeu conserve les tronçons compatibles avec les biomes, les raccords du relief et les péages. Un nouveau parcours invalide les anciens tronçons.
- Les contrôles graphiques couvrent 270 tronçons sur trois et cinq voies et comparent les maillages et les placements immédiats et fractionnés sur les paysages et leurs raccords. Un passage complémentaire sans affichage à 400 km/h n’a relevé aucun retard sur deux parcours de 2 399 images chacun.

## Démarrage animé

Les mesures du tableau ont été prises sur la révision `39332fc`. Le profil de parcours ouvre directement `arcade.tscn`. Pour chronométrer l’entrée complète dans le garage avec l’affiche, lancer `godot --script res://tests/startup.gd` avec une fenêtre.

L’affiche suit le chargement de la scène, la préparation des modèles et du son, puis les deux passes de rendu des matériaux. Le dernier arrêt s’allume dès que le garage a été dessiné. Les illustrations et la vue de préparation sont libérées avant le départ. Une compilation de matériau par le pilote peut encore retarder une image pendant le chargement.

## Reproduire les mesures

Après import de la racine du projet, lancer sur macOS avec Python 3 et Godot installé dans Applications ou indiqué par la variable `GODOT_BIN`.

```sh
python3 tests/profile_macos.py
```

Sous Windows ou Linux, exécuter la commande équivalente avec Godot 4.7.2. Le script GDScript fournit les durées, les compteurs Godot et les retards de préparation. Le lanceur Python ajoute les compteurs propres à macOS.

```sh
godot --verbose --resolution 960x540 --disable-vsync --fixed-fps 30 --audio-driver Dummy --script res://tests/streaming_profile.gd
```

Ajouter `-- --fastest` à la commande Godot pour simuler 400 km/h ou `-- --effects-only` pour limiter le test aux 240 premières images. Avec le lanceur Python, passer directement `--fastest` ou `--effects-only`. Les données de jeu du test sont temporaires. Pour la comparaison, copier le script de mesure dans la version de référence avant de lancer les mêmes commandes.
