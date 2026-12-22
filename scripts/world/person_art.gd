class_name PersonArt
extends RefCounted
## Dessin des petits personnages (visiteurs, employés) : vue 3/4 isométrique,
## quatre directions, cycle de marche, contour sombre et ombre douce.
## Purement visuel : rien ici ne touche au comportement.

const OUTLINE := Color(0.13, 0.11, 0.14, 0.85)
const SKINS := [Color("f6d3b3"), Color("eec29b"), Color("d9a37a"), Color("b97c55"), Color("8d5a3b"), Color("6b4129")]
const HAIRS := [Color("2b1d16"), Color("4a3020"), Color("7a4a26"), Color("b8742f"), Color("e0b45c"), Color("1b1b1f"), Color("8c3b26")]
const PANTS := [Color("3b4a6b"), Color("2f3542"), Color("5a6472"), Color("6d5240"), Color("c7b48f"), Color("40566b")]
const SHIRTS := [Color("ff6b6b"), Color("feca57"), Color("48dbfb"), Color("1dd1a1"), Color("5f27cd"), Color("ff9ff3"),
	Color("f8f3e6"), Color("54a0ff"), Color("ee5253"), Color("10ac84"), Color("ff9f43"), Color("c8d6e5")]
const HAT_COLORS := [Color("ee5253"), Color("2e86de"), Color("222f3e"), Color("10ac84"), Color("f8f3e6"), Color("feca57")]


## Tire une apparence au hasard (avec un générateur à part, pour ne pas
## perturber le hasard du jeu). profile : profil de visiteur, ou "" .
static func random_look(rng: RandomNumberGenerator, profile: String, shirt_hint: Color) -> Dictionary:
	var look := {
		"skin": SKINS[rng.randi() % SKINS.size()],
		"hair": HAIRS[rng.randi() % HAIRS.size()],
		"hair_style": rng.randi() % 3, # 0 court, 1 long, 2 chignon / queue
		"shirt": SHIRTS[rng.randi() % SHIRTS.size()].lerp(shirt_hint, 0.35),
		"pants": PANTS[rng.randi() % PANTS.size()],
		"skirt": rng.randf() < 0.22,
		"hat": "",
		"hat_color": HAT_COLORS[rng.randi() % HAT_COLORS.size()],
		"bag": false, "cane": false, "stoop": 0.0,
		"height": rng.randf_range(0.92, 1.06),
		"child": false,
	}
	if look.skirt:
		look.hair_style = 1 if rng.randf() < 0.6 else 2
	match profile:
		"ado":
			look.height = rng.randf_range(0.86, 0.96)
			if rng.randf() < 0.55:
				look.hat = "cap"
		"senior":
			look.hair = [Color("d8d8d8"), Color("b9b9b9"), Color("efece6")][rng.randi() % 3]
			look.stoop = 0.8
			look.cane = rng.randf() < 0.45
			if rng.randf() < 0.3:
				look.hat = "sun"
		"touriste":
			look.bag = true
			if rng.randf() < 0.65:
				look.hat = "sun"
		"famille":
			look.child = true
		_:
			if rng.randf() < 0.15:
				look.hat = "cap"
	return look


## Apparence d'un enfant accompagnant l'adulte
static func child_look(rng: RandomNumberGenerator, parent: Dictionary) -> Dictionary:
	var look := random_look(rng, "", Color.WHITE)
	look.skin = parent.skin
	look.hair = parent.hair if rng.randf() < 0.6 else look.hair
	look.height = 0.66
	look.child = false
	look.cane = false
	return look


## Ombre douce au sol (ellipse)
static func shadow(ci: CanvasItem, at: Vector2, w: float, alpha := 0.28) -> void:
	_ellipse(ci, at, Vector2(w * 1.25, w * 0.55), Color(0.05, 0.08, 0.04, alpha * 0.55))
	_ellipse(ci, at, Vector2(w, w * 0.42), Color(0.05, 0.08, 0.04, alpha))


