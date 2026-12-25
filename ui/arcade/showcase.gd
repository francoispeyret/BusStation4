extends Node
## Les deux projections suspendent la navigation sans avancer la partie du joueur.

signal trailer_closed

const Pixel := preload("res://ui/pixel.gd")
const Run := preload("res://arcade/run.gd")
const Trailer := preload("res://view/trailer.gd")

var cinematic_run: Run
var trailer: Trailer


func _ready() -> void:
	Pixel.button(%CinematicExit, "dark", 21)
	%TrailerButton.pressed.connect(_start_trailer)
	%Menu.leaving_credits.connect(end_trailer)


func start_cinematic(coach: String, gamepad: bool) -> void:
	cinematic_run = Run.new()
	cinematic_run.start_scenic(randi())
	cinematic_run.event_happened.connect(_on_cinematic_event)
	%CinematicButton.hide()
	%Menu.hide()
	%HUD.hide()
	%DebugPanel.hide()
	%DriverControls.set_driving(false)
	%CinematicExit.show()
	if gamepad:
		%CinematicExit.grab_focus()
	%Road.set_coach(coach)
	%Road.render_run(cinematic_run)
	%Audio.start_cinematic(cinematic_run.speed)


func advance(delta: float) -> void:
	cinematic_run.step(delta, 0.0, false)
	%Road.render_run(cinematic_run)
	%Audio.update_run(cinematic_run, cinematic_run.braking, delta)


func _on_cinematic_event(kind: String, _points: int) -> void:
	if kind == "stop_arrived":
		%Audio.cinematic_stop()


func end_cinematic() -> void:
	%Audio.stop_cinematic()
	%CinematicExit.hide()
	cinematic_run = null


func _start_trailer() -> void:
	if trailer or %Menu.active_panel != %CreditsPanel:
		return
	%Menu.hide()
	%Road.hide()
	trailer = Trailer.new()
	%UI/Screen.add_child(trailer)
	trailer.finished.connect(end_trailer)
	trailer.start(%Road._detail, %CabinetOptions.reduced_motion)


func handle_trailer_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		end_trailer()


func end_trailer() -> void:
	if not trailer:
		return
	trailer.player.stop()
	trailer.hide()
	trailer.queue_free()
	trailer = null
	%Road.show()
	trailer_closed.emit()
	%Menu.show()
	%TrailerButton.grab_focus()
