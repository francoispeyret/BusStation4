# Pile à l’heure · Bande-annonce de Bus Station 4

[Voir le film de 1 min 30](media/pile-a-l-heure/pile-a-l-heure-v2.mp4) · [Feuilleter le storyboard illustré](media/pile-a-l-heure/storyboard-v2.pdf) · [Télécharger le découpage en CSV](media/pile-a-l-heure/decoupage-v2.csv)

Au premier arrêt, les voyageurs montent dans l’Alpin. Quand on retrouve le quai à la fin, c’est le Lagon jaune du joueur qui vient les chercher. Entre ces deux plans, on passe du plaisir de rouler à deux à la difficulté d’enchaîner huit figures au-dessus du trafic.

[![Le mouton géant domine le bus et les moulins des collines, à la seizième seconde](media/pile-a-l-heure/mouton-geant.jpg)](media/pile-a-l-heure/pile-a-l-heure-v2.mp4)

Pour lire le film si GitHub affiche uniquement sa taille, ouvrir le MP4 puis choisir **Download raw file**.

## Découpage de la V2

Les 30 vignettes du storyboard correspondent aux 30 lignes du CSV. Une vignette peut regrouper plusieurs cadrages. Les bornes du CSV sont en heures, minutes, secondes et images à 30 i/s. La première image porte le numéro 0 et la borne de fin est exclue.

| Temps | Images | Ce qu’on voit et entend |
| --- | ---: | --- |
| 0:00 – 0:08 | 0–239 | Les phares de l’Alpin, la route à l’aube, le quai et la montée des voyageurs. Départ une seconde avant la basse. |
| 0:08 – 0:12 | 240–359 | Première partie à deux. L’Alpin et l’Écolier roulent de part et d’autre des cônes. |
| 0:12 – 0:24 | 360–719 | Le mouton géant sur la colline, le bernard-l’hermite et son phare, puis douze temps pour le saut de la baleine. |
| 0:24 – 0:32 | 720–959 | Sur la plage, la Licorne saute à droite. À 0:28, l’ULTRA Mouton ouvre la route aux deux bus. |
| 0:32 – 0:40 | 960–1199 | Le fennec géant dort dans le désert. À 0:34, la tornade de l’ULTRA Fennec emporte les obstacles. Gros plan sur la roue du Dragster. |
| 0:40 – 0:48 | 1200–1439 | La roue laisse place à la scie de Gwen. Un boss par mesure, avec le Taxi à 0:42, l’araignée à 0:44 et la soucoupe à 0:46. |
| 0:48 – 0:58 | 1440–1739 | Sauts décalés à deux sur la neige. À 0:53, les ballons soulèvent l’Alpin au-dessus du barrage. Le chat endormi annonce la pause. |
| 0:58 – 1:10 | 1740–2099 | Cabine, garage et hangar. La caméra suit le passage d’un lieu à l’autre pendant la pause musicale. |
| 1:10 – 1:18,5 | 2100–2354 | Le Lagon affronte le barrage du canyon. Premier saut à 1:11. Reprise à 1:12, huit figures sur la plage et ULTRA Mouton à 1:17. |
| 1:18,5 – 1:26 | 2355–2579 | Double saut à deux sur le pont. Vue de profil sur le phare à 1:22,5 puis retour au quai à 1:24. |
| 1:26 – 1:30 | 2580–2699 | Dernier accent sur le logo Bus Station 4. La mention **wishlist on steam** apparaît juste en dessous. Fondu au noir. |

La V2 remplace le cerf par le mouton géant et Brice par le Taxi. Les ULTRA Mouton et Fennec prennent la place du GIGA Aigle. La coop revient quatre fois, pour un total de **20 secondes**.

## Du garage au défi final

À **1:01**, le joueur ouvre le talent AIRSTYLE au garage. Il rejoint le hangar à **1:02,5** et choisit le Lagon. Les trois modifications tombent chacune à trois temps d’intervalle.

| Choix | Application | Résultat |
| --- | --- | --- |
| Peinture | 1:05,5 | Carrosserie jaune |
| Roues | 1:07 | Nautile |
| Autocollants | 1:08,5 | Cocotiers |

