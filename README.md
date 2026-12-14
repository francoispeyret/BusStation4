# Bus Station 4

Conduite arcade en 3D avec **19 bus** et **9 biomes**. Jouez en solo ou en **coop à deux** (local ou LAN).

[**Télécharger**](https://github.com/francoispeyret/BusStation4/releases) (Windows, macOS, Linux) · [Bande-annonce (30 s)](docs/media/bande-annonce.mp4)

[![Voir la bande-annonce de Bus Station 4](docs/media/affiche.jpg)](docs/media/bande-annonce.mp4)

## Les géants de la ligne

Aux tours 5, 15, 25 et ainsi de suite, la caméra s’éloigne pour montrer un géant à mi-parcours. Gardez le volant pendant la traversée. Pour retrouver le premier géant, ouvrez **Crédits → 🗿 → Le Bélier · Collines**. Ce test démarre 225 m avant le bélier et ne modifie ni le classement ni les récompenses.

Pour ajouter une rencontre, déclarez son identifiant, son nom, son biome et son côté (−1 à gauche, +1 à droite) dans [le catalogue](arcade/giants.gd). Associez cet identifiant à son [décor](view/giants/scenery.gd) en suivant [l’exemple du pâturage](view/giants/ram_meadow.gd). Chaque décor définit la longueur de son approche et de sa sortie, le relief, les éléments de bord de route et son modèle animé. Le jeu parcourt le catalogue dans l’ordre et en déduit la liste des crédits.

## Technique

**Godot Standard 4.7.2** · **GDScript** · **GL Compatibility**

Ouvrez [project.godot](project.godot) dans Godot et appuyez sur **F5**.

[Guide de développement](AGENTS.md) · [Simulation](arcade/run.gd) · [Exports](export_presets.cfg) · [GitHub Actions](.github/workflows/release.yml) · [Crédits](credits/)
