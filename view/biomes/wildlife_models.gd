extends RefCounted
## Corps peints et pièces articulées. Les animaux regardent vers -Z au repos.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const EYE := Color("#252733")

enum Joint { LEG, HEAD, TAIL, WING, CLAW }

class Part:
	var joint: Joint
	var sign_: float
	var origin: Vector3
	var mesh: ArrayMesh
	var foot: Vector3

class Model:
	var body: ArrayMesh
	var parts: Array[Part] = []
	var bounds: AABB

	func add(shape: Shape, joint: Joint, origin: Vector3, sign_ := 1.0, foot := Vector3.ZERO) -> void:
		var part := Part.new()
		part.joint = joint
		part.sign_ = sign_
		part.origin = origin
		part.foot = foot
		part.mesh = shape.mesh()
		parts.append(part)

	func finish(shape: Shape) -> Model:
		body = shape.mesh()
		bounds = body.get_aabb()
		for part in parts:
			bounds = bounds.merge(Transform3D(Basis.IDENTITY, part.origin) * part.mesh.get_aabb())
		return self

static var _models: Dictionary[String, Model] = {}

static func get_model(kind: String) -> Model:
	if _models.has(kind):
		return _models[kind]
	var model: Model
	match kind:
		"ewe", "stag", "dromedary", "village_cat", "fennec", "snow_hare", "rock_lizard":
			model = _quadruped(kind)
		"swallow", "gull", "condor", "cormorant", "pigeon":
			model = _bird(kind)
		"shore_crab":
			model = _crab()
	_models[kind] = model
	return model

static func _quadruped(kind: String) -> Model:
	var body := Shape.new()
	var model := Model.new()
	# Demi-largeur, hauteur d'épaule, demi-longueur et hauteur de la tête.
	var form: Vector4 = {
		"ewe": Vector4(0.35, 0.62, 0.63, 0.85),
		"stag": Vector4(0.29, 1.13, 0.71, 1.82),
		"dromedary": Vector4(0.47, 1.76, 1.10, 2.98),
		"village_cat": Vector4(0.15, 0.28, 0.36, 0.43),
		"fennec": Vector4(0.18, 0.34, 0.43, 0.52),
		"snow_hare": Vector4(0.16, 0.30, 0.33, 0.48),
		"rock_lizard": Vector4(0.19, 0.14, 0.40, 0.18),
	}[kind]
	var hide: Color = {
		"ewe": Color("#d0c4a8"), "stag": Color("#a76c47"), "dromedary": Color("#ac7652"),
		"village_cat": Color("#be7d53"), "fennec": Color("#dcad75"), "snow_hare": Color("#c9d8db"),
		"rock_lizard": Color("#78815c"),
	}[kind]
	var width := form.x
	var shoulder := form.y
	var length_ := form.z
	var face_size := width * (0.66 if kind in ["ewe", "dromedary"] else 0.74)
	var belly := shoulder * (0.61 if kind == "ewe" else 0.42)
	var tint := hide.lightened(0.21)
	var points := hide.darkened(0.28)
	body.oval(Vector3(0, shoulder, 0), Vector3(width, belly, length_), hide, 7, 0.18)
	body.oval(Vector3(0, shoulder * 0.78, -length_ * 0.27), Vector3(width * 0.79, 0.56 * belly, length_ * 0.74), tint, 6, 0.30)
	match kind:
		"ewe":
			for i in 7:
				var t := i * TAU / 7.0
				body.oval(Vector3(cos(t) * 0.23, 0.74 + 0.038 * (i % 3), sin(t) * 0.43),
					Vector3(0.19, 0.24, 0.27), hide.lightened(0.12 + 0.045 * (i % 3)), 5, t)
		"dromedary":
			body.oval(Vector3(0, shoulder + 0.46, 0.20), Vector3(0.45, 0.66, 0.58), hide.lightened(0.13), 7)
			body.box(Vector3(0, shoulder + 0.19, 0.31), Vector3(0.98, 0.12, 0.98), Color("#9b615f"), 0.04)
		"snow_hare":
			body.oval(Vector3(0, shoulder * 0.90, length_ * 0.48), Vector3(0.20, 0.20, 0.24), tint, 6)
		"rock_lizard", "village_cat":
			for i in 5:
				var z := length_ * (i - 2) * 0.28
				body.stone(Vector3(0, shoulder + belly * 0.71, z), Vector3(width * 1.46, belly * 0.39, length_ * 0.24), points, 0.12 * i)
	var pivot := Vector3(0, shoulder + belly * 0.27, -length_ * 0.58)
	var head := Shape.new()
	var lookout := Vector3(0, form.w - pivot.y, -length_ * (0.83 if kind == "dromedary" else 0.47))
	var face_color := Color("#615058") if kind == "ewe" else hide
	var neck := lookout * 0.67
	head.tube(Vector3.ZERO, neck, face_size * 1.12, face_size * 0.79, face_color, 6)
	head.oval(lookout, Vector3(face_size, face_size * 1.06, face_size * 1.22), face_color.lightened(0.12), 6, 0.16)
	var snout := lookout + Vector3(0, -face_size * 0.26, -face_size * 0.93)
	head.oval(snout, Vector3(face_size * 0.66, face_size * 0.58, face_size * 0.91), tint, 5)
	head.oval(snout - Vector3.BACK * face_size * 0.76, Vector3(0.41, 0.28, 0.27) * face_size, points.darkened(0.17), 5)
	for side: float in [-1, 1]:
		var eye_at := lookout + Vector3(side * face_size * 0.78, face_size * 0.32, -face_size * 0.46)
		head.oval(eye_at, Vector3.ONE * face_size * 0.19, EYE, 5)
		if kind != "rock_lizard":
			var ear := lookout + Vector3(side * face_size * 0.70, face_size * 0.52, face_size * 0.28)
			var tip := ear + _ear_direction(kind, side) * face_size
			head.tube(ear, tip, face_size * 0.36, face_size * 0.07, face_color.lightened(0.07), 4)
			head.face(ear - Vector3.BACK * face_size * 0.27, ear.lerp(tip, 0.51) + Vector3.RIGHT * side * face_size * 0.28,
				tip - Vector3.BACK * face_size * 0.05, Color("#b78379"))
		if kind == "stag":
			var root := lookout + Vector3(0.113 * side, 0.16, 0.02)
			var fork := root + Vector3(0.12 * side, 0.22, 0.10)
			var ivory := Color("#d3b99a")
			head.tube(root, fork, 0.037, 0.025, ivory)
			head.tube(fork, fork + Vector3(0.11 * side, 0.25, 0.08), 0.026, 0.009, ivory)
			head.tube(fork, fork + Vector3(0.08 * side, 0.15, -0.15), 0.024, 0.008, ivory)
	model.add(head, Joint.HEAD, pivot)
	for side: float in [-1, 1]:
		for end: float in [-1, 1]:
			var leg := Shape.new()
			var hip := Vector3(side * width * 0.70, shoulder * (0.84 if kind == "ewe" else 0.91), end * length_ * 0.59)
			var step_out := width * (1.01 if kind == "rock_lizard" else 0.17) * side
			var knee := Vector3(step_out * 0.68, -hip.y * 0.54, end * width * 0.22)
			var toe := Vector3(step_out, -hip.y + width * 0.15, -width * 0.20)
			leg.tube(Vector3.ZERO, knee, width * 0.33, width * 0.20, hide, 5)
			leg.tube(knee, toe, width * 0.20, width * 0.15, hide.darkened(0.16), 5)
			leg.box(toe, Vector3(width * 0.48, width * 0.30, width * 0.62), points)
			model.add(leg, Joint.LEG, hip, side * end, toe - Vector3.UP * width * 0.15)
	var tail := Shape.new()
	var short := kind in ["ewe", "stag", "snow_hare"]
	var rear := Vector3(width * 0.18, width * (1.7 if kind == "village_cat" else 0.27), length_ * (0.40 if short else 0.80))
	tail.tube(Vector3.ZERO, rear, width * 0.42, width * 0.21, hide, 5)
	tail.tube(rear, rear + Vector3(-width * 0.40, width * 0.40, length_ * (0.15 if short else 0.64)), width * 0.21, width * 0.09, tint if kind == "fennec" else points, 5)
	model.add(tail, Joint.TAIL, Vector3(0, shoulder, length_ * 0.77))
	return model.finish(body)