Le défi réutilise cette configuration, soit les indices `(4, 8, 1)` dans cet ordre. Sur la plage, le joueur combine le ressort et le double saut. Les commandes de rotation partent toutes les 15 images, de l’image 2160 à l’image 2265. À l’image 2220, la seconde impulsion prolonge le vol. Le plan reste continu jusqu’à la réception pour montrer la progression du compteur **AIRSTYLE × 8** et la récompense.

## Captures dans Godot

Le tournage utilise une copie de Bus Station 4 v0.122.2 sous Godot 4.8, avec le moteur de rendu Forward+. Les caméras et les entrées sont pilotées pour ces prises. Les panneaux, les figures, les effets de pouvoir et les compteurs viennent du jeu.

| Prise | Points d’entrée dans le projet |
| --- | --- |
| Travellings, géants et boss | [Plans](../view/trailer_shots.gd), [cadrage](../view/trailer_shot.gd), [route](../view/trailer_road.gd) et [boss](../view/trailer_boss.gd) |
| Deux bus sur la même route | [Simulation coop](../arcade/coop_run.gd) et [caméra commune](../view/road_view.gd) |
| ULTRA et AIRSTYLE | [Effets des pouvoirs](../arcade/epic_spell.gd) et [sauts, rotations et récompenses](../arcade/run/jumps.gd) |
| Déplacements et personnalisation | [Trajets entre les bâtiments](../ui/arcade/station_travel.gd) et [hangar](../ui/hangar/hangar_menu.gd) |
| Carton de fin | [Logo du jeu](../assets/busstation4-title.png) et [Quicksand Bold](../assets/fonts/Quicksand-Bold.ttf) |

La simulation avance par pas de 1/60 s, avec deux pas par image de gameplay. Les caméras de la bande-annonce ont leur propre durée. Les prises ont été rendues dans un viewport de 1280 × 720 avec anticrénelage MSAA 2×, puis assemblées hors du jeu. Les scripts temporaires de tournage et les images intermédiaires ne font pas partie du dossier de diffusion.

## Musique et synchronisation

La seule piste sonore est le morceau fourni pour le montage, **Watermello — Party Upbeat** (fichier `watermello-party-upbeat-upbeat-party-upbeat-music-party-488386.mp3`). Le dépôt contient la musique dans le film. Le MP3 source reste séparé. Aucune voix ni aucun bruitage du jeu n’ont été ajoutés.

- **Grille** — 120 BPM, soit 0,5 s ou 15 images par temps. Une mesure de quatre temps dure 2 s. Les principaux départs musicaux tombent à 0:08, 0:24, 0:40, 0:56 et 1:12.
- **Départ** — retirer 22 ms au début de la piste décodée à 44,1 kHz. Les positions musicales suivantes sont mesurées après ce réglage.
- **Raccord** — à 1:24 dans le film, reprendre la source à 1:42. Ce saut de 18 s, soit neuf mesures, place l’accent de 1:44 sur le logo à 1:26. Appliquer un fondu croisé de 90 ms juste avant le raccord.
- **Sortie** — conserver la résonance, puis atténuer la piste pendant la dernière seconde. Le fondu visuel occupe les 14 dernières images.

## Fichier de diffusion

Le MP4 du dépôt a été encodé directement depuis les 2 700 images du rendu. Il conserve la piste AAC de la V2 à l’identique. La vidéo est en H.264 High, 1280 × 720, 30 i/s, YUV 4:2:0, avec un encodage x264 CRF 21 et l’index MP4 en tête de fichier. Le son est en AAC-LC stéréo à 44,1 kHz.

Pour vérifier le décodage complet depuis la racine du dépôt avec FFmpeg et FFprobe, utiliser les commandes suivantes. Le flux vidéo doit compter 2 700 images pour 90 secondes.

```sh
film=docs/media/pile-a-l-heure/pile-a-l-heure-v2.mp4
ffprobe -v error -select_streams v:0 -count_frames \
  -show_entries stream=codec_name,width,height,r_frame_rate,nb_read_frames,duration "$film"
ffmpeg -v error -xerror -i "$film" -f null -
```

Le [film de 30 secondes](media/bande-annonce.mp4) reste disponible. La bande-annonce accessible dans les crédits du jeu conserve son propre montage et sa musique. Le dossier [docs/media](media/) est exclu de l’import Godot par [son fichier .gdignore](media/.gdignore).