## Dessine un personnage, les pieds en `at`.
## dir : direction de marche (écran) ; phase : cycle de marche ; moving : en marche.
static func draw(ci: CanvasItem, look: Dictionary, at: Vector2, dir: Vector2, phase: float, moving: bool,
		tint := Color.WHITE, carrying := false) -> void:
	var s: float = look.height
	var front := dir.y >= 0.0
	var sx := 1.0 if dir.x >= 0.0 else -1.0
	var sw := sin(phase) if moving else 0.0
	var bob := absf(sin(phase)) * 0.7 if moving else 0.0
	var stoop: float = look.stoop
	var skin: Color = look.skin * tint
	var shirt: Color = look.shirt
	var pants: Color = look.pants
	var hair: Color = look.hair
	var o := at + Vector2(0, -bob * s)

	# Contour (passe 0) puis couleurs (passe 1)
	for pass_i in 2:
		var g := 0.75 if pass_i == 0 else 0.0
		var oc := OUTLINE
		# Jambes
		var hip_y := -7.0
		var fa := _p(o, s, -1.25 + sx * sw * 1.9, -maxf(0.0, sw) * 1.1) + Vector2(0, bob * s)
		var fb := _p(o, s, 1.25 - sx * sw * 1.9, -maxf(0.0, -sw) * 1.1) + Vector2(0, bob * s)
		ci.draw_line(_p(o, s, -1.2, hip_y), fa, _c(pass_i, pants), (2.3 + g * 2.0) * s)
		ci.draw_line(_p(o, s, 1.2, hip_y), fb, _c(pass_i, pants.darkened(0.15)), (2.3 + g * 2.0) * s)
		ci.draw_circle(fa + Vector2(sx * 0.4, 0), (1.15 + g) * s, _c(pass_i, Color("2d2a2e")))
		ci.draw_circle(fb + Vector2(sx * 0.4, 0), (1.15 + g) * s, _c(pass_i, Color("2d2a2e")))
		# Buste
		var lean := stoop * sx * 0.8
		var torso := PackedVector2Array([_p(o, s, -3.0, -6.8), _p(o, s, 3.0, -6.8), _p(o, s, 3.2 + lean, -12.2),
			_p(o, s, 2.1 + lean, -13.9), _p(o, s, -2.1 + lean, -13.9), _p(o, s, -3.2 + lean, -12.2)])
		if look.skirt:
			torso = PackedVector2Array([_p(o, s, -3.9, -5.0), _p(o, s, 3.9, -5.0), _p(o, s, 3.0 + lean, -12.2),
				_p(o, s, 2.1 + lean, -13.9), _p(o, s, -2.1 + lean, -13.9), _p(o, s, -3.0 + lean, -12.2)])
		if pass_i == 0:
			ci.draw_polyline(_closed(torso), oc, 1.5 * s, true)
			ci.draw_colored_polygon(torso, oc)
		else:
			ci.draw_colored_polygon(torso, shirt)
			# Ombre côté droit (lumière venant de la gauche) et reflet à gauche
			var mid := (torso[0] + torso[1]) * 0.5
			var mid_t := (torso[3] + torso[4]) * 0.5
			ci.draw_colored_polygon(PackedVector2Array([mid + Vector2(0.8, 0) * s, torso[1], torso[2], torso[3], mid_t + Vector2(0.8, 0) * s]),
				shirt.darkened(0.22))
			ci.draw_line(torso[5] + Vector2(0.9, 0.3) * s, torso[4] + Vector2(0.7, 0.6) * s, shirt.lightened(0.3), 0.9 * s)
		# Bras (balancent à l'opposé des jambes)
		var sh_y := -12.6
		var ha := _p(o, s, -3.5 - sx * sw * 1.5 + lean * 0.5, -8.2)
		var hb := _p(o, s, 3.5 + sx * sw * 1.5 + lean * 0.5, -8.2)
		ci.draw_line(_p(o, s, -2.9 + lean, sh_y), ha, _c(pass_i, shirt.darkened(0.08)), (1.6 + g * 2.0) * s)
		ci.draw_line(_p(o, s, 2.9 + lean, sh_y), hb, _c(pass_i, shirt.darkened(0.3)), (1.6 + g * 2.0) * s)
		ci.draw_circle(ha, (0.95 + g) * s, _c(pass_i, skin))
		ci.draw_circle(hb, (0.95 + g) * s, _c(pass_i, skin.darkened(0.1)))
		# Canne
		if look.cane:
			var hand: Vector2 = hb if sx > 0 else ha
			ci.draw_line(hand, hand + Vector2(sx * 1.2, 8.2) * s, _c(pass_i, Color("6d4c33")), (0.9 + g * 2.0) * s)
		# Gobelet ou papier à la main
		if carrying:
			var hand2: Vector2 = ha if sx > 0 else hb
			ci.draw_rect(Rect2(hand2 + Vector2(-1.0, -2.6) * s, Vector2(2.0, 2.6) * s).grow(g * s), _c(pass_i, Color("fbfbf6")))
		# Sac à dos
		if look.bag:
			if front:
				ci.draw_line(_p(o, s, -1.8 + lean, -13.6), _p(o, s, -1.5, -9.0), _c(pass_i, Color("7a5230")), (0.8 + g * 2.0) * s)
				ci.draw_line(_p(o, s, 1.8 + lean, -13.6), _p(o, s, 1.5, -9.0), _c(pass_i, Color("7a5230")), (0.8 + g * 2.0) * s)
			else:
				ci.draw_rect(Rect2(_p(o, s, -2.4 + lean, -13.0), Vector2(4.8, 5.2) * s).grow(g * s), _c(pass_i, Color("a0693c")))
				if pass_i == 1:
					ci.draw_rect(Rect2(_p(o, s, -2.4 + lean, -10.4), Vector2(4.8, 1.0) * s), Color("7a5230"))
		# Tête
		var hc := _p(o, s, lean * 1.2 + sx * 0.3, -17.3 + stoop * 0.6)
		var hr := 3.4 * s
		if look.hair_style == 1:
			# Cheveux longs dans le dos
			ci.draw_rect(Rect2(hc + Vector2(-2.9, -0.5) * s, Vector2(5.8, 4.0) * s).grow(g * s), _c(pass_i, hair.darkened(0.1)))
		if pass_i == 0:
			ci.draw_circle(hc, hr + g * s, oc)
		else:
			if front:
				ci.draw_circle(hc, hr, hair)
				ci.draw_circle(hc + Vector2(sx * 0.35, 0.55) * s, hr * 0.86, skin)
				# Frange
				ci.draw_circle(hc + Vector2(-sx * 0.9, -1.6) * s, 1.6 * s, hair)
				# Yeux
				var ey := hc + Vector2(sx * 0.9, 0.6) * s
				ci.draw_circle(ey + Vector2(-0.95, 0) * s, 0.42 * s, Color("2a2230"))
				ci.draw_circle(ey + Vector2(0.95, 0) * s, 0.42 * s, Color("2a2230"))
				# Joue éclairée
				ci.draw_circle(hc + Vector2(-1.1, 0.2) * s, 0.9 * s, skin.lightened(0.12))
			else:
				ci.draw_circle(hc, hr, hair)
				ci.draw_circle(hc + Vector2(sx * 2.2, 0.6) * s, 0.9 * s, skin.darkened(0.05)) # oreille
				ci.draw_circle(hc + Vector2(-0.9, -1.0) * s, 1.1 * s, hair.lightened(0.18))
			if look.hair_style == 2:
				ci.draw_circle(hc + Vector2(-sx * 0.6, -3.0) * s, 1.3 * s, hair.darkened(0.08))
		# Chapeaux
		match look.hat:
			"cap":
				var hcol: Color = look.hat_color
				ci.draw_circle(hc + Vector2(0, -1.1) * s, (2.9 + g) * s, _c(pass_i, hcol))
				var brim_dir := Vector2(sx * 2.4, -0.4) if front else Vector2(-sx * 2.4, -1.4)
				ci.draw_line(hc + Vector2(0, -1.4) * s, hc + (Vector2(0, -1.4) + brim_dir) * s, _c(pass_i, hcol.darkened(0.25)),
					(1.3 + g * 2.0) * s)
			"sun":
				var hcol2: Color = Color("f1dfb0") if look.hat_color.v < 0.4 else look.hat_color.lerp(Color("f1dfb0"), 0.5)
				_ellipse(ci, hc + Vector2(0, -1.6) * s, Vector2(5.0 + g, 1.6 + g) * s, _c(pass_i, hcol2.darkened(0.08)))
				ci.draw_circle(hc + Vector2(0, -2.4) * s, (2.4 + g) * s, _c(pass_i, hcol2))
				if pass_i == 1:
					ci.draw_line(hc + Vector2(-2.3, -1.9) * s, hc + Vector2(2.3, -1.9) * s, Color("c0392b"), 0.8 * s)


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q


static func _ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_colored_polygon(pts, col)


static func _p(o: Vector2, s: float, x: float, y: float) -> Vector2:
	return o + Vector2(x, y) * s


static func _c(pass_i: int, col: Color) -> Color:
	return OUTLINE if pass_i == 0 else col
