extends RefCounted

const Frames = preload("res://scripts/anim/action_frames.gd")

# Blender faces +X, Godot faces +Z. The bake has already converted the axes.
# Convert the global rotations into local tracks on the actual character rig.
static func install(player: AnimationPlayer, sk: Skeleton3D, stance: Animation, blade: Vector3) -> void:
	var prefix := str(player.get_node(player.root_node).get_path_to(sk)) + ":"
	var ids := {}
	var rest := {}
	var bind := {}
	for i in sk.get_bone_count():
		rest[i] = sk.get_bone_global_rest(i).basis.orthonormalized()
	for suffix in Frames.BONES:
		for i in sk.get_bone_count():
			if sk.get_bone_name(i).ends_with(suffix):
				ids[suffix] = i
				break
		if not ids.has(suffix):
			push_error("Missing action bone " + suffix)
			return
		var b: int = ids[suffix]
		var base: Basis = rest[b]
		if suffix.ends_with("Arm") or suffix.ends_with("Hand") or suffix.ends_with("Leg"):
			var axis := base.y
			if suffix == "RightHand":
				axis = base * blade.normalized()
			base = Basis(Quaternion(axis.normalized(), Vector3.DOWN)) * base
		bind[b] = base
	var lib := player.get_animation_library("")
	for clip in Frames.CLIPS:
		var frames: Array = Frames.CLIPS[clip]
		var anim := Animation.new()
		anim.length = (frames.size() - 1) / 30.0
		var pos := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(pos, NodePath(prefix + sk.get_bone_name(ids.Hips)))
		var tracks := {}
		for b in ids.values():
			var track := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(track, NodePath(prefix + sk.get_bone_name(b)))
			tracks[b] = track
		for f in frames.size():
			var row: Array = frames[f]
			var time := f / 30.0
			var global := {}
			for j in Frames.BONES.size():
				var b: int = ids[Frames.BONES[j]]
				var k := 3 + j * 4
				var q := Quaternion(row[k], row[k+1], row[k+2], row[k+3]).normalized()
				global[b] = Basis(q) * bind[b]
			# Shoulders inherit the chest. Keep the rest offset through unkeyed parents.
			for b in tracks:
				var parent := sk.get_bone_parent(b)
				var ancestor := parent
				while ancestor >= 0 and not global.has(ancestor):
					ancestor = sk.get_bone_parent(ancestor)
				var basis: Basis = rest.get(parent, Basis.IDENTITY)
				if ancestor >= 0:
					basis = global[ancestor] * rest[ancestor].inverse() * basis
				var local: Basis = basis.inverse() * global[b]
				anim.rotation_track_insert_key(tracks[b], time, local.orthonormalized().get_rotation_quaternion())
			# The motor owns horizontal travel. The hero's hip pivot sits above the leg joints.
			var hips := Vector3(row[0], row[1], row[2]) * 0.915
			hips += global[ids.Hips].y * 0.093
			anim.position_track_insert_key(pos, time, hips)
		for t in stance.get_track_count():
			if stance.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var path := stance.track_get_path(t)
			var b := sk.find_bone(str(path).get_slice(":", 1))
			if b < 0 or tracks.has(b):
				continue
			var tr := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(tr, path)
			var rot := sk.get_bone_rest(b).basis.get_rotation_quaternion() if sk.get_bone_name(b).ends_with("Shoulder") else stance.rotation_track_interpolate(t, 0)
			anim.rotation_track_insert_key(tr, 0, rot)
		lib.add_animation(clip, anim)
