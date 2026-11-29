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
| Déplacer la caméra | glisser 1 doigt (2 doigts en mode chemin/bulldozer) | clic-glisser |
| Zoomer | pincer | molette |
| Placer un bâtiment | toucher pour positionner, toucher à nouveau pour construire | idem au clic |
| Tracer un chemin / détruire | glisser | clic-glisser |
| Infos d'un bâtiment | toucher le bâtiment | clic |

## Contenu (v0.3)

**Construction**
- **Chemins** à 10 $ la case. Les visiteurs ne marchent que dessus et entrent par la case rouge.
- **18 bâtiments** en 4 onglets :
  - Attractions (7) : manège, tasses, autos-tamponneuses, grande roue, maison hantée, montagnes russes, chute libre.
  - Boutiques (4) : hot-dog, boissons, glacier, restaurant.
  - Services (3) : toilettes, banc, poubelle.
  - Décor (4) : arbre, fleurs, fontaine, statue.
- **Déblocages** : les plus gros bâtiments demandent un niveau de popularité minimum.

**Visiteurs**
- 4 besoins qui augmentent avec le temps : **faim, soif, toilettes, fatigue**. Un besoin non satisfait fait baisser le bonheur, puis le visiteur se plaint.
- Ils choisissent leur destination selon leurs envies, leurs besoins, ce qu'ils ont déjà fait et le rapport qualité/prix.
- Après la nourriture ou une boisson, ils gardent un déchet. Sans **poubelle** à proximité, ils le jettent par terre. Les chemins sales rendent les visiteurs malheureux et font baisser la **propreté**.
- **Avis des visiteurs** dans le panneau Parc : les plaintes les plus fréquentes, pour savoir quoi construire.

**Gestion**
- **Usure et pannes** : chaque cycle use les attractions. En dessous de 60 % d'état, elles peuvent tomber en panne. On peut réparer à la main (payant) ou embaucher des mécaniciens.
- **Personnel** avec salaires journaliers :
  - **agents d'entretien** : ramassent les déchets ;
  - **mécaniciens** : réparent les pannes en priorité, puis entretiennent les attractions usées.
- **Prix** réglables : entrée du parc et ticket de chaque bâtiment. Trop cher, les visiteurs boudent et se plaignent.
- **Popularité** = 45 % bonheur moyen + 30 % attractions (un doublon compte moitié) + 10 % décor + 15 % propreté, avec une pénalité si l'entrée est trop chère. Elle fixe le flux et la capacité de visiteurs.
- **Finances** par catégorie, aujourd'hui et hier : entrées, tickets, boutiques, entretien, salaires, réparations.

**Progression**
- **15 objectifs** qui servent de tutoriel puis de campagne, chacun récompensé en argent. Le dernier (« Parc légendaire » : 120 visiteurs et 85 de popularité) déclenche la victoire, puis la partie continue en jeu libre.
- **Gains hors-ligne** : en revenant dans le jeu, on touche 10 % du bénéfice de la veille par minute d'absence, plafonné à 2 h.
- **Sauvegarde** automatique (chaque jour de jeu et quand l'appli passe en arrière-plan) et manuelle. Elle contient le parc, le personnel, les déchets, l'état des attractions et les objectifs. Le Menu propose aussi une nouvelle partie.

![Panneau du parc](docs/screenshot_parc.png)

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
  camera/touch_camera.gd         Pan / pinch-zoom, détection tap vs glisser
  build/build_controller.gd      Modes : placer, chemin, bulldozer
  save/save_game.gd              Sauvegarde / chargement JSON (écriture atomique)
  ui/hud.gd                      Interface en code : barres, onglets, panneaux, dialogues
assets/tiles/ground_atlas.png    Tuiles iso placeholder 64×32
tools/gen_placeholder_tiles.py   Régénère l'atlas placeholder (Python + Pillow)
tests/smoke_test.tscn            Simule 5 jours de parc et vérifie tous les systèmes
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

## Ce qu'il reste pour une version publiable

- [ ] Vrais sprites iso (sol, bâtiments, visiteurs animés)
- [ ] Sons et musique
- [ ] Rotation des bâtiments
- [ ] Équilibrage sur de vraies parties (courbe d'argent, rythme des déblocages)
- [ ] Export Android + icône/écran de démarrage + fiche Play Store
- [ ] Pub récompensée (ex. doubler les gains hors-ligne)
