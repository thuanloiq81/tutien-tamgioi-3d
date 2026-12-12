extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== VERIFY F9 POSE TUNER & SKILL DIRECTIONS ===")

	# 1. Verify _get_caster_forward & spawn_fire_ring direction on plain Node3D (Preview Studio actor)
	var actor := Node3D.new()
	root.add_child(actor)
	actor.rotation_degrees = Vector3(0.0, 0.0, 0.0) # Facing +Z
	var fwd0: Vector3 = SkillVFX3D._get_caster_forward(actor)
	assert(fwd0.z > 0.99, "FAIL: actor facing +Z returned %s" % str(fwd0))
	actor.rotation_degrees = Vector3(0.0, 90.0, 0.0) # Facing +X
	var fwd90: Vector3 = SkillVFX3D._get_caster_forward(actor)
	assert(fwd90.x > 0.99, "FAIL: actor facing +X returned %s" % str(fwd90))
	actor.rotation_degrees = Vector3(0.0, 180.0, 0.0) # Facing -Z
	var fwd180: Vector3 = SkillVFX3D._get_caster_forward(actor)
	assert(fwd180.z < -0.99, "FAIL: actor facing -Z returned %s" % str(fwd180))
	print("  [OK] SkillVFX3D._get_caster_forward verified at 0°(+Z), 90°(+X), 180°(-Z): %s | %s | %s" % [
		str(fwd0.snapped(Vector3(0.01,0.01,0.01))),
		str(fwd90.snapped(Vector3(0.01,0.01,0.01))),
		str(fwd180.snapped(Vector3(0.01,0.01,0.01)))
	])

	# Test spawn_fire_ring actually spawns spark_cone in front (+Z) of actor
	actor.rotation_degrees = Vector3.ZERO
	var vfx_box := Node3D.new()
	root.add_child(vfx_box)
	SkillVFX3D.spawn_fire_ring(vfx_box, actor, 1.8, 0, 1)
	await process_frame
	var ctrl := vfx_box.get_child(0) if vfx_box.get_child_count() > 0 else null
	var spark := ctrl.get_child(0) as GPUParticles3D if (ctrl and ctrl.get_child_count() > 0) else null
	assert(spark != null and spark.position.z > 0.2, "FAIL: spark_cone not placed in front (+Z)!")
	var pm := spark.process_material as ParticleProcessMaterial
	assert(pm != null and pm.direction.z > 0.9, "FAIL: spark_cone direction not +Z: %s" % str(pm.direction))
	print("  [OK] spawn_fire_ring spark_cone pos=%s dir=%s (100%% forward +Z!)" % [
		str(spark.position.snapped(Vector3(0.01,0.01,0.01))),
		str(pm.direction.snapped(Vector3(0.01,0.01,0.01)))
	])
	vfx_box.free()
	actor.free()

	# 2. Verify AnimPoseModifier3D auto-attaches via CustomAnimations3D on Nam & Nu and narrows idle/walk/run
	for path in ["res://assets_3d/nam.glb", "res://assets_3d/nu.glb"]:
		var ps := load(path) as PackedScene
		var inst := ps.instantiate()
		root.add_child(inst)
		var skel := _find_skel(inst)
		var ap := _find_ap(inst)
		CustomAnimations3D.install_custom_animations(ap, skel, "idle")
		var mod := skel.get_node_or_null("AnimPoseModifier3D")
		assert(mod != null, "FAIL: AnimPoseModifier3D not attached on %s" % path)
		mod.set("instant_mode", true)
		var l_foot := skel.find_bone("mixamorig_LeftFoot")
		var r_foot := skel.find_bone("mixamorig_RightFoot")
		for a_name in ["idle", "walk", "run"]:
			ap.play(a_name)
			await process_frame
			await process_frame
			var lf := skel.get_bone_global_pose(l_foot).origin
			var rf := skel.get_bone_global_pose(r_foot).origin
			var fw := absf(lf.x - rf.x)
			assert(fw < 0.32, "FAIL: %s %s still too wide: %.3f" % [path, a_name, fw])
			print("  [OK] %-18s %-5s | foot_W=%.3fm (L_x=%+.3f R_x=%+.3f)" % [path.get_file(), a_name, fw, lf.x, rf.x])
		inst.free()

	print("=== ALL POSE & SKILL DIRECTION CHECKS PASSED ===")
	quit(0)

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r: return r
	return null

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r: return r
	return null