static func _ear_direction(kind: String, side: float) -> Vector3:
	match kind:
		"snow_hare": return Vector3(0.41 * side, 2.16, 0.42)
		"fennec": return Vector3(0.61 * side, 1.97, 0.14)
		"ewe": return Vector3(0.98 * side, 0.08, 0.13)
		"stag": return Vector3(1.0 * side, 0.65, 0.33)
		"dromedary": return Vector3(0.64 * side, 0.61, 0.40)
	return Vector3(0.37 * side, 0.78, 0.04)

static func _bird(kind: String) -> Model:
	var body := Shape.new()
	var model := Model.new()
	# Demi-envergure, longueur du corps et hauteur du poitrail.
	var size: Vector3 = {
		"swallow": Vector3(0.59, 0.29, 0.21), "gull": Vector3(1.32, 0.48, 0.31),
		"condor": Vector3(1.96, 0.70, 0.38), "cormorant": Vector3(1.23, 0.51, 0.31),
		"pigeon": Vector3(0.62, 0.28, 0.30),
	}[kind]
	var pigment: Color = {
		"swallow": Color("#2d4d69"), "gull": Color("#e1e5d8"), "condor": Color("#534751"),
		"cormorant": Color("#354f5a"), "pigeon": Color("#8292a2"),
	}[kind]
	var height := size.z
	var length_ := size.y
	var core := Vector3.UP * height
	var chest := Color("#eee0ca") if kind in ["gull", "swallow", "condor"] else pigment.lightened(0.23)
	body.oval(core, Vector3(length_ * 0.48, height * 0.57, length_), pigment, 7)
	body.oval(core + Vector3(0, -height * 0.16, -length_ * 0.35), Vector3(length_ * 0.41, height * 0.50, length_ * 0.65), chest, 6)
	var neck := Vector3(0, height * 0.72, -length_ * 0.68)
	var head := Shape.new()
	head.oval(neck, Vector3(length_ * 0.29, height * 0.37, length_ * 0.37), pigment.lightened(0.16) if kind != "pigeon" else Color("#4e7777"), 6)
	var bill := Color("#b79157") if kind in ["gull", "condor"] else Color("#805d61")
	head.tube(neck + Vector3(0, -0.04, -length_ * 0.23), neck + Vector3(0, -0.07, -length_ * 0.62), length_ * 0.137, length_ * 0.043, bill, 4)
	for side: float in [-1, 1]:
		var eye_at := neck + Vector3(side * length_ * 0.23, height * 0.12, -length_ * 0.19)
		head.oval(eye_at, Vector3.ONE * length_ * 0.095, EYE, 5)
	model.add(head, Joint.HEAD, core)
	for side: float in [-1, 1]:
		var wing := Shape.new()
		var span := size.x * side
		var wrist := Vector3(span * 0.48, height * 0.32, -length_ * 0.17)
		var tip := Vector3(span, -height * 0.39, length_ * 0.54)
		var elbow := Vector3(span * 0.34, -height * 0.13, length_ * 0.72)
		wing.face(Vector3(0, 0, -length_ * 0.42), wrist, elbow, pigment)
		wing.face(Vector3(0, 0, -length_ * 0.42), elbow, Vector3(0, 0, length_ * 0.59), pigment.darkened(0.12))
		wing.face(wrist, tip, elbow, pigment.darkened(0.22))
		for i in 4:
			var t := 0.20 + i * 0.19
			var feather := elbow.lerp(tip, t)
			wing.face(wrist.lerp(tip, t * 0.70), feather, feather + Vector3(0.13 * span, -0.02, length_ * (0.50 - 0.08 * i)), pigment.darkened(0.20 + 0.065 * i))
		model.add(wing, Joint.WING, core + Vector3(side * length_ * 0.26, 0.06, 0), side)
		var tail := core + Vector3(side * length_ * 0.11, 0.0, length_ * 0.63)
		body.leaf(tail, tail + Vector3(side * length_ * 0.17, -0.034, length_ * 0.80), length_ * 0.15, pigment.darkened(0.19))
		if kind == "pigeon":
			var foot := Shape.new()
			foot.tube(Vector3.ZERO, Vector3(0, -height * 0.64, -0.019), 0.022, 0.016, Color("#ac7277"), 4)
			foot.box(Vector3(0, -height * 0.64, -0.04), Vector3(0.079, 0.026, 0.122), Color("#be8183"))
			model.add(foot, Joint.LEG, Vector3(0.08 * side, height * 0.64 + 0.013, 0.015), side,
				Vector3(0, -height * 0.64 - 0.013, -0.04))
	return model.finish(body)

