extends "res://view/garage/geometry.gd"
## Porte-affiches en métal. Chaque rouleau est une bande continue avec
## recto, verso, deux tranches et un coin supérieur qui se décolle.
const INK := Color("12334a")
const PAPER := Color("ffe1a4")
const EDGE := Color("fff0bc")
const THICKNESS := .008
const SIDES := 16
const SEGMENTS_PER_TURN := 20
const TURNS := 2.85
const STEPS := roundi(SEGMENTS_PER_TURN * TURNS)


func build() -> void:
	cylinder(Vector3.UP * .012, Vector3.UP * .061, .336, INK, SIDES)
	tube(Vector3.UP * .043, Vector3.UP * .967, .335, .318, Color("185276"), SIDES)
	for y in [.081, .919]:
		tube(Vector3.UP * y, Vector3.UP * (y + .052), .343, .33, Color("bc9779"), SIDES)
	tube(Vector3.UP * .965, Vector3.UP * 1.016, .347, .314, Color("315874"), SIDES)
	_roll(Vector3(.0, 1, -.131), Vector3(.037, 1, .24), .163, 1.15, 1)
	_roll(Vector3(-.143, 1, .099), Vector3(-.155, 1, .24), .116, .89, -1)
	_roll(Vector3(.139, 1, .111), Vector3(.18, 1, .27), .119, .753, 1)


func _roll(mouth: Vector3, direction: Vector3, radius: float, height: float, winding: int) -> void:
	frame = Transform3D(Basis(Quaternion(Vector3.UP, direction.normalized())), mouth)
	var last: Array[Vector3] = []
	# Le pli prolonge le bord droit depuis la moitié de la hauteur hors du pot.
	# La largeur du coin dépend du diamètre, indépendamment de la hauteur.
	var fold_height := height * .5
	var fold_width := radius * 1.6
	var bend_radius := fold_height * fold_height / fold_width
	var levels := [-.25, 0.]
	for row in 17:
		levels.append(height - fold_height * (1.0 - row / 16.0))
	for i in STEPS + 1:
		var turn := float(i) / SEGMENTS_PER_TURN
		var r := radius * (1.0 - .86 * pow(turn / TURNS, 1.24))
		var angle := .2 + winding * (.82 + turn * TAU)
		var radial := Vector3(sin(angle), 0, cos(angle))
		var tangent := Vector3(cos(angle), 0, -sin(angle)) * winding
		var curl_direction := (radial * .12 - tangent).normalized()
		var across := minf(1.0, turn * TAU * radius / fold_width)
		var start := height - fold_height * (1.0 - across)
		var strip: Array[Vector3] = []
		for y: float in levels:
			var arc := maxf(0, y - start) / bend_radius
			var point := radial * r + Vector3.UP * y
			point += curl_direction * (bend_radius * (1.0 - cos(arc)))
			point += Vector3.UP * (bend_radius * (sin(arc) - arc))
			strip.append(point)
			strip.append(point - radial * THICKNESS)
		if i == 0 or i == STEPS:
			for j in range(2, strip.size(), 2):
				quad(strip[j-2], strip[j-1], strip[j+1], strip[j], EDGE)
		if i > 0:
			var tip := strip.size() - 2
			quad(last[tip], strip[tip], strip[tip+1], last[tip+1], EDGE)
			quad(last[0], last[1], strip[1], strip[0], EDGE)
			for j in range(2, strip.size(), 2):
				if winding > 0:
					quad(last[j-2], strip[j-2], strip[j], last[j], PAPER)
					quad(strip[j-1], last[j-1], last[j+1], strip[j+1], PAPER)
				else:
					quad(strip[j-2], last[j-2], last[j], strip[j], PAPER)
					quad(last[j-1], strip[j-1], strip[j+1], last[j+1], PAPER)
				# L'occlusion entre les couches de papier est plus fine que les
				# ombres du hangar. La profondeur sous la tranche la détermine.
				for k in 4:
					var level: float = levels[(j >> 1) - (1 if k < 2 else 0)]
					var light := exp(-maxf(0, height - level) * 32)
					var inside := Color("632b12").lerp(Color("e5a450"), light)
					var outside := Color("793913").lerp(PAPER, sqrt(light))
					if turn < 1.0:
						outside = PAPER
					elif turn < 1.24:
						var shade := smoothstep(height - .32, height - .08, level)
						outside = Color("efc17d").lerp(Color("955224"), shade)
					_colors[_colors.size() - 8 + k] = outside
					_colors[_colors.size() - 4 + k] = inside
		last = strip
