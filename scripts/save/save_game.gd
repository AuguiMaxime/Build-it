class_name SaveGame
extends RefCounted
## Sauvegarde / chargement du parc en JSON dans user:// .
## Les visiteurs ne sont pas sauvegardés : au chargement, le parc se remplit à nouveau.

## Les tests utilisent un autre fichier pour ne jamais toucher à la vraie partie.
static var PATH := "user://save.json"
static var MISSION_PATH := "user://mission.json"
static var CREATIVE_PATH := "user://creative.json"

## Enclos de la version précédente (une espèce par enclos) -> [enclos, espèce]
const LEGACY_PENS := {
	"zoo_rabbits": [&"zoo_pen_2", &"rabbit"], "zoo_goats": [&"zoo_pen_2", &"goat"],
	"zoo_flamingos": [&"zoo_pen_3", &"flamingo"], "zoo_penguins": [&"zoo_pen_3", &"penguin"],
	"zoo_zebras": [&"zoo_pen_3", &"zebra"], "zoo_giraffes": [&"zoo_pen_4", &"giraffe"],
	"zoo_lions": [&"zoo_pen_4", &"lion"], "zoo_polar": [&"zoo_pen_4", &"polar"],
	"zoo_elephants": [&"zoo_pen_4", &"elephant"], "zoo_hippos": [&"zoo_pen_4", &"hippo"],
}
const VERSION := 3
## Les sauvegardes v1/v2 venaient d'une carte 40x40 (entrée en 20,39) :
## on décale tout pour l'aligner sur l'entrée de la nouvelle carte.
const OLD_ENTRANCE := Vector2i(20, 39)
const OFFLINE_CAP_MIN := 120.0 ## gains hors-ligne plafonnés à 2 h
const OFFLINE_RATE := 0.1 ## 10 % d'une journée de bénéfice par minute d'absence

## Rempli au chargement : gains hors-ligne versés (0 si aucun)
static var last_offline_gain := 0
static var last_offline_minutes := 0


## Fichier de la partie en cours (jeu libre ou mission)
static func current() -> String:
	return Progress.save_path()


static func exists(path := "") -> bool:
	return FileAccess.file_exists(path if path != "" else current())


