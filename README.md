# Bus Station 4

Conduite arcade en 3D avec **19 bus** et **9 biomes**. Jouez en solo ou en **coop à deux** (local ou LAN).

[**Télécharger**](https://github.com/francoispeyret/BusStation4/releases) (Windows, macOS, Linux) · [Bande-annonce (30 s)](docs/media/bande-annonce.mp4)

[![Voir la bande-annonce de Bus Station 4](docs/media/affiche.jpg)](docs/media/bande-annonce.mp4)

## Commandes au clavier

En coop sur un même clavier, J1 joue à gauche et J2 à droite. En solo ou en LAN, chaque pilote peut utiliser les deux ensembles de touches. Le pavé numérique offre une seconde touche pour chaque commande de J2.

| Action | J1 · AZERTY | J1 · QWERTY | J2 · Clavier droit | J2 · Pavé numérique |
| --- | :---: | :---: | :---: | :---: |
| Tourner à gauche | Q | A | ← | 4 |
| Tourner à droite | D | D | → | 6 |
| Ralentir | S | S | ↓ | 5 |
| Accélérer | Z | W | ↑ | 8 |
| Drift à gauche | A | Q | J | 7 |
| Drift à droite | E | E | L | 9 |
| Freiner | B | B | Entrée | Entrée |
| Lancer un sort | Espace | Espace | 0 | 0 |

Au premier lancement et après réinitialisation, J1 accélère avec la touche située au-dessus de S. Le jeu détecte la disposition active du clavier pour afficher **Z** sur AZERTY ou **W** sur QWERTY.

Un appui sur une touche de **drift** fait changer le bus d’une voie pour esquiver un obstacle.

Pour modifier une commande, ouvrez **Réglages → Clavier**, sélectionnez la touche à remplacer et appuyez sur la nouvelle touche. **Échap** annule la saisie. Le jeu refuse les touches déjà attribuées et réserve **P** et **Échap** à la pause en course. Vos choix sont enregistrés sur cet appareil. Pour retrouver les touches par défaut, réinitialisez le clavier dans le même onglet.

## Technique

**Godot Standard 4.7.2** · **GDScript** · **GL Compatibility**

Ouvrez [project.godot](project.godot) dans Godot et appuyez sur **F5**.

[Guide de développement](AGENTS.md) · [Simulation](arcade/run.gd) · [Exports](export_presets.cfg) · [GitHub Actions](.github/workflows/release.yml) · [Crédits](credits/)
