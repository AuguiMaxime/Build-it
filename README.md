# Build-it

Jeu mobile de gestion de parc d'attractions en **2D isométrique**, fait avec **Godot 4.7**.

Construis des attractions, trace des chemins, fixe le prix d'entrée. Plus les visiteurs repartent contents, plus le parc devient populaire. Plus il est populaire, plus il attire de monde, et plus tu gagnes d'argent à réinvestir.

![Capture du prototype](docs/screenshot.png)

## Lancer le projet

1. Ouvrir le dossier dans Godot 4.7 ou une version plus récente (Importer > `project.godot`).
2. F5 pour lancer la partie.

Sur PC, la souris simule le tactile : clic-glisser pour déplacer, molette pour zoomer.

### Contrôles

| Action | Mobile | PC |
|---|---|---|
| Déplacer la caméra | glisser 1 doigt (2 doigts en mode chemin/bulldozer) | clic-glisser, clic droit-glisser, ZQSD / flèches |
| Zoomer | pincer | molette |
| Placer un bâtiment | toucher pour poser, glisser pour ajuster, Pivoter, puis Construire | clic pour poser, glisser, R pour pivoter, puis Construire |
| Tracer un chemin / détruire | glisser | clic-glisser |
| Infos d'un bâtiment | toucher le bâtiment | clic |

## Contenu (v0.6)

**Principe** : les **attractions sont gratuites**, elles attirent du public et le rendent heureux. Ce sont les **stands et boutiques** qui rapportent l'argent, avec le prix d'entrée. Le but : un parc toujours plus grand, avec toujours plus de choses à gérer. On ne peut pas perdre, l'argent ne descend jamais sous 0.

**Construction**
- **64 bâtiments** en 7 catégories, avec des paliers de plus en plus chers et efficaces, débloqués par la popularité :
  - Familial (14) : du manège à la roue géante, en passant par les montgolfières, les bateaux tamponneurs, le cinéma 4D et la tour panoramique ;
  - Sensations (9) : du bateau pirate à l'hyper coaster, avec les toboggans aquatiques ;
  - Restauration (8) et Boissons (5) : du stand hot-dog au restaurant gastronomique ;
  - Boutiques (7) : des ballons à la galerie marchande ;
  - Services (8) : toilettes, bloc sanitaire, bancs, kiosques, kiosque à musique, infirmerie, poubelles ;
  - Décor (11) : de la haie à la fontaine monumentale.
- **Orientation** : au moment de poser un bâtiment, sa façade (porte, comptoir, gare…) se tourne automatiquement vers le chemin le plus proche. Le bouton **Pivoter** (ou la touche R) le tourne d'un quart de tour, et l'emprise pivote avec lui.
- **Bâtiments dessinés en code** (module `BuildingArt`), détaillés et animés : dalles au sol, dégradés, briques et tuiles, fenêtres encadrées, guirlandes lumineuses, poutres en treillis. Quand ils fonctionnent, le manège tourne, les wagons parcourent les rails, la nacelle de la chute libre monte et descend, les fontaines coulent…
- **Pose en deux temps** : on place le bâtiment, on l'ajuste en le glissant ou en touchant ailleurs, puis on valide avec **Construire**. Juste après, **Annuler la construction** rembourse tout pendant 12 s.
- **Déplacer** un bâtiment existant (gratuit) et l'**améliorer** jusqu'au niveau 3 : plus de places, plus d'attrait.
- **Achat de terrain** : on commence sur 2×2 parcelles et on en achète d'autres (8×8 cases chacune) pour agrandir le parc. Le prix augmente à chaque achat.
- **Fiche descriptive** au survol d'une carte (PC) ou pendant le placement (mobile).

**Visiteurs**
- 5 **profils** : famille, ado, gourmand, senior, touriste. Chacun a ses propres besoins (faim, soif, toilettes, fatigue), ses goûts (familial ou sensations), son envie d'acheter et son budget.
- Ils laissent des **avis façon Google**, écrits d'après leur journée : note de 1 à 5, attraction préférée, plaintes. Des bulles de commentaires apparaissent de temps en temps en jeu.

**Gestion**
- **10 jauges** : Divertissement, Variété, Restauration, Boissons, Confort, Propreté, Beauté, Fiabilité, Boutiques, Satisfaction. Chacune compare ce que propose le parc au nombre de visiteurs. La popularité (et la note en étoiles) est leur moyenne pondérée.
- **Tableau de bord** (bouton Stats) avec 3 onglets :
  - Jauges : avec « Ce qui manque à votre parc » (ex. « ~3 stands de boissons de plus ») et le prix d'entrée, comparé au « juste prix » calculé selon la qualité du parc ;
  - Finances : par catégorie, aujourd'hui et hier ;
  - Avis : note, répartition des notes, commentaires et plaintes.
