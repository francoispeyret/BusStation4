extends RefCounted
## Arbres en coordonnées normalisées. La même géométrie sert aux sapins de Gwen
## et aux arbres couchés. PaintedMesh applique ensuite le pigment de la route.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const LIGHT := Vector3(-0.49, 0.61, 0.62)
const ORCHARD := [
	[Color("#336756"), Color("#78ac4c"), Color("#d5dd62")],
	[Color("#a84969"), Color("#ea8288"), Color("#ffdaba")],
	[Color("#1c645c"), Color("#539d66"), Color("#b6d665")],
	[Color("#804443"), Color("#e38540"), Color("#ffcd61")],
]
const NEEDLES := [
	[Color("#163755"), Color("#258273"), Color("#92c567")],
	[Color("#223555"), Color("#337587"), Color("#75c4ac")],
	[Color("#17494c"), Color("#51904e"), Color("#c2d975")],
]
const BARK := Color("#845047")
var _surface := SurfaceTool.new()
var _scale := 1.0
var _sway := 0.18
var _rng := RandomNumberGenerator.new()
var _lean: Vector3

static func make(biome: String, variant: int) -> ArrayMesh:
	# La fabrique est indépendante du tirage des emplacements.
	var tree := new()
	tree._rng.seed = 2141 + 177 * variant
	tree._surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	tree._surface.set_material(Shape.PAINT)
	tree._lean = Vector3(tree._rng.randf_range(-0.085, 0.085), 0, tree._rng.randf_range(-0.06, 0.06))
	if biome == "hills":
		tree._orchard(variant)
	else:
		var snow := biome == "snow"
		if snow:
			tree._scale = 6.24
			tree._sway = 0.14
		tree._spruce(variant, snow)
	var result := tree._surface.commit()
	result.set_meta(&"wind_reach", tree._sway)
	return result

func _face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var light := normal.dot(LIGHT)
	_surface.set_normal(normal)
	_surface.set_color(color.lightened(maxf(0, light) * 0.09).darkened(maxf(0, -light) * 0.16))
	for point: Vector3 in [a, b, c]:
		_surface.set_uv(Vector2(_sway * smoothstep(0.23, 1.04, point.y), Shape.WIND_UV))
		_surface.add_vertex(point * _scale)

func _join(bottom: PackedVector3Array, top: PackedVector3Array, color: Color) -> void:
	for i in bottom.size():
		var j := (i + 1) % bottom.size()
		_face(bottom[i], bottom[j], top[j], color)
		_face(bottom[i], top[j], top[i], color)

func _stem(fork: Vector3, high: Vector3, width: float, color: Color) -> void:
	var foot := Shape.ring(Vector3.ZERO, Vector2.ONE * width * 1.6, 6)
	var knee := Shape.ring(fork, Vector2.ONE * width, 6, 0.22)
	var neck := Shape.ring(high, Vector2.ONE * width * 0.51, 6, 0.52)
	_join(foot, knee, color.darkened(0.17))
	_join(knee, neck, color)
	for i in 6:
		_face(Vector3.ZERO, foot[(i + 1) % 6], foot[i], color.darkened(0.36))

func _orchard(variant: int) -> void:
	var palette: Array = ORCHARD[variant]
	var slender := variant == 2
	var fork := Vector3(0.042, 0.21, -0.02)
	var crown := Vector3(-0.04, 0.74, 0.025) + _lean
	var wood := BARK if not slender else Color("#bc9473")
	_stem(fork, crown, 0.045 if not slender else 0.031, wood)
	for i in 5:
		var angle := 2.4 * i + variant
		var ray := Vector3(cos(angle), 0, sin(angle))
		var joint := fork.lerp(crown, 0.11 * i)
		var h := 0.48 + 0.054 * i
		var tip := joint + ray * (0.105 if slender else 0.21) + Vector3.UP * (h - joint.y)
		var bend := joint.lerp(tip, 0.64) + ray * 0.039
		var start := Shape.ring(joint, Vector2.ONE * 0.034, 4)
		var elbow := Shape.ring(bend, Vector2.ONE * 0.024, 4, 0.26)
		_join(start, elbow, wood)
		for j in 4:
			_face(elbow[j], elbow[(j + 1) % 4], tip, wood.lightened(0.08))
		var size := Vector3(0.14, 0.235, 0.12) if slender else Vector3(0.221, 0.184, 0.196)
		_cluster(tip, size * _rng.randf_range(0.75, 1.1), angle, palette, 0.07 * i)
	var top := Vector3(0.16, 0.34, 0.17) if slender else Vector3(0.265, 0.227, 0.24)
	_cluster(crown, top, 1.53, palette, 0.42)

