extends SceneTree
## -- stag /tmp/ultra 0.6 1.3 2.8 3.5 pour contrôler le cadrage d’une séquence.

const Stage := preload("res://view/ultra/stage.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ids := Stage.SHOTS.keys() if args.is_empty() else [args[0]]
	var capture := args.size() > 1 and DisplayServer.get_name() != "headless"
	var times := [0.0, 0.7, 1.6, 2.4, 3.2, 3.9, 4.0]
	if args.size() > 2:
		times.clear()
		for value in args.slice(2):
			times.append(value.to_float())
	if capture:
		DirAccess.make_dir_recursive_absolute(args[1])
	for id: String in ids:
		var stage := Stage.new()
		root.add_child(stage)
		stage.setup(id)
		for t: float in times:
			stage.sample(t)
			if not stage.camera.transform.is_finite() or not stage.camera.current:
				push_error("Caméra absente ou invalide · %s · %.2f" % [id, t])
				quit(1)
				return
			if capture:
				await process_frame
				RenderingServer.force_draw(false)
				var path := "%s/%s-%04d.png" % [args[1], id, roundi(t * 1000)]
				if root.get_texture().get_image().save_png(path) != OK:
					quit(1)
					return
		stage.free()
		print("ULTRA · ", id, " · ", times.size(), " poses")
	quit()
