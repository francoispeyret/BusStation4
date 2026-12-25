extends TextureRect
## Même vignette pour le chargement, le choix du profil et sa modification.

const IMAGE := preload("res://assets/loading/ardoise.png")
const CENTER := Color("2b3a3e")
# Moyenne du grain au centre de la texture, avant correction de la teinte.
const SOURCE_CENTER := Color("253c41")


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	# Conserver la totalité des quatre bords sombres, même en panoramique.
	stretch_mode = STRETCH_SCALE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR
	texture = IMAGE
	self_modulate = CENTER / SOURCE_CENTER
