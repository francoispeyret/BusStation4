extends RefCounted
## La simulation, les sauvegardes et le réseau ne dépendent jamais du moteur de relief.
## Le choix est fixé à la création de chaque grille. Les tests comparent les deux
## implémentations dans le même processus, sans décharger la bibliothèque.

const BIN := "res://native/terrain/bin/"
const CLASS := &"BusTerrain"
const BIOMES := ["hills", "flowers", "village", "forest", "mesa", "desert", "beach", "bridge",
	"city", "snow", "canyon", "caldera", "geode", "salines", "savanna", "harbor"]

static var force_script := "--terrain-gdscript" in OS.get_cmdline_user_args()
static var _attempted := false
static var _directory: DirAccess


static func available() -> bool:
	if not _attempted:
		_attempted = true
		if not ClassDB.class_exists(CLASS):
			_load_library()
	return ClassDB.class_exists(CLASS)


static func _load_library() -> void:
	var platform := OS.get_name().to_lower()
	var suffix: String = {"macos": "dylib", "linux": "so", "windows": "dll"}.get(platform, "")
	if suffix.is_empty():
		return
	var file := "libterrain." + suffix
	var library := ""
	if platform == "macos":
		if OS.has_feature("editor"):
			library = ProjectSettings.globalize_path(BIN + file)
		else:
			library = OS.get_executable_path().get_base_dir().path_join("../Frameworks").path_join(file).simplify_path()
	var embedded := BIN + platform + ".bin"
	var external := not library.is_empty() and FileAccess.file_exists(library)
	if not external and not FileAccess.file_exists(embedded):
		return
	_directory = DirAccess.create_temp("bs4-terrain")
	if not _directory:
		push_warning("Impossible de préparer le relief natif. Passage en GDScript.")
		return
	var directory := _directory.get_current_dir()
	if not external:
		# Les exports monofichiers transportent la bibliothèque dans le PCK.
		# Utiliser un dossier privé neuf sans jamais charger une ancienne copie.
		library = directory.path_join(file)
		var data := FileAccess.get_file_as_bytes(embedded)
		var output := FileAccess.open(library, FileAccess.WRITE)
		if not output or data.is_empty() or not output.store_buffer(data):
			push_warning("Extraction du relief impossible. Passage en GDScript.")
			return
		output.close()
	var config := ConfigFile.new()
	config.set_value("configuration", "entry_symbol", "terrain_init")
	config.set_value("configuration", "compatibility_minimum", "4.5")
	config.set_value("libraries", platform, library)
	var descriptor := directory.path_join("terrain.gdextension")
	if config.save(descriptor) != OK or GDExtensionManager.load_extension(descriptor) != GDExtensionManager.LOAD_STATUS_OK:
		push_warning("Relief natif indisponible. Passage en GDScript.")
	else:
		print_verbose("Relief C++ chargé.")


static func create(grid, bands: PackedFloat64Array, jitter: PackedFloat64Array):
	if force_script or not available() or grid.run.BIOMES != BIOMES:
		return null
	var village := PackedVector4Array()
	for side in [-1, 1]:
		var field: Vector2 = grid.village.field_band(side)
		village.append(Vector4(field.x, field.y, float(grid.village.farmyard(side)), float(grid.village.has_path(side))))
	var link = grid.transition
	var generator = ClassDB.instantiate(CLASS)
	if not generator.prepare(grid.start, grid.run.road_half_width, grid.run.drivable_half_width,
			village, bands, jitter, link.marker if link else INF, BIOMES.find(link.before) if link else 0,
			BIOMES.find(link.after) if link else 0, grid.giant_site.center if grid.giant_site else INF):
		push_warning("Paramètres de relief incompatibles. Passage en GDScript.")
		return null
	return generator
