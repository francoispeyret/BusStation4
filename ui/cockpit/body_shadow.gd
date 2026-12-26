extends SubViewport
## Deux vues des mêmes maillages. Le soleil voit aussi la coque, la lumière
## diffuse renvoyée par l’habitacle n’est occultée que par les pièces intérieures.

const SPAN := 22.0
const SUN := 1
const BOUNCE := 2
const FREE_STANDING := [&"Wheel", &"Horn", &"Visor", &"Mirror", &"Pine",
	&"Objectives", &"Ranking", &"ObjectiveSheet", &"RankingSheet"]

var interior := SubViewport.new()
var _camera := Camera3D.new()
var _depth := ShaderMaterial.new()
var _strip: ShaderMaterial
var _casters: Dictionary[MeshInstance3D, MeshInstance3D] = {}
var _roof: Array[StringName] = []
var _offsets := Vector4.ZERO
var _last := Vector3.ZERO


func setup(body: MeshInstance3D) -> void:
	name = "BodyShadow"
	size = Vector2i(1024, 1024)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
	_prepare_camera(self, _camera, SUN, SPAN)
	_depth.shader = preload("res://ui/cockpit/body_depth.gdshader")
	_strip = _depth.duplicate()
	_strip.set_shader_parameter(&"key_strip", true)
	body.reparent(self, false)
	body.material_override = _depth
	body.layers = SUN
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	interior.name = "InteriorShadow"
	interior.size = Vector2i(1024, 640)
	interior.transparent_bg = true
	interior.render_target_update_mode = UPDATE_DISABLED
	add_child(interior)
	# Même monde 3D et même géométrie pour les deux angles de projection.
	var fill := Camera3D.new()
	_prepare_camera(interior, fill, BOUNCE, 12.5)
	fill.position.z = 12.0
	RenderingServer.frame_pre_draw.connect(_sync)


func _prepare_camera(view: SubViewport, camera: Camera3D, mask: int, extent: float) -> void:
	camera.cull_mask = mask
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = extent
	camera.far = 82
	camera.environment = Environment.new()
	view.add_child(camera)


func track(part: MeshInstance3D, roof: bool, material: ShaderMaterial, sliding: bool) -> void:
	# La planche et les supports fixes sont des surfaces réceptrices. Les inclure
	# dans la passe solaire occulterait toutes les commandes côté pare-brise.
	if part.name in [&"Roof", &"LeftPost", &"RightPost", &"Dashboard", &"Sockets", &"Keybeds", &"Glass"]:
		return
	var caster := MeshInstance3D.new()
	caster.name = part.name
	caster.mesh = part.mesh
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caster.layers = BOUNCE
	caster.material_override = _strip if sliding else _depth
	var index := FREE_STANDING.find(part.name)
	if index >= 0:
		# La carte solaire identifie chaque pièce en bleu afin d’ignorer
		# son propre dos même quand le soleil rase le bord d’une fiche.
		var id := float(index + 1) / (FREE_STANDING.size() + 1)
		var depth := _depth.duplicate() as ShaderMaterial
		depth.set_shader_parameter(&"caster_id", id)
		material.set_shader_parameter(&"receiver_id", id)
		caster.material_override = depth
		caster.layers |= SUN
	add_child(caster)
	_casters[part] = caster
	if roof:
		_roof.append(part.name)


func bind_maps(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"body_map", get_texture())
	material.set_shader_parameter(&"interior_map", interior.get_texture())


func set_offsets(offsets: Vector4) -> void:
	_offsets = offsets
	RenderingServer.global_shader_parameter_set(&"cabin_offsets", offsets)


# Les Tween des fiches et des touches sont évalués après _process. Relever les
# poses juste avant le rendu permet de suivre aussi les gestes à soleil fixe.
func _sync() -> void:
	if _last == Vector3.ZERO:
		return
	for part in _casters:
		var caster := _casters[part]
		var pose := part.transform
		var offset := Vector2(_offsets.z, _offsets.w) if part.name in _roof else Vector2(_offsets.x, _offsets.y)
		pose.origin -= Vector3(offset.x, offset.y, 0)
		if caster.visible == part.visible and (not part.visible or caster.transform.is_equal_approx(pose)):
			continue
		caster.visible = part.visible
		caster.transform = pose
		caster.force_update_transform()
		if caster.layers & SUN:
			render_target_update_mode = UPDATE_ONCE
		interior.render_target_update_mode = UPDATE_ONCE


func project(direction: Vector3) -> void:
	if direction.is_equal_approx(_last):
		return
	_last = direction
	# Une base continue du soleil rasant jusqu’au zénith.
	var right := Quaternion(Vector3.UP, direction) * Vector3.RIGHT
	_camera.transform = Transform3D(Basis(right, direction.cross(right), direction), direction * 40.0)
	RenderingServer.global_shader_parameter_set(&"cabin_shadow_axis", right / SPAN)
	render_target_update_mode = UPDATE_ONCE
	interior.render_target_update_mode = UPDATE_ONCE


func suspend() -> void:
	render_target_update_mode = UPDATE_DISABLED
	interior.render_target_update_mode = UPDATE_DISABLED
	_last = Vector3.ZERO
