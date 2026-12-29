extends RefCounted
## Les passants partagent les mêmes réservations que les arbres et les façades.
## Une bande suit les virages au lieu d'élargir une boîte sur tout le trajet.

const Grid := preload("res://view/biomes/terrain_grid.gd")
const Placement := preload("res://view/biomes/scenery_placement.gd")
const City := Grid.City
const Village := Grid.Village
const MARGIN := Vector3(0.51, 0.0, 0.64)
const MIN_LENGTH := 5

class Path:
	var offset: float
	var first: int
	var parts: Array[AABB] = []

static func paths(layout: Placement, side: int, from: int, to: int, city: bool) -> Array[Path]:
	var grid := layout.ground
	var result: Array[Path] = []
	var lanes := [1.58, 3.30] if city else [1.22]
	var height := City.SIDEWALK_TOP if city else Village.WALK_TOP
	for lane: float in lanes:
		var offset: float = side * (grid.run.drivable_half_width + lane)
		var path: Path
		var x := Grid.center_at(grid.start + from) + offset
		for z in range(from, to):
			var next := Grid.center_at(grid.start + z + 1) + offset
			var corner := Vector3(minf(x, next), height, -z - 1) - MARGIN
			var strip := AABB(corner, Vector3(absf(next - x), 2.0, 1.0) + 2.0 * MARGIN)
			x = next
			if (not city and grid.village.in_path(side, z + 0.5, 0.5 + MARGIN.z)) \
					or not layout.is_clear(strip.grow(Placement.INSET)):
				path = null
				continue
			if not path:
				path = Path.new()
				path.first = z
				path.offset = offset
			path.parts.append(strip)
			if path.parts.size() == MIN_LENGTH:
				result.append(path)
	result.sort_custom(func(a: Path, b: Path) -> bool: return a.parts.size() > b.parts.size())
	return result
