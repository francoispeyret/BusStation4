extends RefCounted
## Rotation autour du pied du sapin, à l'opposé du bitume. Les arbres du décor
## restent dans leur MultiMesh et gardent leur pose après le retour à la conduite.

const Gwen := preload("res://arcade/bosses/gwen.gd")
const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Grid := preload("res://view/biomes/terrain_grid.gd")

var batch: MultiMesh
var index: int
var start: Transform3D
var impact: float
var axis: Vector3
var angle: float
var sink := 0.0


func _init(pose: Transform3D, z: float, height: float, at: float, ground: Grid) -> void:
	start = pose
	impact = at
	var side := signf(pose.origin.x - Road.road_x(z))
	var direction := Vector3(side, 0, 0.55 * sin(z * 2.71)).normalized()
	axis = Vector3.UP.cross(direction)
	# La cime s'appuie sur le talus, même si la pente remonte fortement.
	var reach := height * 0.73
	var top := pose.origin + direction * reach
	var rise := ground.height(top.x, z - direction.z * reach, false) - pose.origin.y
	angle = PI * 0.5 - atan2(rise + height * 0.10, reach)


func sample(elapsed: float, reduced: bool) -> Basis:
	var t := clampf((elapsed - impact) / Gwen.FOREST_FALL, 0.0, 1.0)
	var fall := t * (0.78 + t * 0.22)
	if not reduced:
		var bounce := clampf((elapsed - impact - Gwen.FOREST_FALL) / 0.30, 0.0, 1.0)
		fall -= 0.067 * sin(PI * bounce)
	return Basis(axis, angle * fall) * start.basis


func update(elapsed: float, reduced: bool) -> void:
	var foot := start.origin
	foot.y -= sink * smoothstep(impact, impact + Gwen.FOREST_FALL, elapsed)
	batch.set_instance_transform(index, Transform3D(sample(elapsed, reduced), foot))


static func collect(population: Node, ground: Grid, boss: Gwen, falls: Array) -> void:
	for group in population.get_children():
		if not group is MultiMeshInstance3D or group.name not in [
				"cedar0", "cedar1", "cedar2", "fir0", "fir1", "fir2", "fir_copse", "pine_copse"]:
			continue
		var multi: MultiMesh = group.multimesh
		for i in multi.instance_count:
			var pose := multi.get_instance_transform(i)
			var z := ground.start - pose.origin.z
			var at := boss.tree_contact(ground.run, pose.origin.x, z)
			if at == INF:
				continue
			# Les cimes vont sortir du volume fixe du bosquet. Laisser Godot
			# suivre les nouvelles poses pendant et après la chute.
			if multi.custom_aabb != AABB():
				multi.custom_aabb = AABB()
				group.extra_cull_margin = Terrain.BEND_MARGIN
			var tree := new(pose, z, multi.mesh.get_aabb().size.y * pose.basis.y.length(), at, ground)
			# Le pied des grands cèdres contient aussi les racines, rochers et fougères.
			# Les enfouir pendant le basculement pour les garder au ras du sol.
			if group.name.begins_with("cedar"):
				tree.sink = 2.8
			elif group.name.ends_with("_copse"):
				tree.sink = 3.8
			tree.batch = multi
			tree.index = i
			falls.append(tree)
