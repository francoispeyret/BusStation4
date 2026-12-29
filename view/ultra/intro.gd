extends ColorRect
## Une horloge de présentation en secondes, indépendante du temps de course.
## En cas de double invocation, les deux plans précèdent la même trame de jeu.

const Stage := preload("res://view/ultra/stage.gd")
const Audio := preload("res://audio/arcade_audio.gd")
const DURATION := 4.0
const EAGLES := preload("res://audio/ultra-eagles.wav")
const RAM := preload("res://audio/ultra-ram.wav")
# Instant, échantillon ou nom dans la banque stéréo, gain en dB, hauteur.
const CUES := {
	"stag": [[0.43, "eagle_ignition", -5, 0.76], [1.91, EAGLES, 0, 1.0], [2.67, "spell_ultra_eagle", -6, 0.78]],
	"ram": [[0.46, "spell_stored", -7, 0.71], [1.61, RAM, 0, 1.0]],
	"rabbit": [[1.14, "spell_double_jump", -2, 0.73], [2.04, "spell_snowflake", -5, 0.68], [2.81, "super_shield", -6, 1.18]],
	"fennec": [[0.72, Audio.AIR_BRAKE, -10, 0.68], [1.91, "spell_ultra_moth", -6, 0.74], [2.45, "michu_jet_started", -4, 0.39]],
	"whale": [[0.31, "spell_ultra_whale", -4, 0.4], [1.34, "alien_bonus", -5, 0.43], [2.48, Audio.SURFER_WAVES, -3, 1.21]],
	"moth": [[0.48, "spell_ultra_moth", -3, 0.87], [1.43, "hypnosis", -6, 0.75], [2.66, "hypnosis", -4, 0.94]],
	"butterfly": [[0.42, "spell_gwen_eagle", -7, 0.57], [1.46, "spell_ultra_butterfly", -3, 0.74], [2.58, "super_shield", -5, 1.13]],
	"turtle": [[0.75, "shield", -5, 0.6], [1.58, "super_shield", -3, 0.61], [2.67, "shield_block", -5, 0.76]],
	"cat": [[1.19, "spell_surfer_ball", -6, 0.7], [2.66, "epic_paw", 0, 0.81], [3.18, "spell_gwen_eagle", -6, 0.76]],
}

var _view: SubViewport
var _image: TextureRect
var _sound: Audio.EffectPlayer
var _stage: Stage
var _remaining: Array[String]
var _elapsed := 0.0
var _first := true
var _cue := 0
var _id: String


func start(kinds: Array[String], reduced: bool) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color.BLACK
	# Un invité LAN peut choisir de rester sur l’image arrêtée de sa course.
	if reduced:
		hide()
		return
	_view = SubViewport.new()
	_image = TextureRect.new()
	_sound = Audio.EffectPlayer.new()
	_view.own_world_3d = true
	_view.msaa_3d = get_viewport().msaa_3d
	_view.scaling_3d_scale = get_viewport().scaling_3d_scale
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.texture = _view.get_texture()
	add_child(_image)
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_sound.bus = &"SoundEffects"
	add_child(_sound)
	_remaining = kinds.duplicate()
	_next()


func _fit() -> void:
	var box := Vector2(16, 9) * minf(size.x / 16.0, size.y / 9.0)
	_image.size = box
	_image.position = (size - box) * 0.5
	_view.size = Vector2i((box * get_viewport().get_final_transform().get_scale()).round()).maxi(2)


func _next() -> void:
	if _stage:
		_first = false
		_sound.stop()
		_stage.free()
	_sound.play()
	var kind: String = _remaining.pop_front()
	_id = "stag" if kind == "ultra_eagle" else kind.trim_prefix("ultra_")
	_stage = Stage.new()
	_view.add_child(_stage)
	_stage.setup(_id)
	_cue = 0
	_sample()


func advance(delta: float) -> bool:
	if not _stage:
		return false
	_elapsed += delta
	if _elapsed + 1e-8 >= DURATION:
		if _remaining.is_empty():
			return true
		_elapsed = maxf(0.0, _elapsed - DURATION)
		_next()
	else:
		_sample()
	return false


func _sample() -> void:
	_stage.sample(_elapsed)
	var entry := smoothstep(0.0, 0.14, _elapsed)
	var exit := 1.0 - smoothstep(3.82, DURATION, _elapsed)
	# Entre deux animaux, fondre au noir sans laisser réapparaître le HUD.
	modulate.a = (entry if _first else 1.0) * (exit if _remaining.is_empty() else 1.0)
	_image.modulate.a = (1.0 if _first else entry) * (1.0 if _remaining.is_empty() else exit)
	_sound.volume_linear = Audio.MASTER_GAIN * entry * exit
	var cues: Array = CUES[_id]
	while _cue < cues.size() and _elapsed >= cues[_cue][0]:
		var cue: Array = cues[_cue]
		var stream: AudioStream = Audio.EFFECTS.get_meta(&"samples")[cue[1]] if cue[1] is String else cue[1]
		_sound.play_sample(stream, cue[2], cue[3])
		_cue += 1
