extends RefCounted
## Les manutentionnaires, leurs palettes et les camions sont regroupés
## par modèle comme les conteneurs du port.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
# Alterner porteurs et signaleurs pour que chaque binôme ait les deux poses.
const WORKERS := ["harbor_worker", "harbor_worker_helmet", "harbor_worker_both", "harbor_worker_vest"]
const MODELS := WORKERS + ["harbor_cartons", "harbor_truck", "harbor_truck_blue"]
const NAVY := Color("#253451")
const RUBBER := Color("#282533")
const WHITE := Color("#f8ecd0")
const STEEL := Color("#8396a0")
const KRAFT := [Color("#c58347"), Color("#e7ad66"), Color("#b7743c")]


static func make(key: String) -> ArrayMesh:
	var m := Shape.new()
	match key:
		"harbor_cartons": _pallet(m)
		"harbor_truck", "harbor_truck_blue": _truck(m, key == "harbor_truck_blue")
		_: _worker(m, key in ["harbor_worker_helmet", "harbor_worker_both"],
				key in ["harbor_worker_vest", "harbor_worker_both"])
	return m.mesh()


static func _parcel(m: Shape, p: Vector3, kraft: Color) -> void:
	m.box(p, Vector3(0.61, 0.48, 0.50), kraft)
	# Ruban d’emballage et étiquette d’expédition sur le petit côté.
	m.box(p + Vector3.UP * 0.16, Vector3(0.105, 0.17, 0.51), Color("#ffcf85"))
	m.box(p + Vector3(0.306, 0.05, 0), Vector3(0.01, 0.15, 0.22), WHITE)


static func _pallet(m: Shape) -> void:
	for i in 3:
		m.box(Vector3((i - 1) * 0.60, 0.065, 0), Vector3(0.16, 0.13, 1.64), Color("#734126"))
	m.box(Vector3(0, 0.16, 0), Vector3(1.40, 0.06, 1.65), Color("#b66c36"))
	for layer in 3:
		for row in 3 - layer:
			for col in 2:
				var p := Vector3((col - 0.5) * 0.64, 0.43 + layer * 0.48, (row - 1 + layer * 0.5) * 0.54)
				_parcel(m, p, KRAFT[(layer + row + 2 * col) % KRAFT.size()])


static func _worker(m: Shape, helmet: bool, vest: bool) -> void:
	var skin := Color("#9b5838") if vest else Color("#dc9160")
	var shirt := Color("#25848b") if helmet else Color("#3963ad")
	var jacket := shirt
	var carrying := helmet == vest
	# Deux bandes rétroréfléchissantes ceinturent les gilets.
	var hem := Shape.ring(Vector3.UP * 0.84, Vector2(0.24, 0.16), 8)
	var shoulder := Shape.ring(Vector3.UP * 1.39, Vector2(0.28, 0.17), 8)
	if vest:
		jacket = Color("#e2ff32") if helmet else Color("#ff7119")
		for y: float in [0.94, 1.07]:
			var ring := Shape.ring(Vector3.UP * y, Vector2(0.268, 0.17), 8)
			m.bands(ring, Shape.ring(Vector3.UP * (y + 0.056), Vector2(0.268, 0.17), 8), WHITE)
	m.bands(hem, shoulder, jacket)
	m.cap(shoulder, Vector3.UP * 1.49, jacket, true)
	m.cap(hem, Vector3.UP * 0.80, NAVY, false)
	for s: int in [-1, 1]:
		var foot := Vector3(0.15 * s, 0.09, 0.10 * s)
		m.tube(foot, Vector3(0.11 * s, 0.89, 0), 0.10, 0.127, NAVY, 6)
		m.box(foot + Vector3(0, -0.01, 0.046), Vector3(0.215, 0.16, 0.34), RUBBER)
		var elbow := Vector3(0.34 * s, 1.02, 0.10)
		var hand := Vector3(0.32 * s, 1.03, 0.40)
		if not carrying:
			# Un bras guide le conducteur, l’autre repose sur la hanche.
			elbow = Vector3(0.44 * s, 1.11, 0) if s < 0 else Vector3(0.50, 1.40, 0.10)
			hand = Vector3(-0.25, 0.97, 0.13) if s < 0 else Vector3(0.57, 1.72, 0.24)
		m.tube(Vector3(0.20 * s, 1.33, 0), elbow, 0.106, 0.081, shirt, 6)
		m.tube(elbow, hand, 0.083, 0.058, skin, 6)
		m.oval(hand, Vector3(0.082, 0.105, 0.08), Color("#713d2d"))
	if carrying:
		_parcel(m, Vector3(0, 1.10, 0.424), KRAFT[1])
	m.oval(Vector3(0, 1.61, 0.02), Vector3(0.182, 0.225, 0.184), skin, 8)
	for s: int in [-1, 1]:
		m.box(Vector3(0.066 * s, 1.61, 0.173), Vector3(0.033, 0.047, 0.036), RUBBER)
	if helmet:
		var yellow := Color("#ffb600")
		m.oval(Vector3(0, 1.735, 0), Vector3(0.214, 0.16, 0.225), yellow, 8)
		m.tube(Vector3(0, 1.68, 0.035), Vector3(0, 1.72, 0.035), 0.25, 0.23, yellow, 8)
		m.box(Vector3(0, 1.869, 0), Vector3(0.077, 0.059, 0.26), yellow.lightened(0.17))
	else:
		m.oval(Vector3(0, 1.744, -0.029), Vector3(0.196, 0.127, 0.207), Color("#4c2b26"), 7)


