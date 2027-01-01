extends SceneTree

func _initialize() -> void:
	var model = load("res://models/hero.glb").instantiate()
	root.add_child(model)
	await process_frame
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var blade := Vector3.RIGHT
	preload("res://scripts/anim/blender_moves.gd").install(player, sk, player.get_animation("Combat_Stance"), blade)
	var hand := -1
	var hips := -1
	for b in sk.get_bone_count():
		if sk.get_bone_name(b).ends_with("RightHand"):
			hand = b
		if sk.get_bone_name(b).ends_with("Hips"):
			hips = b
	for clip in ["ForwardRoll", "SideCut", "SwordThrust"]:
		assert(player.has_animation(clip))
		player.play(clip)
		var sample := func(t: float) -> Vector3:
			player.seek(t, true)
			sk.force_update_all_bone_transforms()
			var tr := sk.get_bone_global_pose(hand)
			return tr.basis * blade
		if clip == "SideCut":
			assert(sample.call(0.333).x > 0.8 and sample.call(0.667).x < -0.8)
		elif clip == "SwordThrust":
			assert(sample.call(0.5).z > 0.98)
		else:
			sample.call(0.7)
			assert(sk.get_bone_global_pose(hips).origin.y < 0.3)
		print(clip, " OK")
	quit()
