# Où modifier le jeu

[La scène](../arcade.gd) choisit l’écran, lit les commandes et pilote la boucle de jeu. [La simulation](../arcade/run.gd) reçoit ces commandes et la durée du pas. Elle peut donc tourner sans fenêtre, sans son et sans manette. Pour reproduire un problème de conduite, commencer par une graine de départ et une suite d’appels à `Run.step()`.

## Suivre une action du joueur

Prenons un bus qui ramasse une réparation.

1. [spawns.gd](../arcade/run/spawns.gd) choisit le type et place l’objet. Les poids, délais et dimensions sont dans [rules.gd](../arcade/run/rules.gd).
2. [contacts.gd](../arcade/run/contacts.gd) vérifie la position et la hauteur du bus. `check_contact()` marque le passage, puis `encounter()` distingue un sort à stocker d’un effet immédiat.
3. [bonuses.gd](../arcade/run/bonuses.gd) applique la réparation. [scoring.gd](../arcade/run/scoring.gd) augmente le combo avant de calculer les points, puis émet `event_happened`.
4. [run_events.gd](../ui/arcade/run_events.gd) présente le gain et choisit quand faire jouer le son. [race_hud.gd](../ui/arcade/race_hud.gd) actualise les compteurs à partir de la course.

Pour modifier les points, commencer à l’étape 3. Pour changer le texte, ouvrir [event_captions.gd](../ui/arcade/event_captions.gd). Pour changer le modèle 3D, voir [pickup_meshes.gd](../view/items/pickup_meshes.gd).

## Responsabilités dans la simulation

Chaque bus possède une instance de `Run`. Elle expose l’état lu par le jeu, initialise les contrôleurs de [arcade/run/](../arcade/run/) et ordonne les phases. Un contrôleur garde les compteurs de sa spécialité et retrouve la course par une référence faible. Il peut ainsi disparaître avec la partie, y compris après un retour au garage.

| Question | Fichiers à ouvrir |
| --- | --- |
| Qui avance pendant le départ, un crash ou le freinage final ? | [cinematics.gd](../arcade/run/cinematics.gd) |
| Comment sont combinées les commandes des deux joueurs ? | [coop_run.gd](../arcade/coop_run.gd) pour les entrées, [driving.gd](../arcade/run/driving.gd) pour le déplacement commun, [coop_contact.gd](../arcade/coop_contact.gd) pour le contact entre bus |
| Comment un bus tourne, glisse ou esquive ? | [motion.gd](../arcade/run/motion.gd) |
| Où changent les tours, la difficulté et le paysage ? | [route.gd](../arcade/run/route.gd) pour la progression, [road.gd](../arcade/road.gd) pour le tracé en mètres |
| Qui déclenche les combats ? | [encounters.gd](../arcade/run/encounters.gd) pour le calendrier et les transitions, [bosses/](../arcade/bosses/) pour chaque adversaire |
| Comment le second pilote revient au quai ? | [stops.gd](../arcade/run/stops.gd) pour les manœuvres et [passengers.gd](../arcade/passengers.gd) pour les passagers |
| Où sont traités les dégâts et protections ? | [damage.gd](../arcade/run/damage.gd) et [bonuses.gd](../arcade/run/bonuses.gd) |
| Comment les sorts s’enchaînent-ils ? | [spells.gd](../arcade/run/spells.gd) pour la file, [magnet.gd](../arcade/run/magnet.gd) pour la répartition des prises et [transport.gd](../arcade/run/transport.gd) pour les téléportations et la soucoupe |
| Quand une figure devient une récompense ? | [jumps.gd](../arcade/run/jumps.gd) pour le vol et AIRSTYLE, [scoring.gd](../arcade/run/scoring.gd) pour les points |

### Ordre d’un pas de conduite

