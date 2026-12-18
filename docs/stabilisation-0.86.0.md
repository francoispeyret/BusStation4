# Bus Station 4 · Stabilisation 0.86.0

La version publique 0.86.0 reprend le code de jeu de la version de test 0.85.1 (`07ccc4a`). Les tableaux conservent le numéro de la version mesurée.

Mesures du 18 décembre 2026 sur un Mac Apple M4 Pro, Godot Standard 4.8 stable `6b1d9928d`. La référence est la version 0.85.0, commit `700ccb3`. Les parties et profils de test utilisent des dossiers temporaires.

## Ce qui coûte moins de temps

| Opération isolée | 0.85.0 | 0.85.1 | Échantillon |
| --- | ---: | ---: | --- |
| Afficher la route après le relais J1 → J2 | 153,68 ms | 1,96 ms | Médiane de 9 relais au premier quai |
| Simuler une course solo dense | 1 156 ms | 816 ms | Médiane de 5 séries de 12 000 pas |
| Construire un panneau de tour | 6,75 ms | 2,04 ms | Médiane de 9 bornes avec Forward+ |

**Coop.** Au relais, la vue confondait le changement de pilote avec une nouvelle course. Elle conserve désormais les six tronçons présents dans cet essai et reprend le septième avec le bon pilote. Le chronomètre mesure le changement des bus et le premier appel de rendu à Z = 880 m, après le transfert de la simulation, sans dessin GPU. Un nouveau parcours invalide toujours le décor. La programmation de Michu invalide aussi le décor du Papillon même quand la ville reste le paysage choisi.

**Solo.** Les tests de contact écartent plus tôt les objets lointains. La suppression des obstacles limite les copies et les recherches de chasse-neige. L’essai utilise la graine 27 après 998 tours, sans boss, au pas de 1/60 s, avec la santé rétablie à chaque pas. Le temps CPU mesuré baisse de 29 %. La distance de 4 300,36 m, les 567 653 objets comptés sur l’ensemble des pas, le maximum de 61 objets et l’empreinte finale de la sauvegarde `543315734` concordent. Ce gain concerne la simulation de ce scénario.

**Panneaux.** La géométrie des supports est peinte en mémoire puis envoyée en une surface. Chaque inscription garde son propre maillage pour actualiser le tour. La mesure porte sur l’appel de construction du panneau seul, hors affichage du tronçon. Une première série après modification donnait 2,09 ms.

## Bugs reproduits

| Cas | Observation en 0.85.0 | Comportement vérifié en 0.85.1 |
| --- | --- | --- |
| Franchir la borne du tour 70 | Gwen générait 1 651 objets à partir d’une origine provisoire | Zéro pendant l’entrée et le dialogue, puis cinq au début du combat |
| Attendre deux minutes à l’arrêt face à Jackie | 47 boules disco s’empilaient | 5 boules sur cette séquence, sans dépôt à moins d’un mètre dans la même voie |
| Balayer la route à l’arrêt avec l’Araignée | 1 467 traces dans un test synthétique de 2 000 positions | La simulation garde les 160 dernières traces, capacité de l’affichage |
| Changer le son avec un profil JSON illisible | Le fichier était remplacé, au risque de perdre la carrière | L’option s’applique en session, le fichier original reste intact |
| Enregistrer un score après une panne d’écriture | Une place du top 10 disparaissait au redémarrage | Les dix meilleurs scores persistants restent sur disque |
| Revenir d’un benchmark lancé en pause | L’interface pouvait rejouer le gain de combo et la perte de vie | Les animations de la course sont conservées |

Le partenaire peut encore interroger le tracé après la libération du premier pilote. Les objets supprimés aux transitions de boss et à l’atterrissage de la soucoupe quittent aussi l’historique des deux joueurs. Le format de sauvegarde solo reste inchangé. Les règles de génération des objets ayant changé, le protocole LAN passe à 42. Pour jouer ensemble en 0.86.0, les deux postes doivent installer cette même version.

## Fluidité et mémoire

Chaque passage parcourt les neuf paysages avec l’Alpin, graine 27, en 960 × 540 sous Metal Forward+, détails moyens et MSAA automatique 4×. Le scénario avance de 1/30 s par image et force le dessin sans synchronisation verticale. Il impose les effets à des images fixes, sans trafic normal ni combat. Le temps mesuré comprend la préparation de la vue, l’interface, le dessin et l’attente de l’image suivante. Les deux passages d’une même série partagent le processus.

| Version à 300 km/h | Passage | P95 | P99 | Maximum | Images > 16,67 ms | Images > 33,33 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 0.85.0 | 1 | 7,26 ms | 10,64 ms | 410,64 ms | 10 | 2 |
| 0.85.0 | 2 | 7,21 ms | 10,41 ms | 20,22 ms | 6 | 0 |
| 0.85.1 | 1 | 7,41 ms | 10,33 ms | 20,76 ms | 2 | 0 |
| 0.85.1 | 2 | 7,95 ms | 10,31 ms | 17,37 ms | 1 | 0 |

Sur les 6 398 images de chaque version, le nombre de dépassements de 16,67 ms passe de 16 à 3. Le P95 augmente légèrement et le P99 change peu. Ces essais ne permettent pas de conclure à une hausse générale des FPS.

