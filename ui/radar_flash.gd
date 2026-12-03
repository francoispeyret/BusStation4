extends ColorRect

const DURATION := 0.24
const FLASH := preload("res://ui/radar_flash.gdshader")

var _paint := ShaderMaterial.new()
var _age := 0.0
var _first_frame := false


func _ready() -> void:
	_paint.shader = FLASH
	material = _paint
	clear()


func play_at(point: Vector2) -> void:
	var origin := (point - global_position) / size
	_paint.set_shader_parameter("origin", origin.clamp(Vector2.ZERO, Vector2.ONE))
	_paint.set_shader_parameter("aspect", size.x / size.y)
	_paint.set_shader_parameter("age", 0.0)
	_age = 0.0
	_first_frame = true
	show()
	set_process(true)


func _process(delta: float) -> void:
	if _first_frame:
		_first_frame = false
		return
	_age += delta
	if _age >= DURATION:
		clear()
	else:
		_paint.set_shader_parameter("age", _age)


func clear() -> void:
	hide()
	set_process(false)
