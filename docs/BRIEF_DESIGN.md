# Brief : designer des bâtiments de Build-it

Ce document s'adresse à un assistant (Claude) chargé **uniquement du design visuel des bâtiments**. Le reste du jeu (gameplay, interface, économie) est développé en parallèle par quelqu'un d'autre : ne pas y toucher.

---

## 1. Le jeu en deux mots

Build-it est un jeu mobile de gestion de parc d'attractions en **2D isométrique**, fait avec **Godot 4.7** (GDScript). Il n'y a **aucune image** pour les bâtiments : chacun est **dessiné en code** (polygones, lignes, cercles) par le module `scripts/world/building_art.gd`, et animé quand il fonctionne.

Le but est d'avoir des bâtiments **cohérents entre eux, lisibles sur un écran de téléphone, détaillés et vivants**, dans un style « jouet / cartoon isométrique » propre (pensez à *Two Point*, *Parkitect*, *Pocket City*).

## 2. Ton périmètre

**Tu peux modifier :**
- `scripts/world/building_art.gd` : c'est ton terrain de jeu principal.
- Dans `scripts/data/catalog.gd`, **uniquement** les champs visuels d'un bâtiment existant : `color`, `accent`, `art`, `height`.
- `tests/gallery.gd` et `tools/render_gallery.ps1`, pour améliorer tes outils de vérification.
- `docs/BRIEF_DESIGN.md`, pour noter tes conventions.

**Tu ne dois pas modifier :** le gameplay, les coûts, les capacités, les ids, les tailles (`size`), l'interface (`scripts/ui/`), la sauvegarde, les visiteurs, le personnel, la caméra. Si un changement de design en demande un ailleurs, **décris-le dans ton compte rendu** au lieu de le faire.

**Ne change pas la signature** de `BuildingArt.draw(...)`, ni la constante `ALWAYS_ANIMATED` (tu peux y ajouter des styles), ni la valeur renvoyée par `draw()` : c'est la hauteur du sommet en pixels, utilisée pour placer les étiquettes « EN PANNE », etc.

## 3. Comment fonctionne le dessin

### Repères
- **Monde** `(u, v, h)` : `u` et `v` en cases sur l'emprise posée, `h` en pixels vers le haut. `p(u, v, h)` donne la position à l'écran.
  - +1 case sur `u` = `(32, 16)` px (vers le bas-droite)
  - +1 case sur `v` = `(-32, 16)` px (vers le bas-gauche)
  - Un cercle de rayon 1 case = une ellipse de 45 × 23 px à l'écran.
- **Local** `(a, b, h)` : `a` = largeur (`0.._w`), `b` = profondeur (`0.._dp`). **La façade (entrée, porte, comptoir, gare) est toujours en `b = _dp`.** `lp(a, b, h)` convertit en position écran **en tenant compte de l'orientation**.

**Règle d'or : dessine toujours en coordonnées locales** (`lp`, `box`, `gable`, `cylinder`, `ellipse`, `face_b`, `face_a`…), façade côté `b = _dp`. Le bâtiment s'oriente alors tout seul dans les 4 directions (`_rot` = 0..3).

### Orientation et faces visibles
La caméra ne voit que les faces tournées vers +u et +v. Avant de dessiner un détail sur une face verticale (porte, fenêtre, enseigne murale), teste la face avec `face_visible(Vector2i(0, 1))` (façade), `Vector2i(1, 0)` (côté droit local), `Vector2i(-1, 0)` (côté gauche local) ou `Vector2i(0, -1)` (arrière). Sinon le détail apparaît « à travers » le mur.

Quand plusieurs objets se recouvrent dans un même bâtiment (voitures, tours de château, nacelles), **trie-les de l'arrière vers l'avant**, par `lw(a, b).x + lw(a, b).y` croissant. Les exemples sont dans `_bumper()` et `_castle()`.

### Boîte à outils (déjà dans `building_art.gd`)
| Fonction | Rôle |
|---|---|
| `box(a0, b0, a1, b1, h0, h1, col)` | pavé, faces visibles en dégradé |
| `gable(...)` / `pyramid(...)` | toit à deux pans (avec tuiles) / en pyramide |
| `cylinder`, `disc`, `ring`, `ellipse` | formes rondes (centre en local) |
| `cone(..., col, col2, spin, n, bulbs)` | toit de manège rayé, festons, ampoules |
| `face_b`, `face_a` | quadrilatère plaqué sur une face verticale |
| `window_b`, `window_a` | fenêtre encadrée avec appui |
| `plaza(col)` | dallage au sol sous le bâtiment |
| `fence(h, col)` | barrière sur les bords visibles |
| `bulbs(a, b, n)` | guirlande d'ampoules qui clignotent |
| `sign_board(pos, size)` | enseigne avec l'icône du bâtiment |
| `person(pos, col)` | petit visiteur |
| `poly`, `gpoly` (dégradé), `line`, `dot`, `outline` | bas niveau |

