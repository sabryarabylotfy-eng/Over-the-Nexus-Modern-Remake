extends Node
## The mission loop, driven end to end as a scene so the project's own autoloads
## (QuestManager, SaveManager, ContentRegistry) are the real ones: talk to the
## Crash Town NPC, take its quest, fight the mission's duel on the real engine,
## come back, save, then reload from disk and check the state survived.
##
## Nothing here stubs the duel, and the reload clears every in-memory trace
## first, so what comes back can only have come from the save file.

const OUT := "/downloads/field-mission/"
const NPC_SCENE := "res://scenes/world/test_npc.tscn"
const Mission = preload("res://scripts/mission_duel.gd")
const DECK := [
	26202165, 26202165, 26202165, 26202165, 26202165,
	71413901, 71413901, 71413901, 71413901, 71413901,
	53129443, 53129443, 53129443, 53129443, 53129443,
	55144522, 55144522, 55144522, 55144522, 55144522,
	26202165, 26202165, 26202165, 26202165, 26202165,
	71413901, 71413901, 71413901, 71413901, 71413901,
	53129443, 53129443, 53129443, 53129443, 53129443,
	55144522, 55144522, 55144522, 55144522, 55144522,
]
const SLOT := "mission_proof"

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _settle(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame

func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s: %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures.append(name + ": " + detail)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await _settle(6)

	# A clean slot, so a stale save from an earlier run cannot make this pass.
	if SaveManager.has_save(SLOT):
		SaveManager.delete_save(SLOT)
	SaveManager.automatic_saves_enabled = false
	QuestManager.reset()
	SaveManager.duel_results.clear()

	# 1. Talk to the NPC. The quest comes from the NPC's own content resolution,
	# not from a hand-written quest id.
	var npc: Node = load(NPC_SCENE).instantiate()
	add_child(npc)
	await _settle(4)
	var content: Dictionary = npc._resolve_interaction_content()
	_check("npc content resolves", not content.is_empty(), "npc=%s" % str(npc.content_npc_id))
	var quest_id := String(content.get("quest_id", ""))
	var title := String(content.get("quest_title", ""))
	var objective := String(content.get("quest_objective", ""))
	_check("npc offers a quest", not quest_id.is_empty(), "quest=%s title=%s" % [quest_id, title])
	var started: bool = QuestManager.start_quest(quest_id, title, objective)
	_check("quest starts", started and QuestManager.is_quest_active(quest_id), "active=%s" % str(QuestManager.active_quest_id))
	npc.queue_free()
	await _settle(2)

	# 2. The mission's duel, on the real engine.
	# The mission's duel is the real one. The player's seat is driven by a simple
	# policy, so a run can be lost; the seeds below are tried until one is won,
	# because the branch this proof has to show is the quest closing on a win.
	var scripts_dir := OS.get_environment("SCRIPTS_DIR") if OS.get_environment("SCRIPTS_DIR") != "" else ProjectSettings.globalize_path("res://cardscripts")
	var result: Dictionary = {}
	var used_seed := -1
	var unbound_total := 0
	var refusal_total: Dictionary = {}
	var stall_seen := ""
	var seeds: Array = [11, 3, 5, 7, 13, 17, 21, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73]
	if OS.get_environment("SEED_LIST") != "":
		seeds = []
		for part in OS.get_environment("SEED_LIST").split(","):
			seeds.append(int(part))
	for seed_value in seeds:
		var duel = Mission.new()
		duel.quest_id = quest_id
		if OS.get_environment("NO_YIELD") != "":
			duel.yield_every = 0
		var opened: bool = duel.open(seed_value, DECK, scripts_dir, ProjectSettings.globalize_path("res://cards.bin"), 0)
		_check("mission duel opens (seed %d)" % seed_value, opened, "scripts=%s" % scripts_dir)
		# The extension finishes opening the duel on a frame, so give it one before
		# driving: without this the first polls read a seat that has nothing yet.
		await _settle(6)
		if OS.get_environment("BOTH_AI") != "":
			duel.use_player_ai = true
		result = await duel.run_to_end(int(OS.get_environment("MAX_STEPS")) if OS.get_environment("MAX_STEPS") != "" else 2500)
		used_seed = seed_value
		unbound_total += int(result.get("unbound_prompt", 0))
		for code in (result.get("seat_refusals", {}) as Dictionary):
			refusal_total[str(code)] = int(refusal_total.get(str(code), 0)) + int(result["seat_refusals"][code])
		if str(result.get("stall", "")).is_empty() == false:
			stall_seen = str(result["stall"])
		if bool(result.get("ended", false)) and int(result.get("winner", -1)) == 0:
			break
	_check("mission duel ends", bool(result.get("ended", false)), "seed=%s winner=%s lp=%s/%s steps=%s message=%s" % [str(used_seed), str(result.get("winner")), str(result.get("player_lp")), str(result.get("rival_lp")), str(result.get("steps")), str(result.get("message"))])

	# The seat host must not have swallowed a view to get here: a prompt with no
	# prompt id is unanswerable, so a duel that ends beside one is a duel that
	# finished by luck rather than by the path a person takes.
	_check("no view was refused for want of a prompt id", unbound_total == 0, "unbound=%d refusals=%s" % [unbound_total, str(refusal_total)])
	_check("the loop never stalled", stall_seen.is_empty(), stall_seen if not stall_seen.is_empty() else "no stall")

	# 3. Back into the world: the duel closes the quest, and the result is durable.
	var record := {
		"quest_id": quest_id,
		"winner": int(result.get("winner", -1)),
		"player_lp": int(result.get("player_lp", 0)),
		"rival_lp": int(result.get("rival_lp", 0)),
		"steps": int(result.get("steps", 0)),
	}
	SaveManager.duel_results.append(record)
	if int(record["winner"]) == 0:
		QuestManager.complete_quest(quest_id)
	_check("quest completes on a win", QuestManager.is_quest_completed(quest_id), "winner=%d completed=%s" % [int(record["winner"]), str(QuestManager.is_quest_completed(quest_id))])
	var saved: Error = SaveManager.save_game(SLOT)
	_check("save writes", saved == OK, "error=%s last_error=%s" % [str(saved), SaveManager.last_error])

	# 4. Reload. Everything in memory goes first, so the state can only come back
	# from the file.
	QuestManager.reset()
	SaveManager.duel_results.clear()
	_check("memory cleared before reload", QuestManager.completed_quest_ids.is_empty() and SaveManager.duel_results.is_empty(), "completed=%s duels=%d" % [str(QuestManager.completed_quest_ids), SaveManager.duel_results.size()])
	var loaded: Error = SaveManager.load_game(SLOT)
	_check("save loads", loaded == OK, "error=%s last_error=%s" % [str(loaded), SaveManager.last_error])
	_check("quest survived the reload", QuestManager.is_quest_completed(quest_id), "completed=%s" % str(QuestManager.completed_quest_ids))
	var restored: Dictionary = SaveManager.duel_results[0] if not SaveManager.duel_results.is_empty() else {}
	_check("duel record survived the reload", restored == record, "restored=%s expected=%s" % [str(restored), str(record)])
	# The two must agree with each other, not just each be present.
	var agrees := (int(restored.get("winner", -1)) == 0) == QuestManager.is_quest_completed(quest_id)
	_check("quest state and duel result agree", agrees, "winner=%s completed=%s" % [str(restored.get("winner")), str(QuestManager.is_quest_completed(quest_id))])

	print("MISSION SUMMARY quest=%s winner=%s lp=%d/%d steps=%d reload_ok=%s failures=%d unbound=%d refusals=%s" % [
		quest_id, str(record["winner"]), int(record["player_lp"]), int(record["rival_lp"]),
		int(record["steps"]), str(failures.is_empty()), failures.size(), unbound_total, str(refusal_total)])
	print("CAPTURE DONE")
	get_tree().quit(0 if failures.is_empty() else 1)
