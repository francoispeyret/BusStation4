@tool
extends EditorPlugin

var exporter := TerrainExport.new()

func _enter_tree() -> void:
	add_export_plugin(exporter)

func _exit_tree() -> void:
	remove_export_plugin(exporter)

class TerrainExport extends EditorExportPlugin:
	const DIRECTORY := "res://native/terrain/bin/"

	func _get_name() -> String:
		return "TerrainExport"

	func _export_begin(features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
		for platform in ["linux", "windows", "macos"]:
			if not features.has(platform):
				continue
			var source: String = DIRECTORY + ("libterrain.dylib" if platform == "macos" else platform + ".bin")
			if not FileAccess.file_exists(source):
				return
			# Godot signe la bibliothèque dans Contents/Frameworks avec le reste du bundle.
			if platform == "macos" and path.get_extension().to_lower() != "pck":
				add_shared_object(source, PackedStringArray(["macos"]), "")
			else:
				# Les installateurs Linux et Windows remplacent un unique exécutable avec PCK.
				add_file(DIRECTORY + platform + ".bin", FileAccess.get_file_as_bytes(source), false)
			return
