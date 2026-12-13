extends Node
## Langue du jeu : français (texte source) ou anglais (traduction PatternTranslation).
## Réglage « lang » : "auto" (langue du téléphone), "fr" ou "en".

const EnData := preload("res://scripts/i18n/en_data.gd")
const NAMES := {"fr": "Français", "en": "English"}


var _en: PatternTranslation


func _ready() -> void:
	_en = PatternTranslation.new(EnData.DATA, "en")
	TranslationServer.add_translation(_en)
	apply()


func _exit_tree() -> void:
	TranslationServer.remove_translation(_en)
	_en = null


## Langue effective ("fr" ou "en")
func current() -> String:
	var l := String(Progress.settings.get("lang", "auto"))
	if l == "auto":
		return "fr" if OS.get_locale_language() == "fr" else "en"
	return l


func apply() -> void:
	TranslationServer.set_locale(current())


func set_lang(code: String) -> void:
	Progress.set_setting("lang", code)
	apply()


func is_french() -> bool:
	return TranslationServer.get_locale().begins_with("fr")
