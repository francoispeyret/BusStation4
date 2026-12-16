extends RefCounted
## Carrosseries peintes des nouveaux véhicules, orientées vers -Z.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Village := preload("res://view/biomes/village_decor.gd")
const Car := preload("res://view/traffic_car.gd")
const RUBBER := Color("#272a30")
const STEEL := Color("#3d4851")
const CHROME := Color("#bac4bf")
const GLASS := Color("#507485")
const LIGHT := Color("#fff1c8")
const REAR := Color("#f44e40")
static var _models: Dictionary[String, Mesh] = {}
static var _rigid_paints: Dictionary[Material, ShaderMaterial] = {}


static func model(kind: String, color_index := 0) -> Mesh:
	var color: Color = Car.PALETTE[posmod(color_index, Car.PALETTE.size())]
	var key := "%s_%d" % [kind, color_index] if kind in ["motorcycle", "chopper", "convertible"] else kind
	if _models.has(key):
		return _models[key]
	var shape := Shape.new()
	var result: Mesh
	match kind:
		"tractor":
			# Le tracteur du village pointe vers +Z.
			result = Village.make("villageTractor")
		"motorcycle", "chopper":
			_motorcycle(shape, kind == "chopper", color)
		"convertible":
			_convertible(shape, color)
		"delivery_van", "work_van":
			_van(shape, kind == "work_van")
		"garbage_truck":
			_garbage_truck(shape)
		_:
			return null
	if result == null:
		result = shape.mesh()
	# La vue applique déjà la courbure à la pose et aux phares du véhicule.
	for index in result.get_surface_count():
		var source := result.surface_get_material(index)
		if not _rigid_paints.has(source):
			var paint := source.duplicate() as ShaderMaterial
			paint.set_shader_parameter("curvature", 0.0)
			paint.set_shader_parameter(&"road_item", true)
			_rigid_paints[source] = paint
		result.surface_set_material(index, _rigid_paints[source])
	_models[key] = result
	return result


static func headlight(kind: String) -> Vector3:
	match kind:
		"motorcycle": return Vector3(0, 0.86, -0.91)
		"chopper": return Vector3(0, 0.88, -1.00)
		"tractor": return Vector3(0, 1.28, -2.13)
		"convertible": return Vector3(0, 0.63, -1.97)
		"garbage_truck": return Vector3(0, 0.75, -3.04)
	return Vector3(0, 0.66, -2.45)


static func _wheel(shape: Shape, center: Vector3, radius: float, width: float, side: float) -> void:
	var axis := Vector3.RIGHT * width * 0.5
	shape.tube(center - axis, center + axis, radius, radius, RUBBER, 12)
	for outward: float in ([-1.0, 1.0] if side == 0.0 else [side]):
		var hub := center + outward * axis
		var hub_end := hub + Vector3.RIGHT * outward * 0.021
		shape.tube(hub, hub_end, radius * 0.66, radius * 0.66, CHROME, 10)
		shape.tube(hub_end, hub_end + Vector3.RIGHT * outward * 0.012, radius * 0.30, radius * 0.30, STEEL, 8)


