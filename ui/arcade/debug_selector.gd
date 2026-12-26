extends Node
## Ouvre les trois sélecteurs de test. L’arcade reste responsable du départ.

signal level_requested(completed_laps: int)
signal boss_requested(lap: int)
signal giant_requested(id: String)

const Card := preload("res://ui/arcade/encounter_card.gd")
const Page := preload("res://ui/arcade/extra_pages.gd")
const Run := preload("res://arcade/run.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const LEVEL_TEST_TITLE := "Level Test"


# Conserver le cadrage des portraits et les sprites des géants. Seuls les
# libellés imprimés sur la feuille changent d’encre.
class PaperCard extends Card:
	func setup(id: String, heading: String, detail: String, boss: bool) -> void:
		super.setup(id, heading, detail, boss)
		custom_minimum_size.y = 198 if boss else 128
		Page.button(self)
		add_theme_stylebox_override("normal", Page.box(Color(Page.CREAM, .46)))

	func _line(value: String, pos: Vector2, height: int, _color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		super._line(value, pos, height, Page.TEAL if value == subtitle else Page.INK, align)


func _ready() -> void:
	_setup_grid(%GiantDebugList, 3)
	_setup_grid(%BossDebugList, 4)
	%BossDebug.pressed.connect(_open_boss_debug.bind(%BossDebug))
	%BossDebugSelect.pressed.connect(_open_boss_debug.bind(%BossDebugSelect))
	%GiantDebug.pressed.connect(_open_giant_debug.bind(%GiantDebug))
	%GiantDebugSelect.pressed.connect(_open_giant_debug.bind(%GiantDebugSelect))
	%LevelTest.pressed.connect(open_level_test.bind(%LevelTest))
	%CompletedLaps.max_value = Run.MAX_LEVEL_TEST_LAPS
	%CompletedLaps.value_changed.connect(_refresh_level_test_preview)
	%CompletedLaps.get_line_edit().text_submitted.connect(func(_text): _launch_level_test())
	%LevelTestStart.pressed.connect(_launch_level_test)


func open_level_test(opener: Button = null) -> void:
	%Menu.set_panel(%LevelTestPanel, LEVEL_TEST_TITLE, opener, %CompletedLaps.get_line_edit())


func _refresh_level_test_preview(completed: float) -> void:
	%LevelTestPreview.text = "Départ au tour %d" % (int(completed) + 1)


func handle_gamepad(event: InputEvent) -> bool:
	var field: SpinBox = %CompletedLaps
	if not field.get_line_edit().has_focus() or not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return false
	if event.is_action_pressed("ui_accept"):
		_launch_level_test()
		return true
	for action: StringName in [&"ui_left", &"ui_right"]:
		if event.is_action_pressed(action):
			if event is InputEventJoypadButton or Input.is_action_just_pressed_by_event(action, event):
				field.apply()
				field.value += -1 if action == &"ui_left" else 1
				field.get_line_edit().text = str(int(field.value))
			return true
	return false


func _launch_level_test() -> void:
	if %Menu.active_panel != %LevelTestPanel or not %Menu.home:
		return
	%CompletedLaps.apply()
	level_requested.emit(int(%CompletedLaps.value))


func _setup_grid(grid: GridContainer, columns: int) -> void:
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	var layout := func():
		grid.columns = clampi(int(grid.size.x / (240.0 if columns == 4 else 310.0)), 1, columns)
	grid.resized.connect(layout)
	layout.call()


func _open_giant_debug(opener: Button) -> void:
	var list: GridContainer = %GiantDebugList
	if list.get_child_count() == 0:
		for giant: Dictionary in Run.Giants.ALL:
			var card := PaperCard.new()
			card.setup(giant.id, giant.title, Biomes.NAMES[giant.biome], false)
			card.pressed.connect(giant_requested.emit.bind(giant.id))
			list.add_child(card)
	%Menu.set_panel(%GiantDebugPanel, "Géants de la ligne", opener, list.get_child(0))


func _open_boss_debug(opener: Button) -> void:
	var list: GridContainer = %BossDebugList
	if list.get_child_count() == 0:
		var catalog := Run.debug_bosses()
		for boss_lap: int in catalog:
			var encounter: Run.BossEncounter = catalog[boss_lap].new()
			var card := PaperCard.new()
			var detail := "%d infractions" % Run.MICHU_INFRACTIONS if boss_lap == Run.MICHU_DEBUG_LAP else "Tour %d" % boss_lap
			card.setup(encounter.id, encounter.title, detail, true)
			card.pressed.connect(boss_requested.emit.bind(boss_lap))
			list.add_child(card)
	%Menu.set_panel(%BossDebugPanel, "Combats de boss", opener, list.get_child(0))
