extends RefCounted
## Chaînes à deux segments. La cible suit la facette sous le pied, même en dévers.

const Grid := preload("res://view/biomes/terrain_grid.gd")

class Leg:
	var hip: int
	var knee: int
	var ankle: int
	var side: float
	var hind: bool
	var phase: float
	var upper: Vector3
	var lower: Vector3
	var foot: Vector3
	var pole: Vector3
	var length_a: float
	var length_b: float
	var sole: Vector3

var legs: Array[Leg] = []
var _rig: Skeleton3D
static var _soles: Dictionary[String, Vector2] = {}
var _shoe: Vector2

func _init(rig: Skeleton3D, kind: String) -> void:
	_rig = rig
	if kind.begins_with("walker"):
		# Le talon et la pointe sont à des distances différentes de la cheville
		# selon la chaussure. Mesurer une seule fois les sommets près du sol.
		if not _soles.has(kind):
			var body := rig.get_node("Body") as MeshInstance3D
			var vertices: PackedVector3Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var ends := Vector2.ZERO
			for point in vertices:
				if point.y < 0.015:
					ends.x = minf(ends.x, point.z)
					ends.y = maxf(ends.y, point.z)
			_soles[kind] = ends
		_shoe = _soles[kind]
	for side: int in [-1, 1]:
		var suffix := "L" if side < 0 else "R"
		if kind == "shore_crab":
			for i in 4:
				var end := "ABCD"[i] + suffix
				_add("Leg" + end, "Knee" + end, "Foot" + end, side, i % 2 == 1, i * PI * 0.50)
		elif rig.find_bone("Leg" + suffix) >= 0:
			_add("Leg" + suffix, "Knee" + suffix, "Foot" + suffix, side, false, 0.0)
		elif rig.find_bone("Front" + suffix) >= 0:
			_add("Front" + suffix, "FrontKnee" + suffix, "FrontFoot" + suffix, side, false, 0.0)
			# À l'amble, le postérieur précède l'antérieur du même côté.
			var lag := 0.72 if kind == "dromedary" else 2.45
			_add("Back" + suffix, "BackKnee" + suffix, "BackFoot" + suffix, side, true, lag)

func _add(top: String, middle: String, bottom: String, side: int, hind: bool, lag: float) -> void:
	var leg := Leg.new()
	leg.hip = _rig.find_bone(top)
	leg.knee = _rig.find_bone(middle)
	leg.ankle = _rig.find_bone(bottom)
	leg.side = side
	leg.hind = hind
	leg.phase = lag + (PI if side < 0 else 0.0)
	leg.upper = _rig.get_bone_rest(leg.knee).origin
	leg.lower = _rig.get_bone_rest(leg.ankle).origin
	leg.foot = _rig.get_bone_global_rest(leg.ankle).origin
	leg.sole = Vector3.DOWN * leg.foot.y
	leg.length_a = leg.upper.length()
	leg.length_b = leg.lower.length()
	# Le plan de flexion vient du modèle, y compris pour les pattes écartées du crabe.
	leg.pole = leg.upper.slide((leg.upper + leg.lower).normalized()).normalized()
	if leg.pole.is_zero_approx():
		leg.pole = Vector3.FORWARD
	legs.append(leg)

