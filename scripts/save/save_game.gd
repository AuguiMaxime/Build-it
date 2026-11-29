class_name SaveGame
extends RefCounted
## Sauvegarde / chargement du parc en JSON dans user:// .
## Les visiteurs ne sont pas sauvegardés : au chargement, le parc se remplit à nouveau.

const PATH := "user://save.json"
const VERSION := 2
const OFFLINE_CAP_MIN := 120.0 ## gains hors-ligne plafonnés à 2 h
const OFFLINE_RATE := 0.1 ## 10 % d'une journée de bénéfice par minute d'absence

## Rempli au chargement : gains hors-ligne versés (0 si aucun)
static var last_offline_gain := 0
static var last_offline_minutes := 0


static func exists() -> bool:
	return FileAccess.file_exists(PATH)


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
		})
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"saved_unix": Time.get_unix_time_from_system(),
		"state": GameState.to_dict(),
		"paths": paths,
		"buildings": buildings,
		"litter": world.litter_to_save(),
		"staff": {
			"cleaner": world.staff_count(Staff.Role.CLEANER),
			"mechanic": world.staff_count(Staff.Role.MECHANIC),
		},
		"objectives": {"index": Objectives.index, "won": Objectives.won},
	}
	# Écriture atomique : fichier temporaire puis renommage, pour ne jamais
	# corrompre la sauvegarde si l'appli est tuée pendant l'écriture.
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var dir := DirAccess.open("user://")
	return dir.rename(tmp.get_file(), PATH.get_file()) == OK


## Applique la sauvegarde sur un monde fraîchement créé. Renvoie false si absente ou illisible.
static func load_into(world: IsoWorld) -> bool:
	if not exists():
		return false
	var text := FileAccess.get_file_as_string(PATH)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) not in [1, VERSION]:
		push_warning("Sauvegarde illisible ou d'une autre version, ignorée.")
		return false

	GameState.from_dict(data.get("state", {}))
	world.clear_paths()
	for p in data.get("paths", []):
		world.restore_path(Vector2i(int(p[0]), int(p[1])))
	for bd in data.get("buildings", []):
		var def := Catalog.get_by_id(StringName(bd.get("id", "")))
		if def == null:
			continue # bâtiment retiré du catalogue depuis
		var b := world.place_building(def, Vector2i(int(bd["x"]), int(bd["y"])), true)
		if b:
			b.ticket_price = int(bd.get("price", def.ticket_price))
			b.total_riders = int(bd.get("riders", 0))
			b.total_revenue = int(bd.get("revenue", 0))
			b.condition = float(bd.get("condition", 100.0))
			b.broken = bool(bd.get("broken", false))
	world.buildings_changed.emit()
	world.restore_litter(data.get("litter", []))
	var st: Dictionary = data.get("staff", {})
	for i in int(st.get("cleaner", 0)):
		world.hire(Staff.Role.CLEANER)
	for i in int(st.get("mechanic", 0)):
		world.hire(Staff.Role.MECHANIC)
	var obj: Dictionary = data.get("objectives", {})
	Objectives.index = clampi(int(obj.get("index", 0)), 0, Objectives.count())
	Objectives.won = bool(obj.get("won", false))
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


static func delete() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