static func _motorcycle(shape: Shape, chopper: bool, color: Color) -> void:
	var rear := Vector3(0, 0.31, 0.74 if chopper else 0.67)
	var front := Vector3(0, 0.32, -1.00 if chopper else -0.76)
	for center: Vector3 in [front, rear]:
		_wheel(shape, center, center.y, 0.19 if chopper else 0.16, 0.0)
	var tank := Vector3(0, 0.85 if chopper else 0.88, -0.10)
	var seat := Vector3(0, 0.71 if chopper else 0.85, 0.39)
	var grips := Vector3(0, 1.16 if chopper else 0.99, -0.47)
	var motor := seat * Vector3(1, 0.65, 0.20)
	shape.oval(tank, Vector3(0.25, 0.15, 0.38), color, 8)
	shape.oval(seat, Vector3(0.23, 0.075, 0.31), RUBBER, 8)
	shape.box(motor, Vector3(0.42, 0.39, 0.42), STEEL)
	shape.oval(rear + Vector3.UP * 0.31, Vector3(0.21, 0.065, 0.36), color, 8)
	var lamp := headlight("chopper" if chopper else "motorcycle")
	shape.oval(lamp + Vector3.BACK * 0.06, Vector3(0.16, 0.11, 0.10), color.darkened(0.22), 8)
	shape.lamp_box(lamp, Vector3(0.22, 0.14, 0.043), LIGHT)
	shape.lamp_box(rear + Vector3(0, 0.35, 0.28), Vector3(0.23, 0.09, 0.037), REAR)
	if not chopper:
		shape.oval(Vector3(0, 0.73, -0.47), Vector3(0.34, 0.26, 0.34), color, 8)
		shape.box(Vector3(0, 1.02, -0.66), Vector3(0.36, 0.18, 0.043), GLASS)
		shape.lamp_box(lamp - Vector3.BACK * 0.018, Vector3(0.26, 0.10, 0.04), LIGHT)
	var body := Color("#67453a") if chopper else Color("#273e56")
	var helmet := Color("#c7a355") if chopper else Color("#e6ebe7")
	var hip := seat + Vector3.UP * 0.10
	var shoulder := hip + Vector3(0, 0.38, -0.09 if chopper else -0.29)
	shape.tube(hip, shoulder, 0.19, 0.22, body, 8)
	shape.oval(shoulder + Vector3(0, 0.16, -0.045), Vector3(0.15, 0.19, 0.16), helmet, 10)
	shape.box(shoulder + Vector3(0, 0.17, -0.181), Vector3(0.22, 0.09, 0.028), STEEL)
	for side: float in [-1, 1]:
		var across := Vector3.RIGHT * side
		var grip := grips + across * (0.45 if chopper else 0.38)
		shape.tube(front + across * 0.14, grips + across * 0.12, 0.046, 0.042, CHROME, 6)
		shape.tube(grips, grip, 0.032, 0.035, CHROME, 6)
		shape.tube(rear + across * 0.16, motor + across * 0.18, 0.055, 0.051, STEEL, 6)
		if chopper or side > 0.0:
			shape.tube(motor + across * 0.23, rear + across * 0.25 + Vector3.BACK * 0.25,
				0.056, 0.062, CHROME, 8)
		var knee := hip + across * 0.25 + Vector3(0, -0.13, -0.35)
		var foot := motor + across * 0.27 + Vector3(0, -0.10, -0.22 if chopper else 0.33)
		shape.tube(hip + across * 0.13, knee, 0.105, 0.086, body, 6)
		shape.tube(knee, foot, 0.086, 0.06, body, 6)
		shape.box(foot, Vector3(0.15, 0.11, 0.23), RUBBER)
		var elbow := shoulder + across * 0.31 + Vector3(0, -0.20, -0.13)
		shape.tube(shoulder + across * 0.15, elbow, 0.08, 0.068, body, 6)
		shape.tube(elbow, grip, 0.066, 0.052, body, 6)
		shape.oval(grip, Vector3(0.069, 0.052, 0.056), RUBBER, 6)


static func _convertible(shape: Shape, color: Color) -> void:
	shape.box(Vector3(0, 0.45, 0), Vector3(1.62, 0.30, 3.75), STEEL)
	shape.box(Vector3(0, 0.66, -1.11), Vector3(1.80, 0.25, 1.71), color)
	shape.box(Vector3(0, 0.69, 1.30), Vector3(1.78, 0.25, 1.29), color)
	shape.box(Vector3(0, 0.55, -1.96), Vector3(1.55, 0.12, 0.12), CHROME)
	shape.box(Vector3(0, 0.55, 1.96), Vector3(1.57, 0.12, 0.10), CHROME)
	var lower_left := Vector3(-0.77, 0.80, -0.55)
	var lower_right := Vector3(0.77, 0.80, -0.55)
	var upper_left := Vector3(-0.68, 1.23, -0.23)
	var upper_right := Vector3(0.68, 1.23, -0.23)
	shape.quad(lower_left, lower_right, upper_right, upper_left, GLASS)
	shape.quad(lower_right, lower_left, upper_left, upper_right, GLASS.lightened(0.22))
	shape.tube(upper_left, upper_right, 0.031, 0.031, CHROME, 6)
	for side: float in [-1, 1]:
		shape.box(Vector3(side * 0.85, 0.67, 0.08), Vector3(0.19, 0.30, 1.48), color)
		shape.box(Vector3(side * 0.39, 0.82, 0.53), Vector3(0.46, 0.48, 0.33), Color("#bc8d66"))
		shape.tube(lower_left if side < 0 else lower_right, upper_left if side < 0 else upper_right,
			0.035, 0.029, CHROME, 6)
		shape.lamp_box(Vector3(side * 0.66, 0.66, -1.97), Vector3(0.24, 0.12, 0.060), LIGHT)
		shape.lamp_box(Vector3(side * 0.68, 0.67, 1.96), Vector3(0.23, 0.13, 0.060), REAR)
		for z: float in [-1.22, 1.25]:
			_wheel(shape, Vector3(side * 0.81, 0.31, z), 0.31, 0.25, side)


