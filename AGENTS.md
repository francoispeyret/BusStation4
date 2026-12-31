# Guide de développement de Bus Station 4

Bus Station 4 cible uniquement les ordinateurs sous **Windows, macOS ou Linux**. Le jeu porte l’arcade solo de Bus Station 3 (BS3) en GDScript avec un générateur de terrain C++ optionnel. Ses dix-neuf bus, ses seize paysages et son classement local fonctionnent avec les ressources fournies.

Ce guide couvre le dossier qui contient `project.godot`, racine des chemins `res://` et des commandes ci-dessous.

## Worktrees, commits et builds

- Avant de modifier le projet, créer un worktree Git et une branche dédiés à la tâche. Chaque tâche Codex menée en parallèle utilise son propre worktree, y compris pour les tests et les builds.
- Chaque modification du projet doit faire l’objet d’un commit Git avant la fin de la tâche.
- Pour chaque commit, construire les versions Linux, Windows et macOS à partir de ce commit en suivant la section [Régénérer les maillages et exporter](#régénérer-les-maillages-et-exporter). Vérifier les trois exports, puis pousser le commit vers `origin`.

## Lancer le projet

Utiliser **Godot Standard 4.8**. Le jeu démarre par défaut en **Forward+** sous Windows et Linux ainsi que sur les Mac Apple Silicon. Sur Mac Intel, il démarre en **GL Compatibility**. Pour tester ce mode sur un autre ordinateur, ajouter `--rendering-method gl_compatibility`. La version 4.6.1 correspond aux exécutables historiques de `build/`.

```sh
export GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --import
"$GODOT_BIN" --path .
```

Sur macOS, si `godot` est absent du `PATH`, définir `GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot` avant ces commandes. Dans l’éditeur, **F5** lance `startup.tscn`, puis le choix du profil avant le garage. **F6** sur `arcade.tscn` ouvre directement le garage. L’import initial prépare notamment les textures, les polices et les échantillons audio nécessaires aux scripts de test.

### Terrain natif

Lancer `sh native/terrain/build.sh` avant l’import pour activer le relief C++ sur la plateforme hôte. Il faut Git, CMake, Python 3, un compilateur C++17 et Ninja sur Linux ou macOS, ou Visual Studio 2022 ou 2026 avec C++ (CMake 4.2 minimum pour Visual Studio 2026) sous Windows. Pour les compilations suivantes, réutiliser le dossier externe indiqué par `TERRAIN_CACHE`. Les fichiers de `native/terrain/bin/` restent locaux. Le jeu sélectionne GDScript si la bibliothèque manque ou si on ajoute `-- --terrain-gdscript`.

Après toute modification du relief, du tracé ou des rives des géants, garder les formules de `native/terrain/` et de `view/biomes/` synchronisées. Recompiler puis lancer `sh tests/run_headless.sh terrain_cpp/parity landscapes median`. Le [comparatif en course](tests/terrain_cpp/README.md) détaille les mesures et la vérification des décors.

## Où intervenir

| Travail | Point d’entrée et responsabilité |
| --- | --- |
| Démarrage | `ui/startup.gd` charge la scène du jeu puis attend la préparation du garage sous l’affiche animée de `ui/loading_screen.gd`. |
| Parcours utilisateur | `arcade.tscn` assemble les nœuds. `arcade.gd` relie les signaux et choisit l’écran. Dans `ui/arcade/`, `menu.gd` gère les pages et le focus, `garage.gd` le bus sélectionné, `race_saves.gd` la reprise et `race_scores.gd` la signature des scores. |
| Conduite, collisions, score | `arcade/run.gd` possède l’état de course et ordonne les sous-pas. Dans `arcade/run/`, `driving.gd` coordonne les bus, `motion.gd` déplace un bus, `contacts.gd` détecte les rencontres et `scoring.gd` calcule le score. Voir la [carte des contrôleurs](docs/architecture.md). |
| Route et décors | `arcade/road.gd` calcule le tracé et les distances. `view/road_view.gd` gère les tronçons visibles. Dans `view/biomes/`, `road_section.gd` coordonne le sol, la chaussée et les panneaux. `population.gd` répartit le placement entre les paysages et `inhabitants.gd` anime leurs habitants. |
| Bus, lumière et effets | Dans `view/`, `coach_stage.gd` assemble le bus, `coach_pose.gd` calcule sa pose et `coach_camera.gd` le cadre. `daylight.gd` applique les valeurs de `sky_light.gd`. `items/` contient les modèles d’objets, `arcade_effects.gd` les impacts et la propulsion, `shoulder_spray.gd` les projections aux roues. |
| Commandes et affichage | Les actions sont dans `project.godot`. `ui/driver_controls.gd` combine les périphériques. `ui/arcade_theme.tres` définit les styles. Dans `ui/arcade/`, `race_hud.gd` actualise les compteurs et `run_events.gd` présente les événements. `ui/coop_menu.gd` s’appuie sur les composants de `ui/coop/`. |
| Réglages et scores | `ui/cabinet_options.tscn` et son script présentent les dialogues et appliquent les réglages. `ui/cabinet_store.gd` valide, lit, écrit et trie les données. |
| Audio | `audio/arcade_audio.gd` pilote le moteur et la fusée. `audio/effect_player.gd` choisit les sons ponctuels. Après import, `python3 tools/stereo_bake/bake.py` prépare `audio/stereo.res` à partir des synthétiseurs de jeu et de `presets.txt`. Cette régénération facultative utilise NumPy, SciPy et `GODOT_BIN`. Pour régénérer les bruitages de score de `audio/mochi.res`, lancer `"$GODOT_BIN" --headless --script res://tools/mochi_bake/bake.gd`. Les paramètres de boucle des WAV sont dans leurs fichiers `.import`. |
| Mesure des performances | `arcade/benchmark.gd` échantillonne un parcours imposé et calcule le rapport. `ui/arcade/benchmark_panel.gd` gère sa session, son audio et l’enregistrement du JSON. |

## Contrats de la simulation

- `Run` est un `RefCounted`. Une partie se reproduit avec `start(seed, cinematic)` puis la même suite de `step(dt, steer_input, brake_pressed, depth_input, stop_requested)`. Fournir les secondes, un braquage entre −1 et +1 et un booléen de frein. La commande de profondeur entre −1 et +1 vaut zéro par défaut. `stop_requested` signale un nouvel appui sur la commande vers l’arrière et vaut `false` par défaut. Garder la lecture des périphériques, l’horloge murale et les nœuds de scène chez l’appelant.
- Le braquage modifie le cap du bus dans le monde. Le bus suit ce cap quand les roues se redressent, avec une limite d’angle et une correction au contact du bord de la chaussée. `target_speed` contient la consigne de conduite en km/h. Elle commence à 70 et se règle entre 0 et 90 pendant un appui contre une butée de profondeur. Le turbo et la fusée imposent temporairement leur propre vitesse pendant que la consigne reste réglable. Le déplacement en profondeur est limité à 8 m/s. `depth_offset` va de 0 à 0,08 m en solo et de 0 à 13,075 m en coop.
- Avant le pas de conduite, `Run.request_dodge(direction)` demande une esquive à gauche (−1) ou à droite (+1). Un nouvel appui sur L1/R1 (LB/RB) ou sur une touche de drift déplace le bus en 0,30 s, dans la limite des voies extérieures. En carrière solo, `Talents.dodge_width()` part de 0,5 voie, ajoute 0,1 voie par rang (cinq au maximum) et retranche 0,1 voie par esquive volontaire des cinq dernières secondes, avec un plancher de 0,5 voie. Hors carrière, la portée reste d’une voie. Les contacts restent actifs et le bus reprend le cap de la route. La coop transmet les deux impulsions dans `dodges`, dans l’ordre des joueurs.
- La coop fait avancer deux instances de `Run` sur une chaussée de cinq voies via `arcade/coop_run.gd`. Les bus partagent le trafic, les objets, le boss et la vitesse longitudinale. Une caméra commune les cadre. Chaque pilote règle son placement horizontal et en profondeur et conserve ses propres contacts, cœurs et points. Un freinage, une demande d’arrêt au quai, un turbo ou une fusée de l’un agit sur les deux bus. Les commandes en butée qui modifient la consigne sont partagées. Les commandes de consigne opposées de même intensité s’annulent et deux commandes dans le même sens ne se cumulent pas. Ajouter les règles au contrôleur concerné dans `arcade/run/` et tester les nouvelles interactions dans les deux modes. En LAN, `arcade/coop_session.gd` fait rejouer au client les pas de simulation et les commandes validés par l’hôte. Les règles ne doivent pas dépendre du taux de rafraîchissement, de la caméra ni de l’horloge murale.
- Les contacts entre les deux joueurs répartissent le déplacement latéral et en profondeur au même sous-pas. Leur résultat dépend des commandes projetées vers le point de contact et du gabarit des bus choisis. Ils ne retirent ni cœurs ni points. Les courses LAN rejouent les contacts et les effets à partir des mêmes commandes.
- En coop, la glissade dans une flaque affecte le bus qui la traverse et l’allure commune est conservée. En solo, la glissade réduit aussi la vitesse instantanée.
- En course, `arcade.gd::_physics_process` avance la simulation à 60 Hz, puis actualise la vue, le son et le HUD. `Run.step` borne le temps de conduite à 0,2 s par appel et découpe les contacts en sous-pas plafonnés à 1/40 s et à environ 1 m. Ce découpage permet de détecter les obstacles même à 300 km/h.
- Les distances sont en mètres, `speed` en km/h et `lane_x` en voies de 3,65 m. La simulation avance vers +Z. `road_z` est la position réelle du bus et sert de repère longitudinal à la caméra solo. `course_z()` est la position de référence derrière le bus utilisée pour le suivi des tours et certains cadrages coop. Un objet à `object.z` mètres devant le bus a pour position longitudinale absolue `run.road_z + object.z` et pour coordonnée Godot `-object.z`. Les impacts mémorisent déjà leur Z absolu.
- Le score vaut `floor(distance) + bonus`. Seuls les mètres conduits alimentent `distance`. Le combo est stocké en centièmes et part de ×1,0. Il augmente avant le calcul des points de la récompense pour un saut (+0,10), une figure en l’air (+0,05), un bonus de route ramassé (+0,05), un tour terminé avec tous les cœurs (+0,10) ou un radar réussi (+0,25). Chaque esquive rapporte des points au multiplicateur courant, y compris lorsque plusieurs objets sont évités dans le même sous-pas. Un radar raté retire 1,50 au combo jusqu’à ×1,0. Les pénalités de score gardent leur barème avec un plancher à zéro. Les tours suivent la **ligne centrale** calculée par `Road.progress_at(course_z())`. Utiliser `Road.z_for_lap(marker)` pour placer une borne à un kilomètre physique. Hors combat, le franchissement fait avancer le tour et rapporte 250 points de base. Pendant un boss, `Run.road_lap()` suit les bornes traversées et `Run.lap` conserve le tour du combat. La prochaine borne après la victoire reprend au tour suivant.
- Une roue sur l’accotement fait converger l’allure vers 70 % de `target_speed`. Le turbo et la fusée gardent la priorité sur ce ralentissement. En coop, ce facteur s’applique une seule fois à l’allure commune. Les mètres d’accotement sont propres à chaque bus. Chaque tranche de 10 m retire 0,1 au combo, jusqu’à ×1,0. Une perte de vie ramène le combo à ×1,0 et efface le reliquat des mètres d’accotement.
- Le quai de la section physique se trouve à `Road.stop_z(run.road_lap())`. Un nouvel appui sur le ralentissement ou le frein dans la zone d’approche engage les phases `pulling_in`, `boarding` et `pulling_out`. L’arrivée au quai rend tous les cœurs avant le signal `stop_arrived`, qui déclenche le frein pneumatique. `stop_departed` accorde 300 points de base et déclenche le klaxon.
- Les phases `starting`, `driving`, `stopping` appartiennent à la course. Les écrans de pause et de résultats appartiennent au contrôleur. La vie se mesure en quarts de cœur, avec un maximum de trois cœurs. Une barrière ou un trou coûte ¼ de cœur, une voiture ½ cœur et un bus un cœur. Le cône conserve son impact visuel et sonore à vitesse normale. À zéro cœur, la course se termine par le freinage ou le vol plané selon le dernier choc. Afficher les résultats lorsque `run.finished` devient vrai. Le départ cinématique dure 3,2 s et le réglage d’animations réduites permet de le passer.
- Les objets, le trafic et les paysages utilisent des tirages séparés issus de la graine de course. `arcade/road_density.gd` règle l’espacement moyen des objets et du trafic selon la difficulté de la partie. Elle part de 5 % et gagne 5 points tous les quatre tours. Tous les huit tours, la voie gauche du péage retranche 10 points avec un plancher à 5 %. La voie droite ajoute 10 points. En coop, le premier bus à franchir le péage fixe la difficulté commune. Le boss du tour 40 attend la sortie du péage. Le rendu peut appeler `biome_for_lap()` plusieurs sections physiques à l’avance sans déplacer les apparitions. Une partie commence dans les Collines, la première borne mène à un autre paysage, puis les répétitions sont possibles. Le panneau et le sol se déterminent à la position de la borne. Un boss programmé impose le biome de son tour.
- Pour un nouvel obstacle ou bonus, suivre `arcade/run/spawns.gd` puis `contacts.gd` avec `check_contact` et `encounter`. Dans `scoring.gd`, `record` émet `event_happened(kind, points)`. Vérifier l’empreinte dans `rules.gd`, le modèle dans `view/items/` et les réactions dans `ui/arcade/run_events.gd` et l’audio. Par exemple, l’objet `ramp` émet l’événement `jump`.
- `arcade/power_unlocks.gd` sépare les pouvoirs acquis avant le départ des victoires de la course. Filtrer la route au tour logique de l’objet et AIRSTYLE au tour de la réception. Les objets prévus pour les combats restent disponibles. Les huit victoires distinctes et la difficulté finale déterminent les paliers supplémentaires. Le profil conserve les gains dès le prochain départ. En LAN, le catalogue de l’hôte s’applique aux deux bus.
- Les véhicules de `run.traffic` avancent dans `arcade/traffic.gd` avec leur propre générateur. Leur position Z est relative au joueur, leur vitesse est en m/s et `direction` vaut +1 ou −1. Le rendu dans `view/traffic_view.gd` suit ces positions. Un choc de bus non fatal émet `bus_hit` et le véhicule adverse se déporte. Un choc de bus fatal déclenche la phase `crashing` dont `crash_progress` pilote le vol du bus jusqu’aux résultats.
- Chaque boss définit son biome dans `BIOME`, ainsi que ses attaques et ses objets de route dans un script dérivé de `arcade/bosses/encounter.gd`. Enregistrer ce script par numéro de tour dans `Run.BOSS_SCHEDULE` déclaré dans `arcade/run/rules.gd` et ajouter sa présentation dans `view/boss_view.gd`. `Run.TAXI_BOSS_LAP` fixe le tour d’arrivée du taxi. L’entrée et la scène de victoire suivent le temps de la course. La phase de dialogue suspend la simulation jusqu’à la confirmation dans `ui/boss_dialogue.gd`. La ville reste en place jusqu’à la fin de l’effondrement, puis la conduite et le parcours prévu reprennent.

## Rendu et ressources

- `RoadView.render_run()` conserve un tronçon de 72 m en préparation au-delà des tronçons visibles. `begin_build()` et `advance_build()` répartissent relief, envoi du maillage, panneau et population sur plusieurs images. Préserver l’équivalence avec `build()`, utilisé quand un changement de position exige une section immédiate. L’identité de `Run` et son compteur `sequence` invalident le décor au redémarrage ou après `set_route()`.
- Pour faire évoluer un paysage, partir de `Run.BIOMES`, puis de `terrain.gd` pour son nom et son sol. `population.gd` regroupe les décors fixes par modèle dans des `MultiMesh`. Les habitants et les impacts suivent `run.time`. Vérifier les deux côtés d’une borne, où un même tronçon peut contenir deux paysages.
- À la création d’un biome, vérifier ses raccords avec **chaque autre biome dans les deux sens**, sur trois et cinq voies. Contrôler le relief, les couleurs du sol et des accotements, les rives et les appuis des décors de part et d’autre de la borne. Deux tours consécutifs du même biome doivent rester continus.
- Le cycle lumineux suit l’horloge de course sur 4 min 40 s, avec 3 min 30 s de jour et 1 min 10 s de nuit. Le soleil ralentit près de l’horizon et les panoramas se fondent progressivement à l’aube et au crépuscule. Les ombres de nuages au sol s’effacent à mi-soirée et reviennent progressivement à partir de la mi-matinée, avec une projection lunaire au cœur de la nuit. Chaque cycle a une chance sur six de contenir un orage. Son horaire dépend de la graine de course et du numéro du cycle. La pluie et les éclairs suivent `run.time` pour respecter la pause.
- À l’aube et au crépuscule, la lumière rasante, le halo du ciel et les reflets sur l’eau suivent la direction du soleil. Par temps clair, la lumière directe est renforcée et la lumière ambiante réduite pour marquer les ombres.
- En fin de coucher, le disque solaire reste lumineux jusqu’à son passage sous l’horizon et la lumière au ras du sol projette des ombres longues. Le shader `sunset_rays.gdshader` utilise la profondeur pour effacer le halo et les rayons à mesure que le disque est occulté. Les animations réduites coupent le halo d’éblouissement et les rayons.
- La métadonnée `fleet` de `view/arcade_meshes.res` alimente le garage et le montage des roues et des phares. Dans `tools/mesh_bake/`, `fleet.json` décrit les gabarits, essieux et points lumineux. Le convertisseur `coaches.gd` lit les modèles Blender dans `flotte/<id>.glb` (800 000 octets maximum par fichier), vérifie les pivots de roues et regroupe les pièces fixes par matériau. Les pièces mobiles gardent leurs pivots pour `view/coach_motion.gd` et les éclairages décoratifs utilisent `view/coach_lights.gdshader`. Pour ajouter un bus, déclarer son identifiant dans `CabinetStore.COACHES`, fournir le GLB et son entrée dans le catalogue puis régénérer la bibliothèque. Les dimensions de collision communes se trouvent dans `arcade/run/rules.gd`.
- Les fichiers `.res` livrés sont des ressources de jeu. Les fichiers `.uid` et `.import` accompagnent leurs sources. Godot régénère le cache `.godot/`. Les marqueurs `.gdignore` dans `build/` et dans les dossiers des convertisseurs écartent ces contenus de l’import.

## Entrées, stockage et benchmark

- Les [commandes au clavier](README.md#commandes-au-clavier) sont personnalisables dans **Réglages → Clavier**. En coop sur clavier partagé, les touches du pavé numérique sont des alternatives du clavier droit (J2). En solo et en LAN, les deux ensembles de touches pilotent le bus local.
- Les actions `drive_left`, `drive_right`, `brake` et `toggle_pause` couvrent le clavier et la manette. Les actions `speed_up` et `speed_down` commandent la profondeur au clavier et à la manette. Le glissement à la souris commande les deux axes. Commencer la capture dans `_unhandled_input` afin de laisser les boutons du HUD recevoir les clics. Traiter ensuite mouvement, annulation et relâchement dans `_input`, même hors du bouton.
- Une perte de focus suspend la conduite ou le benchmark. La pause libère les commandes de course et suspend les lecteurs audio. Les dialogues gardent leur navigation clavier. Lors d’une modification de scène, vérifier les références `%Nom` et `unique_name_in_owner` utilisées par les scripts et les tests. Conserver les libellés français et les variantes d’animations réduites.
- `ui/player_profiles.gd` associe les trois emplacements à `user://` (progression historique), `user://profile-2/` et `user://profile-3/`. Chacun contient sa fiche `player.json`, sa carrière dans `cabinet.json`, ses bus débloqués, ses scores, son identifiant mondial et ses courses sauvegardées. Les tests de la scène directe utilisent le dossier passé à `arcade.storage_dir`.
- Les préférences communes se trouvent dans `user://cabinet.json`. Avant d’ajouter un réglage, examiner `DEFAULTS`, `_valid()`, la lecture des anciens JSON et l’application dans `cabinet_options.gd`. Garder les clés existantes, dont `targetFps` et `resolutionScale`. Le magasin relit le fichier avant de modifier une clé et écrit via un fichier temporaire renommé. Le volume zéro coupe le son tout en conservant le dernier volume audible.
- Les quatre premiers bus de `CabinetStore.COACHES` sont disponibles d’office. La victoire contre le taxi débloque `TAXI_REWARD_COACH` dans le garage. Les récompenses sont enregistrées dans `unlock-coach-<id>.json` dans le dossier du profil. Parcourir un bus verrouillé change l’aperçu et laisse le dernier bus jouable enregistré.
- Chaque résultat signé produit un `score-*.json`. Les initiales sont ramenées à trois lettres A–Z. Le top 10 trie par score décroissant, puis distance décroissante et identifiant croissant. Les données illisibles sont ignorées. Un échec d’écriture conserve le score en session. En test, affecter un répertoire temporaire à `arcade.storage_dir` **avant** `add_child(arcade)`.
- Le benchmark utilise son propre `Run` et son propre lecteur audio. Il avance dans `_process` avec `Time.get_ticks_usec()` et exclut les intervalles de pause. Vérifier que le retour restaure l’écran, le bus choisi et la partie suspendue. Les cinq paysages durent 20 s chacun, avec la Forêt à 20 s et la ville de nuit à 60 s. À 100 s puis à 110 s, `ui/arcade/benchmark_stations.gd` pilote les vues 3D du Hangar puis du Garage sans ouvrir les menus du profil. Le rapport `user://benchmark-*.json` conserve les réglages, le matériel, les FPS moyens et le 95ᵉ percentile des temps d’image par étape.

## Choisir les tests

Après l’import, `sh tests/run_headless.sh` lance les suites autonomes utilisées par la CI. Cibler un sous-ensemble avec `sh tests/run_headless.sh run_contracts coop_run scene_smoke`. Le lanceur interrompt la série si Godot signale une erreur de script, même si le processus termine avec un code de succès.

Les points d’entrée de `tests/` se lancent aussi individuellement avec `"$GODOT_BIN" --headless --script res://tests/scene_smoke.gd`. Les fichiers des sous-dossiers sont appelés par la suite du même nom. Retirer `--headless` pour les contrôles qui demandent une fenêtre.

| Script | Ce qu’il vérifie |
| --- | --- |
| `run_contracts.gd` | Rejeu déterministe, redémarrage, limites des phases, péage, propulsion coop et clés de sauvegarde. |
| `run_snapshot.gd` | Reprise des courses solo et coop, anciennes sauvegardes et données invalides. |
| `race_feedback.gd` | Dégâts, gains et priorité des indications à l’écran. |
| `coach_camera.gd` | Reprise d’un panoramique, orientation de la remorque, pause et animations réduites. |
| `workshop.gd` | Avec une fenêtre, contrôle les zones interactives du garage sur deux formats. |
| `player_profiles.gd` | Conservation de la progression antérieure et isolation des trois profils sur disque. |
| `profile_switch.gd` | Sélection, création et modification à la manette, déconnexion, changement de garage, classement et reprise de course. |
| `profile_layout.gd` | Avec une fenêtre, contrôle le centrage, le décor, les clics sur les douze avatars et la déconnexion en 1 100 × 640, 660 × 384, 2 560 × 1 440 et 3 840 × 2 160. Ajouter `-- /chemin/vers/dossier` pour enregistrer les captures. |
| `startup.gd` | Sélection du profil, arrivée au garage et départ. Avec une fenêtre, contrôle aussi la progression et la libération des illustrations. Ajouter `-- --reduced --level-test` pour tester les animations réduites et le sélecteur de tours. |
| `loading_screen.gd` | Avec une fenêtre, contrôle l’affiche, le défilement et plusieurs formats. Ajouter `-- /chemin/vers/dossier` pour y enregistrer les captures, dont `boot.png` à recopier dans `assets/boot-splash.png` après une modification visuelle. |
| `scene_smoke.gd` | Parcours de la scène principale depuis l’accueil jusqu’aux résultats, crédits, sélection du bus, pause, reprise après benchmark et signature. |
| `trailer.gd` | Bande-annonce des crédits, parcours des 24 plans 3D, commandes rejouées, piste audio, logo Steam, retour aux crédits et préservation de la pause solo. |
| `driver_ui.gd` | Clavier, glissement sur les deux axes, priorité du HUD et file de notifications. |
| `cabinet_options.gd` | Réglages graphiques et sonores, relecture, classement, fichier illisible et stockage indisponible. |
| `effects_audio.gd` | Cycle jour/nuit, phares, impacts, projections, propulsion, synthèse et arrêt audio. |
| `landscapes.gd` | Génération déterministe, bornes de tour, préparation du décor à 300 km/h et 30 images/s et réutilisation des tronçons du garage. |
| `solo_start_profile.gd` | Mesure les 300 premiers mètres depuis le garage avec le trafic et les bonus. Lancer `"$GODOT_BIN" --resolution 960x540 --disable-vsync --fixed-fps 60 --audio-driver Dummy --script res://tests/solo_start_profile.gd` dans un processus neuf par mesure. Ajouter `-- --fast` pour partir immédiatement avec un bus en panne ou `-- --reduced` pour couper la cinématique. Avec `-- --snowplow`, la mesure commence avant la borne du tour 20 et couvre l’entrée du boss, le dialogue et les premiers jets. Forward+ indique aussi les compilations de pipelines. |
| `benchmark.gd` | Étapes, fusée de nuit et statistiques d’images hors pause. |
| `bus_stops.gd` | Demande d’arrêt au clavier, manœuvre automatique, embarquement, sons et bonus. |
| `fleet.gd` | Montage des 19 bus et de leurs 82 roues, braquage, roulage, feux et pièces mobiles. |
| `traffic.gd` | Circulation dans les deux sens, changements de voie, phares, projection des voitures, perte de cœur, protection fusée et vol plané de fin de course. |
| `boss_encounter.gd` | Entrée, prolongation du biome, objets de route, impacts, invulnérabilité, tirs, esquive et crash de victoire. |
| `power_unlocks.gd` | Première apparition des 37 pouvoirs, seuils de difficulté, AIRSTYLE, profils, relais coop et rejeu. |
| `hen_spells.gd` | Ciblage des œufs, salve de la MÉGA poule, raretés, ramassage, sauvegarde et partage en coop. |

**Test graphique.** Lancer `"$GODOT_BIN" --script res://tests/biome_scenery.gd` avec une fenêtre, un GPU et le moteur Forward+ pour vérifier les emprises des décors, les appuis, les rives et les habitants sur les trois et cinq voies. Pour examiner une saccade, mesurer aussi le premier panneau et la première propulsion avec le même moteur. Exécuter également ce contrôle en GL Compatibility.
Le test `"$GODOT_BIN" --script res://tests/directional_shadows.gd` vérifie la continuité des ombres rasantes, leur recouvrement par les nuages et l’absence de stries sur la carrosserie avec le même moteur. Exécuter également ce contrôle en GL Compatibility.

## Régénérer les maillages et exporter

Le trafic dispose de sa propre bibliothèque. Après l’import initial, lancer `"$GODOT_BIN" --headless --script res://tools/traffic_bake/bake.gd` pour reconstruire `view/traffic_models.res` à partir des GLB de `tools/traffic_bake/`. Le dossier est exclu de l’import automatique. Seule la bibliothèque native est nécessaire en jeu. Les trois voitures partagent leurs modèles avec les pannes. Les fichiers `-lod1.glb` du break, des deux motos et du cabriolet conservent les mêmes pivots et matériaux pour le passage à 65 m de la caméra.

Pour les trois bibliothèques suivantes, placer le dossier `dist/` de Bus Station 3 à côté du projet Godot. Le convertisseur d’accessoires utilise aussi le dossier `tests/` de Bus Station 3 au même niveau. Pour les premiers décors de la bibliothèque de la flotte, la variable `BS3_DIST` permet d’indiquer directement le chemin du dossier `dist/`. Les convertisseurs Node appellent Godot via `GODOT_BIN` et écrivent les ressources aux emplacements ci-dessous.

| Commande | Ressource produite |
| --- | --- |
| `node tools/mesh_bake/bake.cjs` | `view/arcade_meshes.res` — flotte, roues, métadonnée `fleet`, premiers décors. |
| `node tools/biome_bake/bake.cjs` | `view/biomes/models.res` — variantes de modèles des paysages. |
| `node tools/prop_bake/bake.cjs` | `view/arcade_props.res` — accessoires et effets issus de `dist/world.js` de BS3. |

Pour embarquer le terrain natif, compiler la bibliothèque de chaque cible au préalable. Le plugin `addons/terrain_export` intègre celle de la cible dans le PCK sous Linux et Windows ou dans `Contents/Frameworks` sous macOS. La CI construit et vérifie les bibliothèques sur les systèmes correspondants.

Pour créer un exécutable, installer les modèles d’export correspondant exactement à l’éditeur utilisé. Les noms des préréglages sont sensibles à la casse. Après l’import, créer les destinations et lancer les exports voulus.

```sh
mkdir -p build/linux build/windows build/macos
"$GODOT_BIN" --headless --export-release Linux
"$GODOT_BIN" --headless --export-release Windows
"$GODOT_BIN" --headless --export-release macOS
```

`export_presets.cfg` produit `build/linux/BusStation4.x86_64` et `build/windows/BusStation4.exe` avec PCK embarqué, ainsi que l’application universelle `build/macos/BusStation4.app`. Les trois préréglages incluent `credits/*.txt` et excluent `build/*` et `tests/*`.

Dans un export dédié au **Level Test**, ajouter la fonctionnalité personnalisée `level_test` au préréglage pour ouvrir le sélecteur de tours dès le lancement. L’argument `-- --level-test` ouvre aussi ce sélecteur avec le projet ou un export standard. En jeu, il est accessible dans **Crédits → Level Test**.

Pour ajouter un média attribué, placer sa notice dans `credits/` et l’ajouter à `ui/arcade/menu.gd::CREDIT_FILES` pour l’afficher dans le jeu. Les notices existantes couvrent les polices Rubik et Archivo Black et les cinq enregistrements, dont le frein pneumatique d’InspectorJ sous CC BY 4.0.

## Préparer et publier une release GitHub

Dans **Actions → Builds et releases → Run workflow**, cocher `verify_only` pour tester une branche sans certificat. Seule l’archive Linux accompagnée d’une attestation de provenance est téléchargeable dans ce mode.

Le job `prepare` vérifie la version et les plateformes pour les tags. Les builds Linux, Windows et macOS démarrent ensuite en parallèle. Chacun installe Godot Standard 4.8 et extrait les modèles nécessaires à sa plateforme. Les tests autonomes tournent sur Ubuntu pendant les autres builds. L’assemblage d’une release attend la réussite des trois plateformes.

Lors d’une mise à jour de Godot, remplacer ensemble la version de `.github/workflows/release.yml` et les quatre empreintes SHA-256 de `.github/scripts/install-godot.sh`. Vérifier aussi les noms des fichiers à extraire dans l’archive des modèles. [Archives officielles de Godot](https://github.com/godotengine/godot-builds/releases)

### Configurer les identités de signature

Dans **Settings → Environments → release-signing → Environment secrets**, saisir les valeurs ci-dessous. Cet environnement autorise la branche `main` et les tags de version. Les essais utilisent l’environnement `export-test`, sans certificat.

| Plateforme | Secret GitHub | Valeur |
| --- | --- | --- |
| macOS | `APPLE_CERTIFICATE_P12_BASE64` | Fichier .p12 exporté depuis le trousseau avec le certificat **Developer ID Application** et sa clé privée, encodé en base64. |
| macOS | `APPLE_CERTIFICATE_PASSWORD` | Mot de passe choisi à l’export du .p12. |
| macOS | `APPLE_NOTARY_KEY_BASE64` | Fichier .p8 d’une clé d’équipe App Store Connect autorisée à notarier, encodé en base64. |
| macOS | `APPLE_NOTARY_KEY_ID`, `APPLE_NOTARY_ISSUER_ID` | Identifiant de cette clé et identifiant d’émetteur dans App Store Connect. |
| Windows | `ESIGNER_USERNAME`, `ESIGNER_PASSWORD` | Identifiants SSL.com du signataire inscrit à eSigner. |
| Windows | `ESIGNER_CREDENTIAL_ID` | Identifiant du certificat de signature de code de production activé dans eSigner. |
| Windows | `ESIGNER_TOTP_SECRET` | Secret TOTP d’automatisation obtenu lors de l’inscription eSigner. |

Sur Mac, la commande suivante transmet le .p12 directement au secret GitHub. Remplacer le nom de fichier et le nom du secret pour transmettre le .p8 de la même façon.

```sh
base64 -i DeveloperID.p12 | gh secret set APPLE_CERTIFICATE_P12_BASE64 --repo francoispeyret/BusStation4 --env release-signing
```

Le titulaire du compte Apple Developer Program peut créer le certificat Developer ID Application. Le service de notarisation utilise la clé d’équipe App Store Connect. [Certificat Apple](https://developer.apple.com/help/account/certificates/create-developer-id-certificates) · [Clé App Store Connect](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api/)

Pour Windows, le workflow utilise SSL.com eSigner et CodeSignTool. Un particulier peut demander un certificat **IV Code Signing** à son nom. Activer eSigner pour ce certificat, puis configurer son authentification pour la signature automatisée. [Certificat individuel](https://www.ssl.com/products/software-integrity/code-signing/iv/) · [Guide CodeSignTool](https://www.ssl.com/guide/esigner-codesigntool-command-guide/)

### Tester la signature et publier

Une fois les secrets renseignés, lancer le workflow sur `main` avec `verify_only` décoché. Windows contrôle la signature Authenticode et son horodatage, puis démarre le jeu extrait du ZIP. macOS signe l’application avec le runtime renforcé, attend l’acceptation d’Apple, agrafe le ticket et contrôle avec Gatekeeper la copie extraite du ZIP final. Ce lancement manuel permet de télécharger les trois archives dans l’artefact **BusStation4**.

Pour publier, pousser un nouveau tag `vMAJEUR.MINEUR.CORRECTIF` correspondant à `config/version` dans `project.godot`. Le workflow crée la release après validation des trois plateformes et joint les archives et le manifeste `SHA256SUMS`. Par défaut, Windows exige une signature Authenticode horodatée. Le dernier paragraphe du message du commit tagué permet de choisir une autre distribution.

- `Release-Platforms: linux,macos,windows-unsigned` publie aussi le ZIP Windows portable sans signature Authenticode. Le workflow teste son installation et son démarrage sur Windows. Le jeu vérifie l’empreinte SHA-256 du ZIP fournie par GitHub. Les anciennes versions qui exigent une signature doivent recevoir le correctif par remplacement manuel de l’exécutable.
- `Release-Platforms: linux,macos` teste Windows et distribue les archives Linux et macOS.

Pour vérifier l’attestation de provenance GitHub d’une archive Linux ou Windows téléchargée, utiliser GitHub CLI.

```sh
gh attestation verify BusStation4-linux-x86_64.tar.gz --repo francoispeyret/BusStation4
gh attestation verify BusStation4-windows-x86_64.zip --repo francoispeyret/BusStation4
```
