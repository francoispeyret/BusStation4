extends "res://view/garage/geometry.gd"
## Trois boîtes fermées portent le pot ouvert et les deux pinceaux.
const SIDES := 16
const STEEL := Color("c8c8d6")
const GREEN := Color("12be78")
const WOOD := Color("ffb553")


func build() -> void:
	_can(Vector3(-.46, 0, .03), Color("f32340"))
	_can(Vector3(0, 0, .03), Color("ffb015"))
	_can(Vector3(.46, 0, .03), Color("184ed9"))
	_can(Vector3(-.155, .472, -.043), GREEN, true)
	frame = Transform3D.IDENTITY
	var foot := Vector3(-.16, .86, -.055)
	cylinder(foot, foot + Vector3(.142, .275, -.04), .038, WOOD, 12, .028)
	var tip := foot + Vector3(.142, .275, -.04)
	cylinder(tip, tip + Vector3(.016, .033, -.004), .028, WOOD, 12, .013)
	cylinder(tip, tip + Vector3(0, 0, .032), .011, Color("75452a"))
	frame = Transform3D(Basis(Vector3.UP, .09), Vector3(.21, .517, .239))
	cylinder(Vector3(-.37, 0, 0), Vector3(.09, 0, 0), .033, WOOD, 12, .044)
	cylinder(Vector3(-.35, 0, 0), Vector3(-.35, 0, .034), .012, Color("654432"))
	box(Vector3(.132, 0, 0), Vector3(.135, .094, .139), STEEL, Basis.IDENTITY, .018)
	box(Vector3(.282, 0, 0), Vector3(.18, .083, .134), Color("ae6833"), Basis.IDENTITY, .012)
	box(Vector3(.361, 0, 0), Vector3(.043, .086, .137), GREEN, Basis.IDENTITY, .01)


func _can(at: Vector3, color: Color, opened := false) -> void:
	frame = Transform3D(Basis.IDENTITY, at)
	cylinder(Vector3.ZERO, Vector3.UP * .44, .217, color, SIDES)
	cylinder(Vector3.ZERO, Vector3.UP * .025, .222, Color("686078"), SIDES)
	tube(Vector3.UP * .433, Vector3.UP * .47, .225, .207, STEEL, SIDES)
	cylinder(Vector3.UP * .438, Vector3.UP * .452, .208, color if opened else Color("958fa0"), SIDES)
	if not opened:
		torus(Vector3.UP * .452, Vector3.UP, .174, .009, STEEL, SIDES, 5)
		return
	for drip: Vector2 in [Vector2(-.58,.084), Vector2(-.22,.19), Vector2(.34,.122), Vector2(.94,.15)]:
		var radial := Vector3(sin(drip.x), 0, cos(drip.x))
		var lip := Vector3.UP * .47 + radial * .219
		var bottom := lip - Vector3.UP * drip.y
		cylinder(lip - radial * .025, lip, .032, GREEN)
		cylinder(bottom, lip, .022, GREEN, 12, .035)
		cylinder(bottom - Vector3.UP * .022, bottom, .008, GREEN, 12, .022)