- **Usure, pannes, personnel** (agents d'entretien, mécaniciens), **déchets et poubelles**.
- **Un parc qui tourne tout seul** : deux options activées par défaut, l'embauche automatique du personnel nécessaire et la réparation automatique des pannes. Une fois bien équipé, le parc reste stable. Le test `stability_test` le vérifie : 20 jours sans intervention, bénéfice et popularité constants.
- **22 objectifs** avec récompenses, jusqu'au « Parc légendaire », puis jeu libre. **Gains hors-ligne**, sauvegarde automatique.

**Caméra** : glisser pour déplacer, pincer ou molette pour zoomer. Sur PC : clic droit ou clic molette pour glisser dans tous les modes, ZQSD/WASD et flèches.

![Les bâtiments](docs/screenshot_batiments.png)
![Les 4 orientations](docs/screenshot_orientations.png)
![Tableau de bord](docs/screenshot_parc.png)
![Avis des visiteurs](docs/screenshot_avis.png)
![Achat de terrain](docs/screenshot_terrain.png)

## Architecture

```
scenes/main.tscn                 Scène principale (World, Camera, BuildController, HUD)
scripts/
  autoload/game_state.gd         Argent, popularité, jours, finances, plaintes (autoload "GameState")
  autoload/objectives.gd         Campagne d'objectifs + victoire (autoload "Objectives")
  data/building_data.gd          Resource décrivant un bâtiment (coût, taille, attrait…)
  data/catalog.gd                Liste des bâtiments + équilibrage
  world/iso_world.gd             Grille iso, chemins, A*, déchets, personnel, spawn, entretien
  world/building.gd              Bâtiment posé : file, cycles, usure/pannes, rendu placeholder
  world/visitor.gd               IA visiteur : choix, besoins, déchets, plaintes, humeur
  world/staff.gd                 Personnel : agents d'entretien, mécaniciens
  world/park_ratings.gd          Les 10 jauges du parc + conseils
  world/review_writer.gd         Génère les avis des visiteurs
  world/floating_text.gd         Textes "+5 $" qui s'envolent
  world/building_art.gd          Dessin procédural et animé de chaque bâtiment
  ui/ui_theme.gd                 Thème visuel (couleurs, police, icônes)
  camera/touch_camera.gd         Pan / pinch-zoom, détection tap vs glisser
  build/build_controller.gd      Modes : placer, chemin, bulldozer
  save/save_game.gd              Sauvegarde / chargement JSON (écriture atomique)
  ui/hud.gd                      Interface en code : barres, onglets, panneaux, dialogues
assets/tiles/ground_atlas.png    Tuiles iso placeholder 64×32
assets/fonts/                    Fredoka (OFL) + Material Icons (Apache 2.0)
tools/gen_placeholder_tiles.py   Régénère l'atlas placeholder (Python + Pillow)
tests/smoke_test.tscn            Simule 5 jours de parc et vérifie tous les systèmes
tests/stability_test.tscn        20 jours sans intervention : le parc doit rester stable
tests/gallery.tscn               Pose tous les bâtiments et prend des captures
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

## Publier sur Android (Google Play)

Tout est déjà réglé dans `export_presets.cfg` : format AAB, API 36, icônes adaptatives, paquet `com.auguimaxime.buildit`.

1. **Une fois** : dans Godot, *Éditeur > Gérer les modèles d'export*, télécharger les modèles 4.7. Puis dans *Éditeur > Paramètres de l'éditeur > Export > Android*, indiquer le SDK Android (installé avec Android Studio) et le JDK 17.
2. **Une fois** : `.\tools\build_android.ps1 -CreateKeystore` crée la clé de signature (à sauvegarder précieusement).
3. **À chaque version** : `.\tools\build_android.ps1`. Le numéro de version augmente tout seul, puis `build\build-it-vX.aab` est exporté.
4. Play Console : *Tests > Tests internes > Créer une version*, envoyer l'AAB.

Les visuels de la fiche Play Store sont dans `store/` (icône 512 et bannière 1024×500), générés par `tools/gen_icons.py`.

## Ce qu'il reste pour une version publiable

- [ ] Vrais sprites iso (sol, bâtiments, visiteurs animés)
- [ ] Sons et musique
- [ ] Rotation des bâtiments
- [ ] Équilibrage sur de vraies parties (courbe d'argent, rythme des déblocages)
- [ ] Export Android + icône/écran de démarrage + fiche Play Store
- [ ] Pub récompensée (ex. doubler les gains hors-ligne)