Le péage, le fantôme et la soucoupe sont préparés dès le garage sous Forward+. La première apparition du fantôme a pris 53,07 ms puis 9,01 ms après correction. Le pic de 410,64 ms survient juste après l’apparition du péage, avec seulement 0,86 ms mesurée côté script. Deux essais courts **avant correction** au même endroit ont donné 2,80 et 2,55 ms. Le cache graphique et l’activité du système peuvent influer. La cause du pic reste à confirmer.

En fin de chacun des deux passages à 300 km/h, Godot rapporte 1 587 nœuds, 876 ressources et 150 modèles en cache. La mémoire vidéo rapportée atteint environ 786 Mio contre 778 Mio avant modification. La mémoire résidente augmente encore d’environ 35 Mio entre les deux fins de parcours.

L’essai prolongé à 300 km/h couvre 22 393 images dans le même processus. Sur les sept fins de parcours, la mémoire résidente vaut successivement 1 196, 1 231, 1 053, 1 088, 987, 1 021 et 1 056 Mio. Des hausses d’environ 35 Mio se répètent autour du péage et de la ville, avec des baisses aux passages 3 et 5. Les compteurs de nœuds, ressources et modèles sont stables, la mémoire statique Godot varie de 18 Kio entre le premier et le dernier passage. Aucune croissance continue du processus n’est démontrée. Pour isoler ces allocations, comparer séparément les passages avec et sans ville puis avec et sans péage.

À 400 km/h, les deux passages de 2 399 images montrent un P99 de 11,09 puis 11,47 ms et un maximum de 20,51 puis 15,61 ms. À 300 comme à 400 km/h, aucun tronçon n’était en retard et Godot n’a signalé aucun chargement de ressource après le garage.

## Journaux et risques à suivre

Les cinq journaux Godot disponibles au début de l’analyse concernaient des tests graphiques récents. Aucun plantage du jeu n’y est visible. Aucun rapport récent correspondant au jeu n’a été trouvé dans les diagnostics macOS consultés. La couverture des parties réelles reste limitée. Le premier lancement de mesure sans affichage a signalé un accès refusé aux certificats système macOS dans l’environnement restreint. Cette erreur est absente des validations hors de cet environnement. Le dernier des quatre rapports de performances locaux, daté du 16 décembre, indique 92,79 FPS de moyenne et 14,31 ms au P95 sous Godot 4.7.2, en 1 137 × 640, détails extrêmes et MSAA 8×. Les conditions diffèrent trop pour le comparer aux essais ci-dessus.

1. **Démarrage OpenGL.** Un premier essai a dépassé 60 s avant le garage. Trois essais suivants ont abouti en 11,48 s, 11,51 s et 10,82 s avec animations réduites pour le dernier. Forward+ a atteint le garage en 3,36 s. Le test signale maintenant sa progression, les images dessinées et la disponibilité de la fenêtre en cas d’expiration. Reproduire sur Mac Intel, fenêtre visible puis masquée, avant d’attribuer l’attente au rendu ou au chargement.
2. **Premières apparitions.** La soucoupe reste l’image la plus lente de la première traversée à 300 km/h (20,76 ms dont 14,32 ms de préparation côté script). Séparer le chronométrage de la route, du pilote animé et de l’interface, puis comparer avec les mêmes caches. Refaire le test du péage sur les pilotes Windows et Linux.
3. **Signalements ouverts.** Pour la [caméra en courbe](https://github.com/francoispeyret/BusStation4/issues/43), enregistrer les angles du bus et de la caméra à chaque changement de courbure. Pour le [rebond contre une moto](https://github.com/francoispeyret/BusStation4/issues/53), comparer les deux sens de circulation et le côté de l’impact. Pour le [scintillement des sapins](https://github.com/francoispeyret/BusStation4/issues/59), rejouer la même cinématique image par image sur les deux moteurs avec et sans ombres. Ces trois signalements restent à reproduire.

## Refaire les mesures

Les 40 scénarios sans affichage ont réussi. Les sept contrôles graphiques ont réussi sur les deux moteurs lors de la série complète de confirmation. Ils couvrent le démarrage, le garage, les décors, les ombres, le brouillard de la route et du décor, et l’affiche de chargement.

Après [l’import du projet](../AGENTS.md#lancer-le-projet), exécuter chaque commande séparément depuis la racine du jeu. Les trois dernières utilisent les compteurs de processus macOS.

```sh
"$GODOT_BIN" --headless --script res://tests/stability_profile.gd
"$GODOT_BIN" --resolution 960x540 --audio-driver Dummy --script res://tests/stability_profile.gd
python3 tests/profile_macos.py
python3 tests/profile_macos.py --fastest
python3 tests/profile_macos.py --endurance
```

Le parcours intégré de deux minutes dans **Plus → Performances** sert à comparer deux sessions sur la même machine avec les mêmes réglages. Le fichier `user://benchmark-*.json` inclut désormais `environment.gameVersion` et `environment.renderingMethod`. Le résumé global et chaque étape indiquent `p99FrameMs` et `framesOver33ms`, nombre d’images dépassant strictement 1/30 s hors interruptions.