static func _truck(m: Shape, blue: bool) -> void:
	var paint := Color("#187b9c") if blue else Color("#e54d2b")
	var glass := Color("#39708a")
	# Porteur à cabine avancée, hayon et caisse isotherme.
	m.box(Vector3(0, 0.69, 0), Vector3(1.91, 0.38, 6.56), NAVY)
	m.box(Vector3(0, 2.21, -1.02), Vector3(2.42, 2.44, 4.87), WHITE)
	m.box(Vector3(0, 0.95, -1.02), Vector3(2.46, 0.15, 4.90), STEEL)
	m.box(Vector3(0, 3.40, -1.02), Vector3(2.48, 0.13, 4.93), paint)
	m.box(Vector3(0, 1.21, 2.48), Vector3(2.29, 1.00, 1.91), paint)
	m.box(Vector3(0, 2.13, 2.41), Vector3(2.22, 0.94, 1.72), glass)
	m.box(Vector3(0, 2.66, 2.43), Vector3(2.34, 0.18, 1.95), paint)
	m.box(Vector3(0, 2.56, 3.40), Vector3(2.34, 0.12, 0.27), WHITE)
	m.box(Vector3(0, 0.72, 3.38), Vector3(2.37, 0.34, 0.34), NAVY)
	m.box(Vector3(0, 1.50, 3.44), Vector3(2.29, 0.14, 0.04), WHITE)
	m.box(Vector3(0, 1.19, 3.44), Vector3(1.35, 0.51, 0.04), RUBBER)
	for i in 3:
		m.box(Vector3(0, 1.03 + 0.16 * i, 3.47), Vector3(1.28, 0.044, 0.04), STEEL)
	m.box(Vector3(0, 0.72, 3.56), Vector3(0.54, 0.16, 0.026), WHITE)
	for s: int in [-1, 1]:
		for z: float in [-2.08, 2.51]:
			var axle := Vector3(0, 0.48, z)
			var out := Vector3.RIGHT * s
			m.tube(axle + out * 0.77, axle + out * 1.19, 0.48, 0.48, RUBBER, 12)
			m.tube(axle + out * 1.18, axle + out * 1.22, 0.28, 0.28, STEEL, 8)
			m.tube(axle + out * 1.21, axle + out * 1.25, 0.15, 0.15, NAVY, 6)
		m.box(Vector3(1.09 * s, 2.15, 3.22), Vector3(0.11, 0.95, 0.14), paint)
		m.box(Vector3(1.09 * s, 2.15, 1.66), Vector3(0.11, 0.95, 0.31), paint)
		m.box(Vector3(1.15 * s, 1.48, 1.92), Vector3(0.04, 0.09, 0.29), NAVY)
		m.box(Vector3(1.24 * s, 2.04, 3.10), Vector3(0.31, 0.06, 0.08), NAVY)
		m.box(Vector3(1.38 * s, 2.13, 3.10), Vector3(0.15, 0.39, 0.22), NAVY)
		m.lamp_box(Vector3(0.918 * s, 1.13, 3.45), Vector3(0.38, 0.26, 0.069), WHITE, Shape.Lens.REFLECTOR)
		m.lamp_box(Vector3(0.97 * s, 0.91, -3.49), Vector3(0.40, 0.17, 0.055), Color("#d4352a"), Shape.Lens.REFLECTOR)
		m.box(Vector3(0.61 * s, 2.15, -3.46), Vector3(1.18, 2.31, 0.065), WHITE.darkened(0.11))
		m.box(Vector3(0.34 * s, 2.15, -3.51), Vector3(0.066, 2.23, 0.066), STEEL)
		# Deux chevrons aux couleurs de la cabine sur chaque flanc.
		m.box(Vector3(1.218 * s, 1.32, -1.02), Vector3(0.03, 0.29, 4.86), paint)
		for z: float in [-1.76, -0.90]:
			var p := Vector3(1.23 * s, 2.42, z)
			for side: int in [-1, 1]:
				var tip := p + Vector3.UP * side * 0.64
				var edge := p + Vector3.BACK * 0.54
				var width := Vector3.BACK * 0.44
				m.quad(tip, edge, edge + width, tip + width, paint)