`Run.step()` découpe le temps pour limiter le déplacement entre deux contrôles de collision. Les attaques partent des positions du sous-pas précédent. La conduite calcule ensuite la vitesse commune et les placements, puis résout le contact éventuel entre les bus. Le partenaire teste les objets dans le nouveau repère avant le pilote de la route. Le trafic avance une fois pour les deux. Les téléportations demandées pendant les contacts attendent la fin du sous-pas.

En coop, `world_driver()` désigne le bus qui possède les objets, le trafic et le boss. Un relais recalcule leurs positions relatives en gardant leurs positions dans le monde. Chaque joueur conserve sa vie, son score et ses objets déjà franchis. Le [réseau](../arcade/coop_session.gd) rejoue les mêmes commandes que la coop locale.

### Pouvoirs en série

[spells.gd](../arcade/run/spells.gd) retire la charge de la file dès le lancement. Le double saut laisse sa seconde impulsion en tête. Les appuis reçus entre deux pas conservent chacun l’état du frein du pilote et sont rejoués dans l’ordre, un par pas.

Les tirs de `Run.attack_spells` avancent dans l’ordre de lancement. [epic_spell.gd](../arcade/epic_spell.gd) suit une durée par invocation et par pilote dans `Run.epics`. [jumps.gd](../arcade/run/jumps.gd) gère la trajectoire du saut ou du ballon depuis la hauteur courante. L’expiration de ces effets ne modifie pas la file.

### Sauvegardes

[race_saves.gd](../ui/arcade/race_saves.gd) repère la fin de la scène de victoire et les tours multiples de dix après Gwen. [arcade.gd](../arcade.gd) attend la fin du pas de simulation et le rafraîchissement des deux bus avant d’enregistrer le checkpoint. [run_store.gd](../ui/run_store.gd) remplace le fichier solo ou coop du profil par renommage. Les sauvegardes manuelles antérieures restent lisibles.

