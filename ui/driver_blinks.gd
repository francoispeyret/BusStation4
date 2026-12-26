extends Control
## Planche autonome des douze avatars, dans l’ordre des profils.

const ButtonWeight := preload("res://ui/button_weight.gd")


func _ready() -> void:
	resized.connect(_fit)
	_fit()
	if not ButtonWeight.reduced_motion:
		$Portraits/AnimationPlayer.play(&"Clignements")


func _fit() -> void:
	var portraits: Sprite2D = $Portraits
	var sheet := portraits.texture.get_size()
	portraits.scale = Vector2.ONE * minf(size.x / sheet.x, size.y / sheet.y)
	portraits.position = (size - sheet * portraits.scale) * 0.5