# Les anneaux décalés suivent le galbe du bouquet, incliné vers sa branche.
func _cluster(center: Vector3, size: Vector3, spin: float, palette: Array, lift: float) -> void:
	var shadow: Color = palette[0]
	var green: Color = palette[1]
	var light: Color = palette[2]
	var lower := PackedVector3Array()
	var rim := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var upper := PackedVector3Array()
	var tilt := Vector3(cos(spin), 0, sin(spin)) * 0.15
	for i in 7:
		var a := spin + TAU * i / 7.0
		var ray := Vector3(cos(a), 0, sin(a))
		var radius := _rng.randf_range(0.94, 1.06)
		var dip := _rng.randf_range(-0.09, 0.09) - ray.dot(tilt)
		var rise := _rng.randf_range(-0.05, 0.05)
		lower.append(center + size * (ray.rotated(Vector3.UP, -0.39) * (0.74 * radius)
			+ Vector3.UP * (-0.59 + dip * 0.65)))
		rim.append(center + size * (ray * radius + Vector3.UP * (dip - 0.07)))
		shoulder.append(center + size * (ray.rotated(Vector3.UP, 0.09) * (0.82 * radius)
			+ Vector3.UP * (0.54 + dip * 0.76) + tilt * 0.5))
		upper.append(center + size * (ray.rotated(Vector3.UP, 0.48) * (0.47 * radius)
			+ Vector3.UP * (0.85 + rise) + tilt))
	var base := center - Vector3.UP * size.y * 0.84
	var dome := center + size * (tilt + Vector3.UP * 0.97)
	_join(lower, rim, shadow.lerp(green, 0.64 + lift * 0.75))
	_join(rim, shoulder, green.lerp(light, lift * 0.73))
	_join(shoulder, upper, green.lerp(light, lift + 0.14))
	for i in 7:
		var j := (i + 1) % 7
		_face(lower[j], lower[i], base, shadow.lerp(green, 0.18 + lift))
		_face(upper[i], upper[j], dome, green.lerp(light, lift + 0.33))

func _spruce(variant: int, snow: bool) -> void:
	var levels := 3 + variant
	var width := (0.302 if snow else 0.231) * (1.0 - 0.13 * variant)
	var palette: Array = NEEDLES[variant]
	var dark: Color = palette[0]
	var mid: Color = palette[1]
	var bright: Color = palette[2]
	_stem(Vector3.UP * 0.22 - _lean * 0.17, Vector3.UP * 0.79 + _lean * 0.68, 0.023, BARK)
	for tier in levels:
		var t := float(tier) / (levels - 1)
		var h := 0.225 + 0.53 * t
		var span := width * (1.0 - 0.53 * t)
		var pivot := _lean * h + Vector3.UP * h + Vector3.RIGHT * 0.023 * sin(4.2 * tier)
		var peak := pivot + _lean * 0.28 + Vector3.UP * (0.34 - 0.079 * t)
		var phase := _rng.randf_range(0, TAU)
		var skirt := PackedVector3Array()
		var lip := PackedVector3Array()
		var shoulder := PackedVector3Array()
		# Les branches descendent par paires de facettes, le givre suit leurs pointes.
		for i in 12:
			var a := phase + TAU * i / 12.0
			var ray := Vector3(cos(a), 0, sin(a))
			var tip := i % 2 == 0
			var length_ := span * _rng.randf_range(0.82, 1.18) * (1.0 if tip else 0.74)
			var edge := pivot + ray * length_ + Vector3.UP * (_rng.randf_range(-0.021, 0.018) + (-0.037 if tip else 0.031))
			skirt.append(edge)
			lip.append(edge.lerp(peak, 0.13) + ray * (0.16 if snow else 0.11) * length_)
			shoulder.append(pivot.lerp(peak, 0.56) + ray * length_ * (0.72 if tip else 0.66))
		var body := mid.lerp(bright, 0.14 + 0.39 * t)
		for i in 12:
			var j := (i + 1) % 12
			_face(skirt[j], skirt[i], pivot + Vector3.UP * 0.013, dark)
			_face(shoulder[i], shoulder[j], peak, Color("#f0fbff") if snow else body.lerp(bright, 0.38))
			if i % 2 == 0:
				var center := shoulder[i].lerp(lip[i], 0.25)
				var end := skirt[i].lerp(lip[i], 0.51)
				var side := (end - pivot).cross(Vector3.UP).normalized() * span * 0.26
				var fan := Color("#e0eefc") if snow else body.lerp(bright, 0.52)
				var reach := (end - pivot) * 0.24
				for sign_: float in [-1, 1]:
					var tip := end + reach + side * sign_ * 0.30
					var outside := end + side * sign_ + Vector3.UP * 0.019
					_face(center, outside, tip, fan)
					_face(center, tip, lip[i], fan.darkened(0.08))
		_join(skirt, lip, dark.lerp(body, 0.68))
		_join(lip, shoulder, Color("#b3d5ee").lerp(Color("#fff8ed"), t * 0.72) if snow else body)