func plant(pose: Transform3D, grid: Grid, motion: String, cycle: float, stride: float,
		step_size: float, rise: float) -> void:
	var vertical := pose.basis.inverse() * Vector3.UP
	var root := _rig.get_bone_pose(0)
	for leg in legs:
		var step := cycle + leg.phase
		# Le pied recule à la vitesse du corps en appui et revient en arc.
		var u := fposmod(step - PI * 0.5, TAU) / PI
		var swing := (1.0 - 2.0 * u if u < 1.0 else -cos(PI * (u - 1.0))) * stride
		var lift := maxf(0.0, cos(step)) * stride
		var travel := Vector3.FORWARD * swing * step_size
		var clearance := lift * minf(0.13, 0.34 * step_size)
		match motion:
			"scuttle":
				travel = Vector3.RIGHT * swing * step_size
			"hop":
				travel.z = rise * (0.32 if leg.hind else -0.22)
				clearance = rise * (1.14 if leg.hind else 1.03)
			"ski":
				travel = Vector3.FORWARD * leg.side * sin(cycle) * 0.13
				clearance = 0.0
		var target := leg.foot + travel
		var contact := pose * (target + leg.sole)
		var floor_y := grid.height(contact.x, grid.start - contact.z)
		target += vertical * (floor_y + clearance - 0.006 - contact.y)
		_solve(leg, root, target)

# Un cycle couvre deux pas. Le talon se pose avant que la pointe opposée ne
# quitte le sol. Pendant l'appui, la semelle recule de la distance parcourue.
func walk(cycle: float, stride: float, step_size: float, ground: float) -> void:
	var root := _rig.get_bone_pose(0)
	for leg in legs:
		var u := fposmod(cycle + leg.phase, TAU) / TAU
		var recovery := clampf((u - 0.61) / 0.39, 0.0, 1.0)
		var forward := 1.0 - 4.0 * u + 4.0 * smoothstep(0.0, 1.0, recovery)
		var heel := 1.0 - smoothstep(0.0, 0.105, u) + smoothstep(0.85, 0.98, u)
		var push := smoothstep(0.345, 0.66, u) - smoothstep(0.66, 0.89, u)
		var pitch := (0.205 * heel - 0.56 * push) * stride
		var roll := Quaternion(Vector3.RIGHT, pitch)
		var pivot := leg.sole
		pivot.z = (_shoe.y if pitch > 0.0 else _shoe.x) - leg.foot.z
		var target := leg.foot + pivot - roll * pivot
		target.x -= leg.side * absf(leg.foot.x) * 0.34 * stride
		target.z -= forward * step_size * stride
		var lift := sin(PI * recovery)
		target.y += ground + 0.18 * step_size * lift * lift * stride
		_solve(leg, root, target, roll)

# Sur l’asphalte, une seule patte avant se replie. Les autres restent en appui.
func plant_on_road(side: float, lift: float) -> void:
	var root := _rig.get_bone_pose(0)
	for leg in legs:
		var target := leg.foot
		if not leg.hind and leg.side == side:
			target += Vector3(0.0, lift, -0.45 * lift)
		_solve(leg, root, target)

func _solve(leg: Leg, root: Transform3D, target: Vector3, ankle := Quaternion.IDENTITY) -> void:
	var hip := root * _rig.get_bone_rest(leg.hip).origin
	var axis := target - hip
	var distance := maxf(axis.length(), 0.001)
	axis /= distance
	var a := leg.length_a
	var b := leg.length_b
	# Une marche à la jonction de deux triangles peut dépasser la portée du membre.
	var stretch := clampf(distance / (a + b), 1.0, 1.55)
	var d := clampf(distance / stretch, absf(a - b) + 0.0001, a + b)
	var projection := (a * a + d * d - b * b) / (2.0 * d)
	var bend := leg.pole.slide(axis).normalized()
	var knee := axis * projection + bend * sqrt(maxf(0.0, a * a - projection * projection))
	var upper := Quaternion(leg.upper.normalized(), knee.normalized())
	var lower := Quaternion(leg.lower.normalized(), (axis * d - knee).normalized())
	_rig.set_bone_pose_rotation(leg.hip, root.basis.get_rotation_quaternion().inverse() * upper)
	_rig.set_bone_pose_position(leg.knee, leg.upper * stretch)
	_rig.set_bone_pose_rotation(leg.knee, upper.inverse() * lower)
	_rig.set_bone_pose_position(leg.ankle, leg.lower * stretch)
	_rig.set_bone_pose_rotation(leg.ankle, lower.inverse() * ankle)
