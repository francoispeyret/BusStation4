extends Node
## Promenade automatique sur les six paysages de la démo.

const Pixel := preload("res://ui/pixel.gd")
const Run := preload("res://arcade/run.gd")

var cinematic_run: Run


func _ready() -> void:
	Pixel.button(%CinematicExit, "dark", 21)


func start_cinematic(coach: String, gamepad: bool) -> void:
	cinematic_run = Run.new()
	cinematic_run.start_scenic(randi())
	cinematic_run.event_happened.connect(_on_cinematic_event)
	%CinematicButton.hide()
	%Menu.hide()
	%HUD.hide()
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
