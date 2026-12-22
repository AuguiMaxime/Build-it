class_name RidePaths
extends RefCounted
## Tracés des attractions à véhicules (montagnes russes, petit train, rivière, autos et
## bateaux tamponneurs), partagés entre l'outil de rendu 3D (qui modélise les voies)
## et le jeu (qui fait rouler les véhicules par-dessus l'image fixe).
## Coordonnées locales du bâtiment : a le long de la largeur, b de la profondeur
## (façade en b = profondeur), hauteurs en pixels d'écran comme dans BuildingArt.

const COASTER_N := 72


## Tracé d'une montagne russe : {"pts": Array[Vector2] (a, b), "hs": Array[float]}
static func coaster(id: StringName, w: float, dp: float, height: float) -> Dictionary:
	var h_scale := height / 40.0
	var pts: Array[Vector2] = []
	var hs: Array[float] = []
	var ma := 0.35
	var mb := 0.35
	for i in COASTER_N:
		var a := float(i) / COASTER_N * TAU
		var rr := 1.0
		var h := 9.0 + maxf(0.0, sin(a * 2.0 + 0.6)) * 34.0 * h_scale + maxf(0.0, sin(a * 3.0 - 1.0)) * 14.0 * h_scale
		if id == &"wild_mouse":
			rr = 1.0 - 0.22 * (0.5 + 0.5 * cos(a * 4.0))
			h = 9.0 + clampf(sin(a + 0.3) * 2.5, 0.0, 1.0) * 26.0 * h_scale
		elif id == &"hyper_coaster":
			h = 9.0 + pow(maxf(0.0, sin(a + 0.5)), 3.0) * 48.0 * h_scale + maxf(0.0, sin(a * 4.0 + 1.0)) * 8.0 * h_scale
		pts.append(Vector2(w * 0.5 + cos(a) * (w * 0.5 - ma) * rr, dp * 0.5 + sin(a) * (dp * 0.5 - mb) * rr))
		hs.append(h)
	return {"pts": pts, "hs": hs}


## Point du tracé à l'abscisse f (0..1) : [Vector2 (a, b), hauteur, Vector2 direction (a, b)]
static func coaster_at(track: Dictionary, f: float) -> Array:
	var pts: Array[Vector2] = track.pts
	var hs: Array[float] = track.hs
	var n := pts.size()
	var x := fposmod(f, 1.0) * n
	var i0 := int(x) % n
	var i1 := (i0 + 1) % n
	var k := x - floorf(x)
	return [pts[i0].lerp(pts[i1], k), lerpf(hs[i0], hs[i1], k), (pts[i1] - pts[i0]).normalized()]


## Ovale du petit train et de la rivière : [a, b] au paramètre angulaire ang
static func oval(w: float, dp: float, ang: float, ka: float, kb: float) -> Vector2:
	return Vector2(w * 0.5 + cos(ang) * w * ka, dp * 0.5 + sin(ang) * dp * kb)


static func train_at(w: float, dp: float, ang: float) -> Vector2:
	return oval(w, dp, ang, 0.42, 0.36)


static func flume_at(w: float, dp: float, ang: float) -> Vector2:
	return oval(w, dp, ang, 0.4, 0.36)


## Autos tamponneuses : position de la voiture i
static func bumper_at(w: float, dp: float, i: int, t: float, on: bool) -> Vector2:
	var k := float(i) * 1.7
	var ph := t * (1.1 + i * 0.13) if on else k
	return Vector2(0.5 + (sin(ph + k) * 0.5 + 0.5) * (w - 1.0), 0.5 + (cos(ph * 1.3 + k) * 0.5 + 0.5) * (dp - 1.0))


## Bateaux tamponneurs : position du bateau i
static func boat_at(w: float, dp: float, i: int, t: float, on: bool) -> Vector2:
	var k := float(i) * 1.3
	var ph := t * (0.7 + i * 0.1) if on else k
	return Vector2(0.7 + (sin(ph + k) * 0.5 + 0.5) * (w - 1.4), 0.7 + (cos(ph * 1.2 + k) * 0.5 + 0.5) * (dp - 1.4))
