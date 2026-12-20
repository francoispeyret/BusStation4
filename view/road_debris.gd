extends MultiMeshInstance3D
## Les fragments suivent une trajectoire balistique calculée depuis le point du choc.

const CAPACITY := 96
const STONE := {"size": Vector3(0.20, 0.14, 0.18), "colors": [Color("#8c7869"), Color("#dfc5a1")]}
const LEAVES := {"size": Vector3(0.14, 0.035, 0.34), "colors": [Color("#619849"), Color("#d5c171")]}
const MATERIALS := {
	"pothole": {"size": Vector3(0.17, 0.08, 0.14), "colors": [Color("#49515a"), Color("#a3abb3")]},
	"boulder": STONE, "rockfall": STONE,
	"tree_trunk": {"size": Vector3(0.09, 0.06, 0.38), "colors": [Color("#995c36"), Color("#ffc685")]},
	"fallen_fir": LEAVES, "branch": LEAVES,
	"delivery_box": {"size": Vector3(0.45, 0.035, 0.52), "colors": [Color("#c88146"), Color("#ffdc99")]},
	"cow_pat": {"size": Vector3(0.17, 0.13, 0.20), "colors": [Color("#57361f"), Color("#906032")]},
	"sand_pile": {"size": Vector3(0.19, 0.12, 0.23), "colors": [Color("#dda560"), Color("#ffe4a0")]},
	"jackie_hotdog": {"size": Vector3(0.14, 0.10, 0.25), "colors": [Color("#fcad42"), Color("#ed5735")]},
}
var count := 0


func _init() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0


func scatter(frame: Transform3D, hit: Dictionary, age: float, reduced: bool) -> void:
	var material: Dictionary = MATERIALS[hit.type]
	var size: Vector3 = material.size
	var vigor := 0.45 if reduced else clampf(0.70 + hit.speed * 0.018, 0.70, 1.45)
	for i in (4 if reduced else 14):
		if count == CAPACITY:
			return
		var phase := fposmod((i + 1) * 0.618034 + hit.object_id * 0.127, 1.0)
		var t := age - 0.012 * (i % 3)
		var p: float = t / (hit.duration * (0.65 + 0.35 * phase))
		if t < 0.0 or p >= 1.0:
			continue
		var side := 1.0 if i % 2 else -1.0
		var speed := vigor * (4.4 + phase * 4.8)
		var offset := Vector3(side * (0.48 + speed * t), 0.12 + (speed - 16.0 * t) * t,
			0.6 * cos(phase * TAU) - minf(hit.speed * 0.21, 8.0) * t)
		# Une fois au sol, les fragments finissent leur glissade en s’effaçant.
		offset.y = maxf(0.06, offset.y)
		var spin := phase * TAU + side * t * vigor * 12.0
		var pose := Basis.from_euler(Vector3(spin, phase * TAU, spin * 0.7))
		var scale_factor := (0.62 + 0.68 * phase) * (1.0 - 0.44 * p)
		var tint: Color = material.colors[int(phase * 2.0)]
		tint.a = 1.0 - smoothstep(0.52, 1.0, p)
		multimesh.set_instance_transform(count, frame * Transform3D(pose * Basis.from_scale(size * scale_factor), offset))
		multimesh.set_instance_color(count, tint)
		count += 1
