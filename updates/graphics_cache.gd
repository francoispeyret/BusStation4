extends RefCounted
## Les binaires restent gérés par Godot et le pilote. Seule leur durée de
## conservation dans le répertoire du jeu dépend de la version installée.

const STAMP := "graphics-cache.version"


static func prepare(storage: String, version: String, started_at := 0) -> bool:
	var root := DirAccess.open(storage)
	if not root or version.is_empty() or root.is_link(STAMP):
		return false
	var path := storage.path_join(STAMP)
	if root.file_exists(STAMP) and FileAccess.get_file_as_string(path).strip_edges() == version:
		return true
	# Les versions antérieures n'écrivaient pas de témoin. Une installation
	# sans témoin peut donc contenir des binaires de la version précédente.
	if not _purge_shaders(root, started_at) or not _purge_pipelines(root, started_at):
		return false
	var marker := FileAccess.open(path, FileAccess.WRITE)
	return marker != null and marker.store_string(version)


static func _remove_binary(folder: DirAccess, file: String, started_at: int) -> bool:
	if folder.is_link(file):
		return true
	# Sans installateur, le moteur a déjà pu écrire ses premiers shaders
	# avant _ready(). Les conserver dès le tout premier lancement du jeu.
	if started_at > 0 and FileAccess.get_modified_time(folder.get_current_dir().path_join(file)) >= started_at:
		return true
	return folder.remove(file) == OK


static func _purge_shaders(root: DirAccess, started_at: int) -> bool:
	# Godot 4.8 range les variantes par famille, empreinte du shader et clé
	# de compilation. Garder les dossiers, les liens et tout fichier inconnu.
	if root.is_link("shader_cache") or not root.dir_exists("shader_cache"):
		return true
	var shaders := DirAccess.open(root.get_current_dir().path_join("shader_cache"))
	if not shaders:
		return false
	for family in shaders.get_directories():
		if shaders.is_link(family):
			continue
		var folder := DirAccess.open(shaders.get_current_dir().path_join(family))
		if not folder:
			return false
		for key in folder.get_directories():
			if folder.is_link(key) or key.length() != 64 or not key.is_valid_hex_number(false):
				continue
			var variants := DirAccess.open(folder.get_current_dir().path_join(key))
			if not variants:
				return false
			for file in variants.get_files():
				var id := file.get_slice(".", 0)
				if file.ends_with(".cache") and id.length() == 40 and id.is_valid_hex_number(false) \
						and not _remove_binary(variants, file, started_at):
					return false
	return true


static func _purge_pipelines(root: DirAccess, started_at: int) -> bool:
	if root.is_link("vulkan") or not root.dir_exists("vulkan"):
		return true
	var pipelines := DirAccess.open(root.get_current_dir().path_join("vulkan"))
	if not pipelines:
		return false
	for file in pipelines.get_files():
		if file.match("pipelines.*.cache") and not file.ends_with(".editor.cache") \
				and not _remove_binary(pipelines, file, started_at):
			return false
	return true
