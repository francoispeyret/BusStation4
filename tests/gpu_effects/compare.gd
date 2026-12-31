extends SceneTree
## Comparaison des captures à fond uni de isolated.gd, hors chronométrage.
## Le premier pixel sert de fond. Compter aussi ce qui apparaît ou disparaît.

const Effects := preload("isolated.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		printerr("Fournir le dossier de référence et le dossier à vérifier après --")
		quit(1)
		return
	var failed := false
	for key in Effects.CASES:
		for frame in Effects.SHOTS:
			var filename := "%s-%03d.png" % [key, frame]
			var before := Image.load_from_file(args[0].path_join(filename))
			var after := Image.load_from_file(args[1].path_join(filename))
			if not before or not after or before.get_size() != after.get_size():
				printerr(filename, " manquante ou de dimensions différentes")
				failed = true
				continue
			var result := _compare(before, after)
			print(filename, " ", result)
			if result.foreground < 10 or result.mean > 3.0:
				failed = true
	quit(1 if failed else 0)


func _compare(before: Image, after: Image) -> Dictionary:
	before.convert(Image.FORMAT_RGB8)
	after.convert(Image.FORMAT_RGB8)
	var a := before.get_data()
	var b := after.get_data()
	var foreground := 0
	var changed := 0
	var total := 0
	for i in range(0, a.size(), 3):
		if a[i] == a[0] and a[i + 1] == a[1] and a[i + 2] == a[2] \
				and b[i] == a[0] and b[i + 1] == a[1] and b[i + 2] == a[2]:
			continue
		foreground += 1
		var diff := absi(a[i] - b[i]) + absi(a[i + 1] - b[i + 1]) + absi(a[i + 2] - b[i + 2])
		if diff > 0:
			changed += 1
		total += diff
	return {"foreground": foreground, "changed": changed, "mean": total / (3.0 * maxi(foreground, 1))}
