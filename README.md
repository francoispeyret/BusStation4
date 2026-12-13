# Bus Station 4

Conduite arcade en 3D avec **19 bus** et **9 biomes**. Jouez en solo ou en **coop à deux** (local ou LAN).

[**Télécharger**](https://github.com/francoispeyret/BusStation4/releases) (Windows, macOS, Linux) · [Bande-annonce (30 s)](docs/media/bande-annonce.mp4)

[![Voir la bande-annonce de Bus Station 4](docs/media/affiche.jpg)](docs/media/bande-annonce.mp4)

## Technique

**Godot Standard 4.7.2** · **GDScript** · **GL Compatibility** par défaut ou **Forward+** en mode Ultra

Ouvrez [project.godot](project.godot) dans Godot et appuyez sur **F5**.

Dans **Réglages → Affichage → Mode de rendu**, choisissez **Ultra** pour activer les ombres de contact, l’éclairage indirect, les halos et les reflets. Redémarrez le jeu pour appliquer le choix. Le mode **Standard** reste disponible sur les machines moins puissantes. Si Ultra empêche le démarrage, lancez le jeu avec `--rendering-method gl_compatibility` puis sélectionnez **Standard**.

[Guide de développement](AGENTS.md) · [Simulation](arcade/run.gd) · [Exports](export_presets.cfg) · [GitHub Actions](.github/workflows/release.yml) · [Crédits](credits/)
