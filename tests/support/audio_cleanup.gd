extends RefCounted
## Les lecteurs mis en file pour destruction sont libérés en fin d’image.
## Laisser ensuite le mixeur rendre ses références aux échantillons, même
## si le dernier pas de test a pris plus de temps que le délai de nettoyage.


static func drain(tree: SceneTree) -> void:
	await tree.process_frame
	var deadline := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