static func _crab() -> Model:
	var body := Shape.new()
	var model := Model.new()
	var shell := Color("#bb604f")
	body.oval(Vector3.UP * 0.30, Vector3(0.39, 0.18, 0.31), shell, 7)
	body.oval(Vector3.UP * 0.21, Vector3(0.32, 0.12, 0.22), shell.lightened(0.20), 6)
	for side: float in [-1, 1]:
		body.tube(Vector3(0.14 * side, 0.36, -0.19), Vector3(0.17 * side, 0.49, -0.25), 0.028, 0.025, shell, 4)
		body.oval(Vector3(0.17 * side, 0.49, -0.25), Vector3.ONE * 0.046, EYE, 5)
		for i in 3:
			var foot := Shape.new()
			var knee := Vector3(0.27 * side, 0.13, 0.11 + 0.03 * i)
			foot.tube(Vector3.ZERO, knee, 0.047, 0.033, shell, 4)
			var toe := Vector3(0.43 * side, -0.22, knee.z + 0.09)
			foot.tube(knee, toe, 0.034, 0.016, shell.darkened(0.27), 4)
			model.add(foot, Joint.LEG, Vector3(0.27 * side, 0.22, (i - 1) * 0.16), side * (-1.0 if i % 2 == 0 else 1.0),
				toe - Vector3.UP * 0.008)
		var claw := Shape.new()
		var elbow := Vector3(0.17 * side, 0.09, -0.13)
		claw.tube(Vector3.ZERO, elbow, 0.065, 0.058, shell, 5)
		claw.oval(elbow + Vector3(0.026 * side, 0.04, -0.14), Vector3(0.143, 0.12, 0.17), shell.lightened(0.18), 6)
		for tip: float in [-1, 1]:
			claw.tube(elbow + Vector3(tip * 0.087, 0.05, -0.18), elbow + Vector3(tip * 0.042, 0.05, -0.39), 0.057, 0.019, shell, 5)
		model.add(claw, Joint.CLAW, Vector3(0.22 * side, 0.24, -0.22), side)
	return model.finish(body)
