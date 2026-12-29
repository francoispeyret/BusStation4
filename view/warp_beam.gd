extends "res://view/alien_beam.gd"
## Le rayon de la soucoupe, prolongé au-delà du cadre de la caméra commune.

const Run := preload("res://arcade/run.gd")
const ASCENT_SECONDS := 0.26
const HEIGHT := 10.0
const SOURCE_HEIGHT := 64.0


static func arrival(run: Run) -> float:
	# Plusieurs warps peuvent être aspirés au même pas. Seule la dernière
	# destination est visitée, chaque pilote en conserve son propre impact.
	for i in range(run.impacts.size() - 1, -1, -1):
		var hit := run.impacts[i]
		if hit.type == "spell_warp":
			return clampf((run.time - hit.start) / hit.duration, 0.0, 1.0)
	return 1.0


static func drop_height(progress: float) -> float:
	var remaining := 1.0 - clampf(progress / 0.55, 0.0, 1.0)
	return HEIGHT * remaining * remaining


func sample(coach: Transform3D, ground_y: float, p: float, lifting: bool) -> void:
	var strength := smoothstep(0.0, 0.28, p) if lifting else 1.0 - smoothstep(0.32, 0.97, p)
	var ground := Transform3D(Basis(Vector3.UP, coach.basis.get_euler().y), coach.origin)
	ground.origin.y = ground_y + 0.04
	var emitter := ground.origin + Vector3.UP * SOURCE_HEIGHT
	# La phase se rejoint au changement de plan. La lumière remonte puis redescend.
	var clock := p - 1.0 if lifting else p
	show_beam(emitter, ground, strength, clock, true, lifting, false)
