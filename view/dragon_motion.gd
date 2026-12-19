extends RefCounted
## Les trois gestes du Dragon sont indépendants et suivent le temps de course.

const Run := preload("res://arcade/run.gd")


static func pose(joints: Dictionary[String, Node3D], run: Run, still: bool) -> void:
	var wings := 0.0 if still else _progress(run, 0, 2.8)
	var head := 0.0 if still else _progress(run, 1, 3.6)
	var tail := 0.0 if still else _progress(run, 2, 2.4)

	# Deux battements en miroir, de la position repliée vers l’extérieur.
	var flap := 0.42 * pow(sin(TAU * wings), 2)
	joints.leftWing.rotation.z = flap
	joints.rightWing.rotation.z = -flap

	# Regarder de chaque côté, marquer une courte pause puis revenir face à la route.
	var glance := smoothstep(0.0, 0.24, head) - 2.0 * smoothstep(0.31, 0.69, head) \
		+ smoothstep(0.76, 1.0, head)
	joints.head.rotation = Vector3(0.12 * sin(PI * head), 0.56 * glance, -0.09 * glance)

	var sway := sin(PI * tail)
	joints.tail.rotation = Vector3(0.0, 0.13 * cos(2.0 * TAU * tail), 0.23 * sin(2.0 * TAU * tail)) * sway * sway


static func _progress(run: Run, gesture: int, duration: float) -> float:
	# Dans chaque période, un départ aléatoire laisse la place à un geste entier
	# de 10 % de la période. Aucun tirage de simulation ni mémoire des images.
	var t := run.time / duration
	var key := Vector4i(run.course_seed, run.player_index, gesture, floori(t / 10.0))
	var start := 9.0 * float(hash(key) % 10000) / 10000.0
	var progress := fmod(t, 10.0) - start
	return progress if progress > 0.0 and progress < 1.0 else 0.0
