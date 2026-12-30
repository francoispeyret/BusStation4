extends Node3D
## Invocations attachées au pilote. Les trajectoires se déduisent de l’âge du
## sort et des cibles enregistrées par la simulation, même après une reprise.

const FX := preload("res://view/projectile_fx.gd")
const Rabbit := preload("res://view/giants/rabbit.gd")
const GOLD := Color("#ffd745")
const PINK := Color("#ff3886")
const FORMS := {"ultra_rabbit": Rabbit}

var _models: Dictionary[int, Rabbit] = {}
var _fx := FX.new()
var _reduced := false


func _ready() -> void:
	add_child(_fx)


func _model(index: int) -> Rabbit:
	if not _models.has(index):
		var node := Rabbit.new()
		node.name = "ultra_rabbit" + str(index)
		add_child(node)
		node._glow.hide()
		node._rim.hide()
		for piece: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_models[index] = node
	var result := _models[index]
	result.show()
	return result


func render_run(run, _camera: Camera3D, showroom: bool, reduced: bool, stage, partner_stage) -> void:
	for node: Node3D in _models.values():
		node.hide()
	_reduced = reduced
	_fx.begin_frame()
	if not showroom:
		for player in run.contact_drivers():
			if not player.epics.has("ultra_rabbit"):
				continue
			var spell: Dictionary = player.epics.ultra_rabbit
			var t: float = 0.0 if reduced else spell.age
			var left: float = spell.duration - spell.age
			var reveal := 1.0 if reduced else clampf(smoothstep(-0.02, 0.27, t) * smoothstep(0.0, 0.30, left), 0.001, 1.0)
			_rabbit(_model(player.player_index), player, stage if player == run else partner_stage, t, reveal)
	_fx.end_frame()


func _rabbit(rabbit: Rabbit, player, stage, t: float, reveal: float) -> void:
	if stage == null:
		rabbit.hide()
		return
	var coach: Transform3D = stage.coach.global_transform
	var side := -1.0 if player.player_index == 0 else 1.0
	var bob := absf(sin(t * 3.1))
	var anchor := coach * Vector3(side * 2.52, stage.model.height * 0.79 + bob * 0.42, 0.12)
	var basis := Basis.from_scale(Vector3(-side, 1, 1) * 0.066 * reveal) * Basis(Vector3.UP, -0.58)
	rabbit.global_transform = Transform3D(coach.basis * basis, anchor)
	rabbit.sample(t * 1.75, _reduced)
	_fx._stamp(FX.Form.RING, anchor, reveal * 1.28, PINK, 0.92, coach.basis)
	_fx._stamp(FX.Form.HALO, anchor + coach.basis.y, 1.72, PINK, 0.32)
	if _reduced:
		return
	# Une spirale de ressort comprime puis soulève le familier.
	var point := anchor
	for j in 36:
		var p := (j + 1.0) / 36.0
		var a := p * TAU * 3.0 - t * 5.0
		var next := anchor + coach.basis * Vector3(cos(a) * 0.57, -p * (0.68 + bob * 0.85), sin(a) * 0.57)
		_fx._ribbon(point, next, 0.13, PINK.lerp(GOLD, p), reveal * (1.0 - p * 0.65))
		point = next
	for j in 26:
		var p := fposmod(t * 0.94 + j * 0.618, 1.0)
		var a := j * 2.399 + t * 1.4
		var star := anchor + coach.basis * Vector3(cos(a) * 1.34, p * 3.10, sin(a) * 1.34)
		_fx._stamp(FX.Form.STAR, star, 0.30 * (1.0 - p), PINK if j % 3 else GOLD, 0.90 * reveal)
