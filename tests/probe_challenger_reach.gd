extends SceneTree
## Probe: from where can the player actually reach the Street Challenger?
##
## Loads the real town, teleports the real Player to a ring of positions around
## DuelistNPC, lets physics settle, and reports whether the NPC's InteractionArea
## saw the player. This is a measurement, not a test: it prints the nearest
## reachable radius that fired and the nearest radius that did not.

const TOWN := "res://scenes/main.tscn"

func _initialize() -> void:
	call_deferred("_run")

func _settle(frames: int) -> void:
	for i in frames:
		await physics_frame

func _run() -> void:
	var scene: Node = load(TOWN).instantiate()
	root.add_child(scene)
	await _settle(6)

	var npc: Node3D = scene.get_node_or_null("CrashTownPrototype/DuelistNPC")
	var player: Node3D = scene.get_node_or_null("Player")
	if npc == null or player == null:
		for child in scene.get_children():
			print("  child: %s (%s)" % [child.name, child.get_class()])
		print("PROBE FAILED: no DuelistNPC or Player in the town")
		quit(1)
		return
	var area := npc.get_node_or_null("InteractionArea") as Area3D
	var shape_node := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var sphere := shape_node.shape as SphereShape3D
	var resident: Node3D = scene.get_node_or_null("CrashTownPrototype/TestNPC")
	print("PROBE: resident at %s, player spawn %s" % [resident.global_position if resident else Vector3.ZERO, player.global_position])
	print("PROBE: duelist at %s, sphere radius %.2f, area pos %s" % [npc.global_position, sphere.radius, shape_node.global_position])

	var fired: Array[String] = []
	var nearest := 99.0
	var nearest_hit := 99.0
	var max_hit := 0.0
	for angle_deg in range(0, 360, 15):
		var dir := Vector3(cos(deg_to_rad(angle_deg)), 0, sin(deg_to_rad(angle_deg)))
		for step in range(10, 41):
			var r := step * 0.1
			player.global_position = npc.global_position + dir * r
			await _settle(2)
			var actual := Vector2(player.global_position.x - npc.global_position.x, player.global_position.z - npc.global_position.z).length()
			if bool(npc.get("player_nearby")):
				if actual > max_hit:
					max_hit = actual
				if actual < nearest_hit:
					nearest_hit = actual
				if actual < nearest:
					nearest = actual
				fired.append("angle %d r %.1f (player ended %.2f away)" % [angle_deg, r, actual])
			# restore the player to the spawn before the next try
			player.global_position = npc.global_position + dir * r
	print("PROBE: fired from %d sampled positions" % fired.size())
	for line in fired.slice(0, 8):
		print("  " + line)
	print("PROBE: nearest standing distance that fired = %.2f m, farthest = %.2f m" % [nearest_hit, max_hit])
	print("PROBE: player radius check done")

	# Where can the player actually stand? Use the player's own shape and mask.
	var body := player as CharacterBody3D
	var player_shape_node := player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	print("PROBE: player shape %s, mask %d" % [player_shape_node.shape, body.collision_mask])
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = player_shape_node.shape
	params.collision_mask = body.collision_mask
	var nearest_free := 99.0
	var free_count := 0
	for angle_deg in range(0, 360, 10):
		var dir := Vector3(cos(deg_to_rad(angle_deg)), 0, sin(deg_to_rad(angle_deg)))
		for step in range(5, 41):
			var r := step * 0.1
			params.transform = Transform3D(Basis(), npc.global_position + dir * r + Vector3(0, 0.95, 0))
			var hits := space.intersect_shape(params, 1)
			if hits.is_empty():
				nearest_free = min(nearest_free, r)
				free_count += 1
				break
	print("PROBE: nearest free standing point around the duelist = %.2f m (from %d directions)" % [nearest_free, free_count])
	quit(0)