Variables disponibles dans un style : `_d` (BuildingData : `color`, `accent`, `id`, `icon`…), `_w`, `_dp`, `_t` (temps en s, pour animer), `_on` (l'attraction tourne), `_rot`.

Un style = une fonction `static func _nom() -> float`, branchée dans le `match d.art` de `draw()`. Plusieurs bâtiments peuvent partager un style et se différencier par leurs couleurs, ou par `_d.id` à l'intérieur du style (voir `_gazebo()` pour le kiosque à musique).

### Liste des bâtiments (id | nom | style)
Attractions : carousel | Manège | carousel · teacups | Tasses | cups · bumper_cars | Autos-tamponneuses | bumper · mini_train | Petit train | train · balloon_ride | Montgolfières | balloons_ride · bumper_boats | Bateaux tamponneurs | boats · ferris_wheel | Grande roue | wheel · swing_ride | Chaises volantes | swings · haunted_house | Maison hantée | castle · cinema4d | Cinéma 4D | cinema · log_flume | Rivière sauvage | flume · kids_kingdom | Royaume des petits | castle · observation_tower | Tour panoramique | observation · giant_wheel | Roue géante | wheel · pirate_ship | Bateau pirate | ship · twister | Toupie infernale | cups · wild_mouse | Souris folle | coaster · coaster | Montagnes russes | coaster · drop_tower | Chute libre | tower · looping | Grand huit looping | looping · water_slides | Toboggans aquatiques | slides · catapult | Catapulte | tower · hyper_coaster | Hyper coaster | coaster

Commerces : hotdog, pizza, icecream, crepes, drinks, coffee, smoothie, balloons, souvenirs, candy, photo | stall · burger, restaurant, food_court, gastro, lounge, mega_drinks, toy_store, official_store, mall | house

Services : toilets, restrooms, first_aid | house · bench | bench · gazebo, bandstand | gazebo · bin, big_bin | bin

Décor : tree | tree · hedge | hedge · flowers | flowers · lamp | lamp · palm | palm · fountain, grand_fountain | fountain · flower_arch | arch · pond | pond · statue | statue · zen_garden | garden

## 4. Direction artistique

- **Lumière** venant de la gauche : face +v (avant-gauche) à moyennement foncée (`darkened(0.1..0.3)`), face +u (avant-droite) plus foncée (`darkened(0.3..0.5)`), dessus le plus clair. `wbox` le fait déjà : garde cette logique pour tout ce que tu dessines.
- **Contours** fins et plus foncés (`darkened(0.45)`) sur les arêtes du haut. Pas de noir pur.
- **Palette** : couleurs vives mais pas fluo. `_d.color` = couleur principale, `_d.accent` = couleur secondaire (toits, rayures, détails). Blanc cassé `#fdfdfd` pour les encadrements.
- **Échelle** : un visiteur fait environ 12 px de haut, une porte environ 13-15 px. Garde ces proportions.
- **Base** : attractions et commerces posés sur `plaza()`. Le décor est posé sur l'herbe.
- **Lisibilité mobile** : chaque bâtiment doit se reconnaître à sa **silhouette** à zoom 0,6. Les détails fins servent au zoom 1,5 et plus.
- **Vie** : animer avec `_t` (eau, lumières, fumée, nacelles). Une attraction à l'arrêt (`_on == false`) doit avoir une pose de repos crédible.

## 5. Pistes prioritaires

1. **Différencier les commerces « house »** : aujourd'hui burger, restaurant, food court, gastro, lounge, boutiques, toilettes et infirmerie se ressemblent. Donne à chacun une identité par `_d.id` : terrasse avec parasols, grande vitrine, néon, croix rouge, toit plat moderne pour le mall, enseigne géante pour le burger…
2. **Différencier les stands** : produits spécifiques sur le comptoir (glaces, pizzas, ballons qui flottent au-dessus du stand Ballons, appareil photo…).
3. **Montagnes russes** : wagons plus lisibles (avant arrondi, sièges), rails plus « métal », gare plus soignée. Tracé différent pour `wild_mouse` (virages serrés) et `hyper_coaster` (grande chute).
4. **Chute libre / Catapulte** : silhouettes distinctes. La catapulte a deux tours et un pod propulsé.
5. **Châteaux** : `kids_kingdom` doit être joyeux (couleurs pastel, toboggan, drapeaux), `haunted_house` lugubre (arbre mort, fenêtres qui clignotent, chauves-souris).
6. **Décor** : variantes d'arbres (2 ou 3 formes, tirées au hasard selon la position `_o`), fleurs plus riches, lampadaire avec halo la nuit…
7. **Cohérence d'ensemble** : épaisseurs de trait, tailles des enseignes, hauteur des murs.

## 6. Méthode de travail

1. **Regarde l'état actuel** : `.\tools\render_gallery.ps1`. Les captures arrivent dans `gallery_out\`. Ouvre-les et regarde-les vraiment.
2. **Travaille un bâtiment (ou un style) à la fois.**
3. **Vérifie en gros plan dans les 4 orientations** : `.\tools\render_gallery.ps1 -Only restaurant,burger -NoOpen`, puis lis les PNG de `gallery_out\gros_plans\`. Contrôle que :
   - la façade est bien côté chemin dans les 4 orientations ;
   - aucun détail n'apparaît sur une face cachée ;
   - rien ne déborde de l'emprise de plus d'une demi-case (sauf toits, auvents, cimes) ;
   - l'animation a l'air juste (avec `-Stopped` pour la pose de repos).
4. **Vérifie que rien n'est cassé** avant chaque commit :
   `godot --headless --path . res://tests/smoke_test.tscn` doit afficher `SMOKE OK`.
   Une erreur GDScript dans `building_art.gd` empêche tout le jeu de démarrer, donc ne saute pas ce test.
5. **Performance** : un bâtiment ne doit pas dépasser environ 150 appels de dessin. Pas de boucles géantes ni de `load()` dans les fonctions de dessin. Ces fonctions sont appelées à chaque image pour les attractions en marche.

GDScript : Godot est configuré pour traiter certains avertissements comme des erreurs. **Type explicitement** les variables qui reçoivent un Variant, par exemple `var col: Color = tableau[i]` ou `var q: Vector2 = lambda.call(...)`, et pas `:=`.

## 7. Git

- Travaille sur la branche **`design-assets`** (`git checkout -b design-assets`) et pousse-la. Le développement du jeu continue sur `main`. Comme tu ne touches presque qu'à `building_art.gd`, la fusion sera simple.
- Fais des petits commits par bâtiment ou par style, avec des messages en français (« Design : terrasse et parasols pour le restaurant »).
- Ne commite jamais `gallery_out/` (déjà ignoré).

## 8. Compte rendu attendu à la fin de chaque session

- La liste des bâtiments retravaillés, avec 1 ou 2 captures avant/après.
- Ce que tu proposes de changer hors de ton périmètre, s'il y a lieu (ex. « le bloc sanitaire mériterait une taille 2×1 »).
- Les pistes pour la session suivante.

## 9. Conventions ajoutées (session design du 30/11/2026)

- **Outils partagés** dans `building_art.gd` : `walls`, `flat_roof`, `shed_roof`, `door_b`, `shopfront_b`, `awning_b`, `side_windows`, `parasol`, `planter`, `cross_top/b/a`, `shop_sign`, `wc_picto`, `frustum`, `dome`, `star`, `world_normal`, `face_dark`, `_seed`.
- **Commerces « house »** : `_house()` aiguille par `_d.id` vers une fonction par bâtiment (`_burger`, `_restaurant`…). Les ids inconnus (dont le cinéma) gardent `_house_classic()`.
- **Éléments devant la façade** (terrasse, cornet géant…) : quand la façade est cachée, on les dessine *avant* le bâtiment, sinon *après*.
- **Enseigne** : `shop_sign()` la met sur la façade si elle est visible, sinon au sommet du toit. Un emblème géant (burger, étoile, croix) peut la remplacer.
- **Stands** : `_stall_goods` (comptoir), `_stall_extra` (au sol, coin avant droit), `_stall_top` (au-dessus de l'auvent).
- **Variantes de décor** : `_seed()` donne un nombre stable selon l'emplacement (formes d'arbres, palettes de fleurs).
- **Galerie** : les gros plans démolissent la rangée précédente, on peut donc demander autant d'ids qu'on veut.