## Mission enregistrée dans la sauvegarde de mission ("" si aucune)
static func saved_mission_id() -> String:
	if not FileAccess.file_exists(MISSION_PATH):
		return ""
	var data = JSON.parse_string(FileAccess.get_file_as_string(MISSION_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return ""
	return String(data.get("mission", ""))


## Infos rapides d'une sauvegarde pour le menu : {day, money, stars} ou {}
static func peek(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var st: Dictionary = data.get("state", {})
	return {"day": int(st.get("day", 1)), "money": int(st.get("money", 0)), "pop": float(st.get("popularity", 0))}


static func save(world: IsoWorld) -> bool:
	var paths := []
	for c in world.path_cells():
		paths.append([c.x, c.y])
	var buildings := []
	for b in world.buildings:
		buildings.append({
			"id": String(b.data.id),
			"x": b.origin.x,
			"y": b.origin.y,
			"price": b.ticket_price,
			"riders": b.total_riders,
			"revenue": b.total_revenue,
			"condition": b.condition,
			"broken": b.broken,
			"vandalized": b.vandalized,
			"level": b.level,
			"rot": b.rot,
			"natural": b.natural,
			"fed": b.fed,
			"welfare": b.welfare,
			"animals": b.animals.map(func(a): return String(a)),
			"habitat": b.habitat,
		})
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"saved_unix": Time.get_unix_time_from_system(),
		"state": GameState.to_dict(),
		"paths": paths,
		"buildings": buildings,
		"litter": world.litter_to_save(),
		"land": world.land_to_save(),
		"land_bought": world.land_bought,
		"staff": {
			"cleaner": world.staff_count(Staff.Role.CLEANER),
			"mechanic": world.staff_count(Staff.Role.MECHANIC),
			"keeper": world.staff_count(Staff.Role.KEEPER),
			"security": world.staff_count(Staff.Role.SECURITY),
			"entertainer": world.staff_count(Staff.Role.ENTERTAINER),
		},
		"objectives": {"index": Objectives.index, "won": Objectives.won,
			"goals_done": Objectives.goals_done, "over": Objectives.mission_over, "result": Objectives.mission_result},
		"mission": Progress.mission_id if Progress.mode == "mission" else "",
		"terrain": world.terrain_to_save(),
		"bridges": world.bridges_to_save(),
		"heights": world.heights_to_save(),
	}
	# Écriture atomique : fichier temporaire puis renommage, pour ne jamais
	# corrompre la sauvegarde si l'appli est tuée pendant l'écriture.
	var path := current()
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var dir := DirAccess.open("user://")
	return dir.rename(tmp.get_file(), path.get_file()) == OK


## Applique la sauvegarde sur un monde fraîchement créé. Renvoie false si absente ou illisible.
static func load_into(world: IsoWorld) -> bool:
	if not exists():
		return false
	var text := FileAccess.get_file_as_string(current())
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) not in [1, 2, VERSION]:
		push_warning("Sauvegarde illisible ou d'une autre version, ignorée.")
		return false

	var version := int(data.get("version", 0))
	var shift := Vector2i.ZERO if version >= 3 else world.entrance_cell - OLD_ENTRANCE

	GameState.from_dict(data.get("state", {}))
	world.clear_paths()
	world.restore_terrain(data.get("terrain", []), data.get("bridges", []))
	world.restore_heights(data.get("heights", []))
	for e in data.get("bridges", []):
		world.restore_path(Vector2i(int(e[0]), int(e[1])))
	if data.has("land"):
		world.owned_chunks.clear()
		for ch in data.land:
			world.owned_chunks[Vector2i(int(ch[0]), int(ch[1]))] = true
		world.land_bought = int(data.get("land_bought", 0))
	for p in data.get("paths", []):
		var c := Vector2i(int(p[0]), int(p[1])) + shift
		world.own_chunk_of(c) # anciennes sauvegardes : le terrain utilisé est acquis
		world.restore_path(c)
	for bd in data.get("buildings", []):
		var def := Catalog.get_by_id(StringName(bd.get("id", "")))
		# Anciens enclos à espèce unique -> enclos générique + 2 animaux
		var legacy_animals: Array = []
		if def == null and LEGACY_PENS.has(String(bd.get("id", ""))):
			var lp: Array = LEGACY_PENS[String(bd.id)]
			def = Catalog.get_by_id(lp[0])
			legacy_animals = [lp[1], lp[1]]
			bd["habitat"] = Animals.info(lp[1]).habitat
		if def == null:
			continue # bâtiment retiré du catalogue depuis
		var origin := Vector2i(int(bd["x"]), int(bd["y"])) + shift
		var rot := int(bd.get("rot", 0))
		for c in world.footprint_cells(origin, def.footprint(rot)):
			world.own_chunk_of(c)
		var b: Building
		if bool(bd.get("natural", false)):
			world.add_tree(origin)
			b = world.building_at(origin)
			if b and b.data != def:
				b.data = def
			continue
		b = world.place_building(def, origin, true, rot)
		if b:
			b.fed = float(bd.get("fed", 100.0))
			b.welfare = float(bd.get("welfare", 80.0))
			b.habitat = String(bd.get("habitat", b.habitat))
			for a in bd.get("animals", legacy_animals):
				b.animals.append(StringName(a))
			b.level = clampi(int(bd.get("level", 1)), 1, Building.MAX_LEVEL)
			# Depuis la v0.4 les attractions sont gratuites
			b.ticket_price = 0 if def.is_ride() else int(bd.get("price", def.ticket_price))
			b.total_riders = int(bd.get("riders", 0))
			b.total_revenue = int(bd.get("revenue", 0))
			b.condition = float(bd.get("condition", 100.0))
			b.broken = bool(bd.get("broken", false))
			b.vandalized = bool(bd.get("vandalized", false))
	world.buildings_changed.emit()
	var litter: Array = []
	for e in data.get("litter", []):
		litter.append([int(e[0]) + shift.x, int(e[1]) + shift.y, e[2]])
	world.restore_litter(litter)
	var st: Dictionary = data.get("staff", {})
	for i in int(st.get("cleaner", 0)):
		world.hire(Staff.Role.CLEANER)
	for i in int(st.get("mechanic", 0)):
		world.hire(Staff.Role.MECHANIC)
	for i in int(st.get("keeper", 0)):
		world.hire(Staff.Role.KEEPER)
	for i in int(st.get("security", 0)):
		world.hire(Staff.Role.SECURITY)
	for i in int(st.get("entertainer", 0)):
		world.hire(Staff.Role.ENTERTAINER)
	var obj: Dictionary = data.get("objectives", {})
	Objectives.index = clampi(int(obj.get("index", 0)), 0, Objectives.count())
	Objectives.won = bool(obj.get("won", false))
	if Objectives.in_mission():
		var gd: Array = obj.get("goals_done", [])
		for i in mini(gd.size(), Objectives.goals_done.size()):
			Objectives.goals_done[i] = bool(gd[i])
		Objectives.mission_over = bool(obj.get("over", false))
		Objectives.mission_result = int(obj.get("result", 0))
	_apply_offline_gains(float(data.get("saved_unix", 0.0)))
	return true


## Le parc a continué de tourner pendant l'absence du joueur (version allégée).
static func _apply_offline_gains(saved_unix: float) -> void:
	last_offline_gain = 0
	last_offline_minutes = 0
	if saved_unix <= 0.0:
		return
	var minutes := (Time.get_unix_time_from_system() - saved_unix) / 60.0
	if minutes < 5.0:
		return
	var net := GameState.net_yesterday()
	if net <= 0:
		return
	minutes = minf(minutes, OFFLINE_CAP_MIN)
	last_offline_minutes = int(minutes)
	last_offline_gain = int(net * OFFLINE_RATE * minutes)
	GameState.earn(last_offline_gain, "hors_ligne")


static func delete(path := "") -> void:
	var f := path if path != "" else current()
	if FileAccess.file_exists(f):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
