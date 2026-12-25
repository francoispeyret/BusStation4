extends Node
## Ouvre les trois sélecteurs de test. L’arcade reste responsable du départ.

signal level_requested(completed_laps: int)
signal boss_requested(lap: int)
signal giant_requested(id: String)

const Run := preload("res://arcade/run.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const LEVEL_TEST_TITLE := "Level Test"


func _ready() -> void:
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


func _add_debug_entry(list: VBoxContainer, title: String, launch: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 48.0
	button.theme_type_variation = &"ExpressLink"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(launch)
	list.add_child(button)


func _open_giant_debug(opener: Button) -> void:
	var list: VBoxContainer = %GiantDebugList
	if list.get_child_count() == 0:
		for giant: Dictionary in Run.Giants.ALL:
			var title := "%s · %s" % [giant.title, Biomes.NAMES[giant.biome]]
			_add_debug_entry(list, title, giant_requested.emit.bind(giant.id))
	var first := list.get_child(0) as Button if list.get_child_count() > 0 else null
	%Menu.set_panel(%GiantDebugPanel, "Géants de la ligne", opener, first)


func _open_boss_debug(opener: Button) -> void:
	var list: VBoxContainer = %BossDebugList
	if list.get_child_count() == 0:
		var catalog := Run.debug_bosses()
		for boss_lap: int in catalog:
			var encounter: Run.BossEncounter = catalog[boss_lap].new()
			_add_debug_entry(list, encounter.title, boss_requested.emit.bind(boss_lap))
	var first := list.get_child(0) as Button if list.get_child_count() > 0 else null
	%Menu.set_panel(%BossDebugPanel, "Combats de boss", opener, first)
