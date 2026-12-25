extends "res://ui/pixel_draw.gd"
## Ancrage en coordonnées du HUD, après projection du véhicule dans la caméra courante.

const Run := preload("res://arcade/run.gd")
const Status := preload("res://ui/arcade/driver_status.gd")

var text := ""
var key := ""
var _anchor := Vector2.ZERO
var _distance := 0
var _side := 1
var _spin := false
var _driver := -1


func refresh(state: Run, status: String, mode: String, gamepad, road) -> void:
	_driver = state.player_index if not mode.is_empty() else -1
	var stop := status.begins_with("Arrêt à ")
	var binding := Status.stop_key(state.player_index, mode, gamepad) if stop else ""
	var metres := maxi(0, roundi(Run.Road.stop_z(state.road_lap()) - state.road_z)) if stop else 0
	var anchor := Vector2.ZERO
	if stop:
		var projected: Vector2 = road.score_anchor(state, 0)
		if projected.is_finite():
			anchor = (get_global_transform().affine_inverse() * projected * 0.5).round()
	if text == status and key == binding and _distance == metres and _anchor == anchor:
		return
	text = status
	key = binding
	_anchor = anchor
	_distance = metres
	_side = state.stop_side(state.road_lap()) if stop else 1
	_spin = state.spin_axis != Vector3.ZERO
	accessibility_name = text
	queue_redraw()


func _draw() -> void:
	var mid := size.x * 0.25
	var bottom := size.y * 0.5
	if not key.is_empty():
		var anchor := _anchor if _anchor != Vector2.ZERO else Vector2(mid, bottom * 0.64)
		if _driver >= 0:
			# Quand les deux bus se croisent, ne jamais superposer les deux touches.
			var dx := -168 if _driver == 0 else 168
			var x := mid + dx
			var y := clampf(anchor.y - 125, 225, bottom - 190)
			_bubble(x, y)
			txt("J%d · %d m" % [_driver + 1, _distance], x, y - 45, 24, 700, GOLD if _driver == 0 else BLUE, "c")
			return
		_bubble(clampf(anchor.x, 170, mid * 2 - 170), clampf(anchor.y - 80, 166, bottom - 166))
		var x := mid + _side * 232
		var y := bottom * 0.338
		arrow(x, y, "l" if _side > 0 else "r", INK, 2.8)
		arrow(x, y, "l" if _side > 0 else "r", GOLD, 1.8)
		txt("Arrêt à %d m" % _distance, x + _side * 17, y, 22, 500, PAPER, "l" if _side > 0 else "r")
	elif text.begins_with("Arrêt demandé"):
		txt("Arrêt demandé", mid + 110, bottom * 0.389, 34, 700, MINT, "c")
		txt(text.get_slice(" · ", 1), mid + 110, bottom * 0.443, 25, 500, PAPER, "c")
	elif text.begins_with("Embarquement") or text.begins_with("Descente"):
		var riders := text.get_slice(" · ", 1)
		var total := maxi(1, riders.get_slice(" / ", 1).to_int())
		txt(text.get_slice(" · ", 0), mid + 212, bottom * 0.404, 32, 700, PAPER, "c")
		txt(riders, mid + 212, bottom * 0.456, 28, 600, MINT, "c")
		bar(mid + 121, bottom * 0.493, 182, 12, float(riders.get_slice(" / ", 0).to_int()) / total, MINT, total)
	elif _spin:
		txt(text.get_slice(" · ", 0), mid + 166, bottom * 0.382, 29, 600)
		txt(text.get_slice(" · ", 1), mid + 166, bottom * 0.444, 38, 700, GOLD)
	else:
		txt(text, mid, bottom - 121, 24, 600, PAPER, "c", -1, 770)


func _bubble(cx: float, cy: float) -> void:
	var cap := clampf(width(key, 700, 21) + 20, 40, 142)
	var w := 160.0 + cap
	var x := roundf(cx - w * 0.5)
	var y := cy - 24
	for i in 5:
		box(cx - 14 + 3*i, y + 45 + i*3, 28 - i*6, 5, INK)
	panel(x, y, w, 49, 4, INK)
	panel(x + 3, y + 3, w - 6, 43, 3, Color("f4d4a9"))
	panel(x + 3, y + 3, w - 6, 41, 3, PAPER)
	for i in 4:
		box(cx - 10 + i*3, y + 43 + i*3, 20 - i*6, 4, PAPER)
	pad(x + 19, y + 7, cap, 35, "gold")
	if key == "↓":
		sprite(x + 30.5, y + 13, 1.5, ["....###....","....###....","....###....","....###....",
			"....###....","##..###..##","###.###.###",".#########.","..#######..","...#####...","....###...."], {"#":INK})
	else:
		txt(key, x + 19 + cap * 0.5, cy - 2, 21, 700, INK, "c", 0, cap - 10)
	txt("S’arrêter", x + cap + 27, cy, 23, 600, INK, "l", 0)
