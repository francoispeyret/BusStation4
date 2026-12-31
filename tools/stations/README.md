# Abribus des seize paysages

Le jeu charge `view/stations.res`. La bibliothèque contient un abri par identifiant de `Rules.BIOMES` et un mât commun nommé `sign`. Les fichiers Blender et GLB restent hors du projet Godot.

## Reconstruire la bibliothèque

Depuis la racine du jeu, après l’import des ressources, utiliser Blender 5.1 et Godot 4.8. Les commandes suivantes créent une nouvelle copie de travail et remplacent la bibliothèque du jeu.

```sh
export GODOT_BIN="${GODOT_BIN:-godot}"
OUT="$(mktemp -d)"
blender -b --factory-startup --python-exit-code 1 --python tools/stations/build.py -- "$OUT"
"$GODOT_BIN" --headless --script res://tools/stations/bake.gd -- "$OUT/GLB"
sh tests/run_headless.sh bus_stops
```

Ouvrir `$OUT/Stations.blend` pour examiner les seize collections. Chaque repère parent déplace une station complète. Les maillages du banc et du panneau d’horaires sont séparés de la charpente. Les lampes sont suspendues ou intégrées à celle-ci. Le mât et son lettrage sont placés à part dans le jeu pour laisser le passage libre aux voyageurs.

## Modifier un abri

Les huit premiers paysages sont définis dans `campagne.py` et les huit suivants dans `lointains.py`. Les pièces communes viennent de `kit.py`. Une unité Blender vaut un mètre. Le sol du quai est à Z = 0 et la façade ouverte regarde vers −Y. Conserver une emprise de 4,50 × 2,42 m au maximum. Le jeu oriente chaque abri vers la voie et réserve l’autre moitié du quai à la descente.

Pour exporter une retouche manuelle en GLB, conserver les noms de groupes et de matériaux. Travailler à l’origine, sans parent, appliquer les transformations et exporter les maillages de l’abri avec leurs normales, en Y vertical. Exclure le mât et le texte BUS. Remplacer le GLB du paysage, puis relancer uniquement le convertisseur Godot et les tests. Reporter la retouche dans les scripts Python pour la conserver lors de la prochaine génération complète.

- `Paint_RRGGBB` fournit les teintes de sommet à `PaintedMesh.course`. Le jeu applique les pigments et l’atlas `oil_strokes.png` du parcours.
- `Light_RRGGBB` regroupe les foyers lumineux et les horaires rétroéclairés. Le matériau du parcours suit `fixture_light` et une lumière ponctuelle éclaire le quai.
- `Glass_RRGGBB` réutilise le shader des vitres de cabine avec la projection de la route et le brouillard activés pour les arrêts.