static func _van(shape: Shape, work: bool) -> void:
	var paint := Color("#eeb440") if work else Color("#e5e0c7")
	var accent := Color("#344a61") if work else Color("#16877e")
	shape.box(Vector3(0, 0.52, 0), Vector3(1.92, 0.50, 4.77), STEEL)
	_cab(shape, paint, -1.05, 0.89, 2.30)
	shape.box(Vector3(0, 1.40, 0.97), Vector3(2.04, 2.14, 2.87), paint)
	shape.box(Vector3(0, 2.47, 0.96), Vector3(1.90, 0.12, 2.70), paint.lightened(0.21))
	shape.box(Vector3(0, 1.45, 2.412), Vector3(0.026, 1.82, 0.024), STEEL)
	shape.box(Vector3(-0.12, 1.15, 2.427), Vector3(0.12, 0.046, 0.025), CHROME)
	for side: float in [-1, 1]:
		shape.box(Vector3(side * 1.028, 0.80, 0.75), Vector3(0.033, 0.26, 3.18), accent)
		shape.lamp_box(Vector3(side * 0.88, 0.79, 2.42), Vector3(0.17, 0.37, 0.051), REAR)
		for z: float in [-1.54, 1.52]:
			_wheel(shape, Vector3(side * 0.90, 0.37, z), 0.37, 0.30, side)
		if work:
			shape.tube(Vector3(side * 0.59, 2.60, -1.03), Vector3(side * 0.59, 2.60, 2.04),
				0.035, 0.035, STEEL, 6)
			for index in 5:
				shape.box(Vector3(side * (0.34 + 0.125 * index), 0.60, 2.423),
					Vector3(0.057, 0.18, 0.045), accent)
		else:
			# Colis peint sur les deux panneaux.
			shape.box(Vector3(side * 1.025, 1.58, 0.96), Vector3(0.024, 0.57, 0.64), accent)
			shape.box(Vector3(side * 1.041, 1.71, 0.96), Vector3(0.018, 0.26, 0.09), Color("#ffdc7e"))


static func _cab(shape: Shape, paint: Color, center_z: float, half_width: float, roof: float) -> void:
	var front := center_z - 1.37
	var belt := roof - 0.52
	shape.box(Vector3(0, (0.49 + belt) * 0.5, center_z), Vector3(2.0 * half_width, belt - 0.49, 2.70), paint)
	shape.box(Vector3(0, roof - 0.26, center_z + 0.12),
		Vector3(1.88 * half_width, 0.55, 1.72), GLASS)
	shape.box(Vector3(0, roof + 0.04, center_z + 0.12),
		Vector3(1.96 * half_width, 0.12, 1.79), paint.lightened(0.17))
	shape.box(Vector3(0, 0.81, front), Vector3(0.93, 0.26, 0.05), STEEL)
	shape.box(Vector3(0, 0.52, front), Vector3(2.07 * half_width, 0.15, 0.08), STEEL)
	for side: float in [-1, 1]:
		shape.box(Vector3(side * (half_width + 0.08), roof - 0.29, center_z - 0.55),
			Vector3(0.17, 0.22, 0.12), STEEL)
		shape.lamp_box(Vector3(side * (half_width - 0.18), 0.75, front),
			Vector3(0.27, 0.16, 0.06), LIGHT)


static func _garbage_truck(shape: Shape) -> void:
	var paint := Color("#588878")
	var bin := Color("#346152")
	var safety := Color("#e3bb63")
	_cab(shape, paint, -1.62, 1.02, 2.59)
	shape.box(Vector3(0, 0.60, 0.12), Vector3(2.03, 0.53, 5.85), STEEL)
	var lower := Shape.ring(Vector3(0, 0.93, 0.96), Vector2(1.51, 2.65), 4, PI * 0.25)
	var middle := Shape.ring(Vector3(0, 2.42, 0.99), Vector2(1.65, 2.69), 4, PI * 0.25)
	var roof := Shape.ring(Vector3(0, 2.92, 0.78), Vector2(1.35, 2.37), 4, PI * 0.25)
	shape.bands(lower, middle, bin)
	shape.bands(middle, roof, paint)
	shape.cap(roof, Vector3(0, 2.92, 0.78), paint.lightened(0.15), true)
	shape.box(Vector3(0, 1.23, 2.92), Vector3(1.89, 0.65, 0.22), STEEL)
	shape.box(Vector3(0, 0.77, 2.97), Vector3(2.10, 0.14, 0.20), safety)
	for side: float in [-1, 1]:
		shape.lamp_box(Vector3(side * 0.93, 0.82, 3.073), Vector3(0.18, 0.16, 0.025), REAR)
		shape.box(Vector3(side * 1.18, 1.27, 0.87), Vector3(0.039, 0.17, 2.58), safety)
		for z: float in [-1.89, 1.23, 2.10]:
			_wheel(shape, Vector3(side * 0.99, 0.46, z), 0.46, 0.39, side)
