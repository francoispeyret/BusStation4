extends Label
## Centre le dialogue dans le jeu et reprend le grossissement du menu en portrait.

const MenuLayout := preload("res://ui/menu_layout.gd")

@onready var dialog := get_window()
@onready var parent_view := dialog.get_parent().get_viewport()
var _preferred_size := Vector2i.ZERO

func _ready() -> void:
	parent_view.size_changed.connect(_on_parent_resized)

func open(preferred_size: Vector2i) -> void:
	_preferred_size = preferred_size
	# La largeur disponible doit être connue avant de mesurer le texte multiligne.
	dialog.wrap_controls = false
	dialog.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var rect := _fit_rect()
	dialog.min_size = rect.size
	dialog.popup(rect)

func _fit_rect() -> Rect2i:
	var area := Rect2i(parent_view.get_visible_rect())
	var factor := MenuLayout.PORTRAIT_SCALE if Vector2(area.size).aspect() < MenuLayout.PORTRAIT_ASPECT else 1.0
	dialog.content_scale_factor = factor
	var extent := Vector2i(Vector2(_preferred_size) * factor).min(Vector2i(Vector2(area.size) * 0.94))
	return Rect2i(area.position + (area.size - extent) / 2, extent)

func _on_parent_resized() -> void:
	if dialog.visible and _preferred_size != Vector2i.ZERO:
		var rect := _fit_rect()
		dialog.min_size = rect.size
		dialog.size = rect.size
		dialog.position = rect.position
