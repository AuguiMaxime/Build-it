class_name SaveGame
extends RefCounted
## Sauvegarde / chargement du parc en JSON dans user:// .
## Les visiteurs ne sont pas sauvegardés : au chargement, le parc se remplit à nouveau.

const PATH := "user://save.json"
const VERSION := 1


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
		})
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"state": GameState.to_dict(),
		"paths": paths,
		"buildings": buildings,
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
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != VERSION:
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
	return true


static func delete() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