Le chargement marque la course comme reprise jusqu’au prochain départ. Pour une course partagée, [world_scores.gd](../online/world_scores.gd) conserve le ticket en mémoire et transmet la référence aléatoire du checkpoint après son écriture. Le [serveur](../leaderboard/README.md#participation-et-limites) utilise cette référence pour associer un nouveau ticket au temps déjà validé et au classement avec reprise.

[run_snapshot.gd](../arcade/run_snapshot.gd) écrit les champs des contrôleurs avec les noms historiques à la racine de l’état du pilote. Deux contrôleurs ne peuvent donc pas employer le même nom pour des champs enregistrés. Pour un nouvel état persistant, prévoir une valeur de reprise pour les anciennes parties et vérifier le trajet sauvegarde → reprise → pas suivant. Les références faibles et les demandes de téléportation du sous-pas en cours sont exclues.

## Interface, rendu et audio

- Dans [ui/arcade/](../ui/arcade/), `menu.gd` gère les pages et le focus, `garage.gd` la sélection du bus et `coop.gd` les pilotes locaux. `race_scores.gd` gère la signature des résultats et `race_saves.gd` l’état visuel et sonore à restaurer.
- Dans [view/](../view/), `coach_stage.gd` assemble le bus, `coach_pose.gd` l’oriente et `coach_camera.gd` choisit le cadre. Le suivi en course et la sortie des boss ont chacun leur calcul de caméra.
- Dans [view/biomes/](../view/biomes/), `road_section.gd` répartit la construction de la chaussée, du sol et des panneaux sur plusieurs images. `population.gd` choisit le paysage et les scripts `*_population.gd` placent les modèles sur une parcelle commune.
- Dans [audio/](../audio/), `arcade_audio.gd` pilote les lecteurs et les boucles. `effect_player.gd` sélectionne les échantillons, le volume et la hauteur des sons ponctuels.

### Préparer le rendu avant de jouer

[Le chargement](../ui/startup.gd) décode les grands modèles et textures indépendants en parallèle. Il conserve les références jusqu’au chargement de la scène. Pendant la construction du décor et des variantes d’obstacles, les cœurs disponibles calculent les pigments et coordonnées UV de la flotte. [La préparation des peintures](../view/painted_mesh.gd) confie à chaque tâche les tableaux d’une seule surface. Le fil principal lit les maillages, attend les tâches et installe les copies peintes. Une fermeture en cours de chargement attend aussi la fin des calculs.

Les boucles de préparation [rendent la main à l’affiche](../view/loading_budget.gd) en fonction du temps écoulé. Le hangar, le garage, le cockpit et la pochette du classement sont dessinés avant la sélection du profil. [La vue de préparation](../view/start_preview.gd) ajuste la taille des groupes de modèles selon la durée du dessin précédent. Chaque groupe doit être dessiné avec toutes les combinaisons d’éclairage du moteur. Pour ajouter un effet, utiliser son vrai maillage et ses matériaux de course, avec le même type de lot et les mêmes attributs de sommet. Une nouvelle teinte seule ne demande pas un dessin supplémentaire.

Les exports utilisent le cache de shaders de Godot et le cache de pipelines quand le pilote le permet. Le prérendu reste nécessaire à chaque lancement, en particulier en OpenGL. Les installateurs démarrent le nouvel exécutable avec `--headless --quit -- --prepare-graphics-cache` avant la relance graphique. [Le contrôle de version](../updates/graphics_cache.gd) utilise `user://graphics-cache.version` et retire uniquement les binaires reconnus dans `user://shader_cache` et `user://vulkan`. Il passe aussi au premier démarrage graphique après un remplacement manuel. Dans ce cas, Godot a déjà initialisé le périphérique. Les caches système du pilote restent sous son contrôle.

## Reproduire les vérifications

Les [mesures des ombres et du chargement des décors](performances-ombres.md) détaillent le réglage des cascades et les parcours de comparaison sur les neuf paysages.

Depuis la racine, avec Godot Standard 4.8 installé et `GODOT_BIN` défini comme dans le [guide de développement](../AGENTS.md#lancer-le-projet), importer les ressources puis choisir les suites utiles.

```sh
"$GODOT_BIN" --headless --import
sh tests/run_headless.sh run_contracts run_snapshot coop_run
sh tests/run_headless.sh road_items road_bonuses race_feedback scene_smoke
```

Sans argument, `sh tests/run_headless.sh` exécute toutes les suites autonomes de la CI. Le lanceur signale aussi les erreurs que Godot écrit dans le journal en quittant avec un code de succès. Les grands scénarios se lancent depuis leur script de premier niveau, par exemple [tests/scene_smoke.gd](../tests/scene_smoke.gd). Leurs vérifications détaillées sont rangées dans le dossier du même nom.

Les contrôles graphiques demandent une fenêtre. Pour un changement de décor, vérifier les deux moteurs.

```sh
"$GODOT_BIN" --rendering-method forward_plus --script res://tests/biome_scenery.gd
"$GODOT_BIN" --rendering-method gl_compatibility --script res://tests/biome_scenery.gd
```

Le [tableau des tests](../AGENTS.md#choisir-les-tests) précise quels parcours essayer selon la modification.

Pour contrôler la couverture des shaders, lancer la suite graphique de démarrage sur les deux moteurs. Deux passages avec `--verbose` permettent de comparer les messages `Shader cache miss` quand Godot les émet. Le parcours des boss contrôle les compilations au dessin sur Forward+. OpenGL ne fournit pas ces compteurs.

```sh
"$GODOT_BIN" --verbose --rendering-method forward_plus --script res://tests/startup.gd
"$GODOT_BIN" --rendering-method gl_compatibility --script res://tests/startup.gd
"$GODOT_BIN" --rendering-method forward_plus --disable-vsync --fixed-fps 60 --audio-driver Dummy --script res://tests/solo_start_profile.gd -- --bosses
sh tests/run_headless.sh game_updates
```
