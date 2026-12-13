class_name PatternTranslation
extends Translation
## Traduction « intelligente » : en plus des textes exacts, elle reconnaît les textes
## formatés (« %s déplacé », « Jour %d »…) et traduit aussi leurs morceaux (noms de
## bâtiments, d'animaux…). Les Label/Button de Godot passent automatiquement par ici,
## donc l'interface est traduite sans toucher au code qui fabrique les textes.

const SEPARATORS := ["\n", " · ", " — "]
const PLACEHOLDER := "%[-+ 0#]*[0-9]*(?:\\.[0-9]+)?[sdfixXc]"

var _exact: Dictionary = {}
var _by_prefix: Dictionary = {} ## 2 premiers caractères -> [[RegEx, sortie]]
var _by_suffix: Dictionary = {}
var _generic: Array = []
var _cache: Dictionary = {}
var _ph := RegEx.new()


func _init(data: Dictionary, loc: String) -> void:
	locale = loc
	_ph.compile(PLACEHOLDER)
	for k in data:
		var src: String = k
		_exact[src] = data[k]
		if "%" in src and _ph.search(src) != null:
			_add_template(src, data[k])
	# Les modèles les plus précis (plus de texte fixe) sont essayés en premier
	for d in [_by_prefix, _by_suffix]:
		for key in d:
			d[key].sort_custom(_more_specific)
	_generic.sort_custom(_more_specific)


static func _more_specific(a: Array, b: Array) -> bool:
	return a[2] > b[2]


func _add_template(src: String, out: String) -> void:
	var pattern := "^"
	var pos := 0
	var i := 0
	while i < src.length():
		if src[i] == "%":
			if i + 1 < src.length() and src[i + 1] == "%":
				pattern += _esc(src.substr(pos, i - pos)) + "%"
				i += 2
				pos = i
				continue
			var m := _ph.search(src, i)
			if m != null and m.get_start() == i:
				pattern += _esc(src.substr(pos, i - pos)) + ("(.*?)" if m.get_string().ends_with("s") else "([-+−]?[0-9][0-9  ,.]*)")
				i = m.get_end()
				pos = i
				continue
		i += 1
	pattern += _esc(src.substr(pos)) + "$"
	var re := RegEx.new()
	if re.compile(pattern) != OK:
		return
	var entry := [re, out, _ph.sub(src, "", true).length()]
	# Rangement par texte fixe de début (ou de fin) pour ne tester que les modèles plausibles
	var all := _ph.search_all(src)
	var head := src.substr(0, all[0].get_start())
	var tail := src.substr(all[all.size() - 1].get_end())
	if head.length() >= 2 and not "%" in head.substr(0, 2):
		_bucket(_by_prefix, head.substr(0, 2), entry)
	elif tail.length() >= 2 and not "%" in tail.substr(tail.length() - 2):
		_bucket(_by_suffix, tail.substr(tail.length() - 2), entry)
	else:
		_generic.append(entry)


static func _bucket(d: Dictionary, key: String, entry: Array) -> void:
	if not d.has(key):
		d[key] = []
	d[key].append(entry)


static func _esc(s: String) -> String:
	var out := ""
	for ch in s:
		if ch in "\\^$.|?*+()[]{}":
			out += "\\" + ch
		else:
			out += ch
	return out


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if s.is_empty():
		return src_message
	if _cache.has(s):
		return _cache[s]
	var r := _translate(s, 0)
	if _cache.size() > 6000:
		_cache.clear()
	_cache[s] = r
	return r


func _translate(s: String, depth: int) -> String:
	if _exact.has(s):
		return _exact[s]
	if s.length() > 1:
		var cands: Array = []
		cands.append_array(_by_prefix.get(s.substr(0, 2), []))
		cands.append_array(_by_suffix.get(s.substr(s.length() - 2), []))
		cands.append_array(_generic)
		for e in cands:
			var m: RegExMatch = (e[0] as RegEx).search(s)
			if m != null:
				var r := _fill(e[1], m, depth)
				if r != s:
					return r
	if depth < 3:
		for sep in SEPARATORS:
			if sep in s:
				var parts := s.split(sep)
				var out: PackedStringArray = []
				var changed := false
				var i := 0
				# On cherche, depuis chaque morceau, le plus long groupe de morceaux traduisible
				while i < parts.size():
					var done := false
					for j in range(parts.size(), i, -1):
						if j - i == parts.size():
							continue
						var chunk: String = sep.join(parts.slice(i, j))
						var t := _translate(chunk, depth + 1)
						if t != chunk:
							out.append(t)
							changed = true
							i = j
							done = true
							break
					if not done:
						out.append(parts[i])
						i += 1
				if changed:
					return sep.join(out)
	return s


## Remplit la phrase traduite avec les morceaux reconnus (traduits à leur tour)
func _fill(out: String, m: RegExMatch, depth: int) -> String:
	var args: Array[String] = []
	for g in range(1, m.get_group_count() + 1):
		args.append(_arg(m.get_string(g), depth))
	var res := ""
	var idx := 0
	var i := 0
	var pos := 0
	while i < out.length():
		if out[i] == "%":
			if i + 1 < out.length() and out[i + 1] == "%":
				res += out.substr(pos, i - pos) + "%"
				i += 2
				pos = i
				continue
			var ph := _ph.search(out, i)
			if ph != null and ph.get_start() == i:
				res += out.substr(pos, i - pos) + (args[idx] if idx < args.size() else "")
				idx += 1
				i = ph.get_end()
				pos = i
				continue
		i += 1
	return res + out.substr(pos)


func _arg(a: String, depth: int) -> String:
	if depth >= 4 or a.is_valid_float() or a.is_empty():
		return a
	var r := _translate(a, depth + 1)
	if r != a:
		return r
	# Un nom mis en minuscule dans la phrase (« un bébé zèbre »)
	var cap := a.substr(0, 1).to_upper() + a.substr(1)
	if cap != a and _exact.has(cap):
		return String(_exact[cap]).to_lower()
	return a
