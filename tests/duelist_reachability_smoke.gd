extends SceneTree
## The Street Challenger has to be reachable on foot, because he is the route a
## player takes to the duel.
##
## #135 moved DuelistNPC from (-13, 0, 6) to (-4.4, 0, -1.6) and nothing checked
## that he was still reachable afterwards. This pins it: a player standing on the
## street side of him, at a distance a walking player can occupy, must be inside
## his InteractionArea, and a player well away must not be. The second half
## matters as much as the first - an area that reports everyone is as useless as
## one that reports nobody.

const TOWN := "res://scenes/main.tscn"
## Two metres is inside the 2.2 m sphere plus the player capsule, and outside
## nothing: the probe in this branch measured the band that fires as 1.0-2.5 m.
const STAND_OFF := 2.0
const FAR_AWAY := 6.0

var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	_failed = true
	push_error("DUELIST REACHABILITY FAILED: " + reason)
	print("RESULT: duelist reachability failed - " + reason)
	quit(1)

func _settle(frames: int) -> void:
	for i in frames:
		await physics_frame

func _run() -> void:
	var scene: Node = load(TOWN).instantiate()
	root.add_child(scene)
	await _settle(6)

	var town: Node3D = scene.get_node_or_null("CrashTownPrototype")
	var player: Node3D = scene.get_node_or_null("Player")
	if town == null or player == null:
		_fail("the town has no CrashTownPrototype or Player")
		return
	var duelist: Node3D = town.get_node_or_null("DuelistNPC")
	var resident: Node3D = town.get_node_or_null("TestNPC")
	if duelist == null or resident == null:
		_fail("the town has no DuelistNPC or TestNPC")
		return

	# The challenger sits on the west side of the street, so a player walks up to
	# him from the east: that is the side the street is on.
	var street_side := Vector3(1, 0, 0)
	var standing := duelist.global_position + street_side * STAND_OFF
	# Standing room matters as much as the sphere: an NPC parked inside a
	# building still has a working interaction area, and a player can never
	# reach it. Ask the physics space whether a body fits where the player would
	# have to stand.
	var shape_node := player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape_node.shape
	params.collision_mask = (player as CharacterBody3D).collision_mask
	params.transform = Transform3D(Basis(), standing + Vector3(0, 0.95, 0))
	if not space.intersect_shape(params, 1).is_empty():
		_fail("there is no standing room %.1f m east of DuelistNPC: the player cannot walk up to him" % STAND_OFF)
		return
	print("PASS: there is standing room %.1f m east of DuelistNPC" % STAND_OFF)
	player.global_position = standing
	await _settle(4)
	if not bool(duelist.get("player_nearby")):
		_fail("a player %.1f m from DuelistNPC on the street side is not in his interaction area - he cannot be talked to" % STAND_OFF)
		return
	print("PASS: DuelistNPC sees a player standing %.1f m away on the street side" % STAND_OFF)

	player.global_position = duelist.global_position + street_side * FAR_AWAY
	await _settle(4)
	if bool(duelist.get("player_nearby")):
		_fail("DuelistNPC reports a player %.1f m away as nearby, so the check proves nothing" % FAR_AWAY)
		return
	print("PASS: DuelistNPC does not see a player %.1f m away" % FAR_AWAY)

	# The resident is the other talkable NPC and the one a player meets first; he
	# has to keep working too.
	player.global_position = resident.global_position + Vector3(-1, 0, 0) * STAND_OFF
	await _settle(4)
	if not bool(resident.get("player_nearby")):
		_fail("a player %.1f m from TestNPC is not in his interaction area" % STAND_OFF)
		return
	print("PASS: TestNPC sees a player standing %.1f m away" % STAND_OFF)

	print("DUELIST REACHABILITY TESTS PASSED: both town NPCs are talkable from where a player can stand, and neither reports a player who is far away.")
	quit(0)
