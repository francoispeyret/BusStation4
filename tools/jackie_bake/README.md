# Jacky Tuning · Village, tour 50

`gang.glb` est l’export Blender des cinq véhicules vides, dans l’ordre défini par `ROOTS`.
Le convertisseur supprime le placement de présentation. Il conserve les pivots des roues, des ailerons et de la boule disco, les sorties de fumée et l’ancrage du lien. Les deux rangées partagent les mêmes maillages.

Depuis la racine du jeu, avec Godot 4.8, lancer les commandes suivantes après une modification du GLB.

```sh
godot --headless --script res://tools/jackie_bake/bake.gd
godot --headless --script res://tests/jackie_view.gd
godot --headless --script res://tests/boss_fx.gd
```

Le jeu utilise uniquement `view/jackie_models.res`. Le marqueur `.gdignore` écarte le GLB source de l’import et des exports. Pour vérifier visuellement le combat, lancer `godot --resolution 1920x1080 --disable-render-loop --fixed-fps 60 --script res://tests/jackie_view.gd -- /chemin/absolu/des/captures`. Les vues rapprochées déplacent la caméra du test uniquement. Les passants du décor sont masqués pour les captures.
