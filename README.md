# Build-it

Jeu mobile de gestion de parc d'attractions en **2D isométrique**, fait avec **Godot 4.5**.

Construis des attractions, trace des chemins, fixe le prix d'entrée. Plus les visiteurs repartent contents, plus le parc devient populaire. Plus il est populaire, plus il attire de monde, et plus tu gagnes d'argent à réinvestir.

![Capture du prototype](docs/screenshot.png)

## Lancer le projet

1. Ouvrir le dossier dans Godot 4.5 ou une version plus récente (Importer > `project.godot`).
2. F5 pour lancer la partie.

Sur PC, la souris simule le tactile : clic-glisser pour déplacer, molette pour zoomer.

### Contrôles

| Action | Mobile | PC |
|---|---|---|
| Déplacer la caméra | glisser 1 doigt (2 doigts en mode chemin/bulldozer) | clic-glisser |
| Zoomer | pincer | molette |
| Placer un bâtiment | toucher pour positionner, toucher à nouveau pour construire | idem au clic |
| Tracer un chemin / détruire | glisser | clic-glisser |
| Infos d'un bâtiment | toucher le bâtiment | clic |

## Boucle de jeu (v0.1)

- **Chemins** à 10 $ la case. Les visiteurs ne marchent que dessus et entrent par la case rouge.
- **Attractions** : elles ont une file d'attente, une capacité, une durée de cycle et un prix du ticket. Chacune apporte du bonheur.
- **Stands** (hot-dog, boissons) : ils calment la faim. Un visiteur affamé devient malheureux.
- **Décor** (arbres, fontaine) : il augmente la popularité.
- **Popularité** : elle tend vers une cible calculée à partir du bonheur moyen des visiteurs qui repartent (50 %), de l'attrait des attractions (35 %, un doublon compte moitié) et du décor (15 %). Un prix d'entrée au-dessus de 15 $ la fait baisser.
- **Flux de visiteurs** : la fréquence d'arrivée et la capacité du parc augmentent avec la popularité et diminuent avec le prix d'entrée.
- **Entretien** : chaque bâtiment coûte un montant par jour (1 jour = 60 s de jeu).
- **Déblocages** : les grosses attractions demandent un niveau minimum de popularité.
- **Prix des tickets** : réglables bâtiment par bâtiment depuis le panneau d'info. Au-dessus du prix conseillé, les visiteurs choisissent moins l'attraction. Au-delà de 1,5× ce prix, ils repartent plus grincheux, ce qui fait baisser la popularité. En dessous, l'attraction attire plus de monde mais rapporte moins par visiteur.
- **Sauvegarde** : automatique chaque jour de jeu et quand l'appli passe en arrière-plan, plus manuelle depuis le Menu. Elle est stockée dans `user://save.json` et rechargée au lancement. Le Menu permet aussi de lancer une nouvelle partie.

## Architecture

```
scenes/main.tscn                 Scène principale (World, Camera, BuildController, HUD)
scripts/
  autoload/game_state.gd         Argent, popularité, jours, vitesse (autoload "GameState")
  data/building_data.gd          Resource décrivant un bâtiment (coût, taille, attrait…)
  data/catalog.gd                Liste des bâtiments + équilibrage
  world/iso_world.gd             Grille iso (TileMapLayer), chemins, A*, spawn, entretien
  world/building.gd              Bâtiment posé : file d'attente, cycles, rendu placeholder
  world/visitor.gd               IA visiteur : choix, déplacement, besoins, humeur
  camera/touch_camera.gd         Pan / pinch-zoom, détection tap vs glisser
  build/build_controller.gd      Modes : placer, chemin, bulldozer
  save/save_game.gd              Sauvegarde / chargement JSON (écriture atomique)
  ui/hud.gd                      Interface construite en code (barres, menu, panneau d'info)
assets/tiles/ground_atlas.png    Tuiles iso placeholder 64×32
tools/gen_placeholder_tiles.py   Régénère l'atlas placeholder (Python + Pillow)
tests/smoke_test.tscn            Simule quelques jours de parc et vérifie que tout tourne
```

Quelques choix techniques :

- **Iso 2:1, tuiles 64×32**, `TileMapLayer` en `ISOMETRIC` / `DIAMOND_DOWN`.
- **Tri en profondeur** : bâtiments et visiteurs sont dans un `Node2D` avec `y_sort_enabled`. L'origine d'un bâtiment est la pointe basse de son emprise.
- **Pathfinding** : `AStarGrid2D` sur la grille. Seules les cases de chemin sont praticables.
- **Données découplées** : chaque bâtiment est une `BuildingData`. Pour ajouter une attraction, il suffit d'ajouter une entrée dans `catalog.gd`, sans autre code.

## Remplacer les placeholders par de vrais assets

- **Sol** : remplacer `assets/tiles/ground_atlas.png` par un atlas 64×32 par tuile, dans le même ordre : herbe, herbe variante, chemin, entrée.
- **Bâtiments** : renseigner `texture` dans la `BuildingData`. Le sprite remplace alors le bloc coloré. Le **bas-centre de l'image** doit tomber sur la **pointe basse** de l'emprise.
- Pipeline conseillé : prendre des modèles 3D low-poly (Kenney, Quaternius, en CC0), les rendre avec une caméra orthographique en angle iso, puis exporter des sprites. Le style reste cohérent, et on obtient facilement les 4 orientations et les animations.

## Test de fumée

```bash
godot --headless --path . res://tests/smoke_test.tscn
```

## Prochaines étapes

- [x] Sauvegarde / chargement (JSON dans `user://`)
- [x] Panneau d'info en touchant un bâtiment (prix du ticket réglable, stats)
- [ ] Rotation des bâtiments + prévisualisation pendant le glisser
- [ ] Besoins supplémentaires : soif, toilettes, fatigue (bancs)
- [ ] Personnel : agents d'entretien, mécaniciens (pannes)
- [ ] Propreté / poubelles
- [ ] Gains hors-ligne (idle) + pub récompensée
- [ ] Vrais sprites iso
- [ ] Export Android
