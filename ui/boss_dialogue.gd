extends "res://ui/pixel_draw.gd"

signal voice_tick
signal confirmed

const CHARACTERS_PER_SECOND := 47.0
const LETTERS_PER_VOICE_TICK := 3
const PORTRAITS := {
	"nyc_taxi": preload("res://assets/taxi-boss-portrait.png"),
	"alien": preload("res://assets/alien-boss-portrait.png"),
	"mechanical_spider": preload("res://assets/spider-boss-portrait.png"),
	"snowplow": preload("res://assets/snowplow-boss-portrait.png"),
	"jackie_tuning": preload("res://assets/jackie-boss-portrait.png"),
	"surfer": preload("res://assets/surfer-boss-portrait.png"),
	"gwen": preload("res://assets/gwen-boss-portrait.png"),
	"michu": preload("res://assets/michu-boss-portrait.png"),
}

@onready var _portrait: TextureRect = $PortraitCard/Portrait
@onready var _name_label: Label = $Speech/Contents/Name
@onready var _message: Label = $Speech/Contents/Message
@onready var _continue_button: Button = $Speech/Contents/Continue

var _speaker_id := 0
var _reveal_progress := 0.0
var _letters_since_voice_tick := 0


func _ready() -> void:
	_continue_button.pressed.connect(request_continue)
	Pixel.label(_name_label, 72, 700, GOLD, 12)
	Pixel.button(_continue_button, "gold", 54)


func show_encounter(boss, reduced_motion: bool) -> void:
	if boss == null:
		hide()
		_speaker_id = 0
		return
	var speaker_id: int = boss.get_instance_id()
	if speaker_id != _speaker_id:
		_speaker_id = speaker_id
		_name_label.text = boss.speaker if not boss.speaker.is_empty() else boss.title
		_portrait.texture = PORTRAITS.get(boss.id)
		_portrait.get_parent().visible = _portrait.texture != null
		_message.text = boss.dialogue
		_fit_message()
		queue_redraw()
		_message.visible_characters = 0
		_reveal_progress = 0.0
		_letters_since_voice_tick = LETTERS_PER_VOICE_TICK - 1
		_continue_button.text = "Afficher le texte"
	if reduced_motion or _message.text.is_empty():
		_reveal_all()
	if not visible:
		show()
		_continue_button.grab_focus()


func snapshot() -> Dictionary:
	return {"letters": _message.visible_characters, "progress": _reveal_progress, "tick": _letters_since_voice_tick}


func restore(boss, data: Variant, reduced_motion: bool) -> void:
	if reduced_motion or not data is Dictionary or not data.get("letters") is int \
			or not data.get("progress") is float or not data.get("tick") is int:
		return
	show_encounter(boss, false)
	_message.visible_characters = clampi(data.letters, 0, _message.text.length())
	_reveal_progress = data.progress
	_letters_since_voice_tick = data.tick
	if _finished_typing():
		_reveal_all()
	hide()


func _fit_message() -> void:
	var px := 56
	Pixel.label(_message, px, 600, INK)
	while px > 30 and _message.get_minimum_size().y > 360:
		px -= 2
		_message.add_theme_font_size_override("font_size", px)
	_message.size = Vector2(838, 360)


func _draw() -> void:
	if _portrait.texture:
		panel(126, 0, 200, 200, 6, INK)
		panel(130, 4, 192, 192, 4, GOLD)
	panel(0, 277, 451, 213, 8, INK)
	panel(4, 281, 443, 204, 6, Color("ebbf99"))
	panel(4, 281, 443, 198, 6, PAPER)
	for i in 6:
		box(199 + i*4, 277 - 4*i, 54 - i*8, 5, INK)
		box(206 + i*4, 283 - 4*i, 40 - i*8, 5, PAPER)


func advance(dt: float) -> void:
	if not is_visible_in_tree() or dt <= 0.0 or _finished_typing():
		return
	_reveal_progress += dt * CHARACTERS_PER_SECOND
	var next_character := mini(_message.text.length(), floori(_reveal_progress))
	var speak := false
	for index in range(_message.visible_characters, next_character):
		var glyph := _message.text[index]
		if glyph.to_upper() == glyph.to_lower():
			continue
		_letters_since_voice_tick += 1
		if _letters_since_voice_tick >= LETTERS_PER_VOICE_TICK:
			_letters_since_voice_tick = 0
			speak = true
	_message.visible_characters = next_character
	if speak:
		voice_tick.emit()
	if _finished_typing():
		_reveal_all()


func _finished_typing() -> bool:
	return _message.visible_characters >= _message.text.length()


func _reveal_all() -> void:
	_message.visible_characters = _message.text.length()
	_continue_button.text = "Continuer"


func request_continue() -> void:
	if _finished_typing():
		confirmed.emit()
	else:
		_reveal_all()
