extends Node
## The Crash Town duel loop's town-side state.
##
## A player walks up to a challenger NPC, the town asks for a duel, the field
## plays it, the result comes back, and a save keeps both the player's place and
## the duel. This script owns the two things that have to survive a scene change:
## the duel that was accepted and not finished, and the outcome of the last one.
##
## What it deliberately does not do: run a duel, read engine state, or decide
## what a win means beyond the quest completion its content record declares. The
## field owns the duel; this owns the promise made to the player in town.
##
## The pending duel is written to the save when it is accepted and cleared once
## when it is resolved, which is what makes an interrupted duel recoverable
## rather than lost. It is recovered by starting that duel again from the town
## with the seed it was accepted with: the OCG engine keeps no state across a
## restart, so there is no mid-board duel to return to, and the interface says so
## instead of pretending otherwise.

signal duel_requested(duel_id: String)
signal duel_resolved(duel_id: String, outcome: String)

const TOWN_SCENE := "res://scenes/main.tscn"
const FIELD_SCENE := "res://scenes/duel/duel_field.tscn"

const OUTCOME_WIN := "win"
const OUTCOME_LOSS := "loss"
const OUTCOME_DRAW := "draw"
const OUTCOME_UNFINISHED := "unfinished"
const OUTCOMES := [OUTCOME_WIN, OUTCOME_LOSS, OUTCOME_DRAW, OUTCOME_UNFINISHED]
const MAX_DUEL_HISTORY_ENTRIES := 100

## The town is a 50x50 plane inside walls at +/-24.5. A position outside this box
## is not a place a player can stand, so a save that names one is refused rather
## than applied: a stale or edited save must never drop the player at the origin
## or through a wall.
const TOWN_LIMIT := 24.0
const TOWN_FLOOR_MIN := -1.0
const TOWN_FLOOR_MAX := 12.0

var pending_duel: Dictionary = {}
## Loaded on the first duel request and kept: the town resolves both decks before
## it promises a duel, so a challenge that cannot be dealt is refused in town
## rather than after the scene change.
var _deck_library: LegacyDeckLibrary = null
## Durable outcome per duel id, so a completed duel stays completed.
var duel_results: Dictionary = {}
## Every resolved duel, including repeat attempts at the same duel id.
var duel_history: Array[Dictionary] = []
## The most recent result, kept for the town's banner.
var last_result: Dictionary = {}
## Why the last restore or request was refused. Empty when nothing was refused.
var last_refusal: String = ""
## A seed to use instead of the clock. A test sets this so a duel it plays through
## the real engine is the same duel every run; play leaves it at 0.
var forced_seed: int = 0

var _result_notice_shown := false
var _adopted := false
## Where the player stands when they are in town, held in memory so the town can
## place them after a scene change. `_anchor_unapplied` makes it one-shot: a
## scene reload must not keep dragging the player back to an old spot.
var _town_anchor: Dictionary = {}
var _anchor_unapplied := false

func _ready() -> void:
	call_deferred("_adopt_loaded_state")

# ------------------------------------------------------------------ town entry

## Records a duel the player just accepted and moves to the field.
## `player` supplies the place to come back to; without it there is nothing
## honest to return the player to, so the request is refused.
func request_duel(duel_id: String, npc_id: String, quest_id: String, player: Node3D = null, seed_override: int = 0) -> Dictionary:
	last_refusal = ""
	if duel_id.strip_edges().is_empty():
		return _refuse("A duel needs a duel id, so no duel was started.")
	if npc_id.strip_edges().is_empty():
		return _refuse("A duel needs the NPC that offered it, so no duel was started.")
	var challenger := player if player != null else _player_node()
	if challenger == null:
		return _refuse("The duel needs the player's position to return to, so no duel was started.")
	var here: Vector3 = challenger.global_position
	if not position_is_valid(here):
		return _refuse("The player is not standing somewhere the town can return them to, so no duel was started.")
	if not pending_duel.is_empty() and String(pending_duel.get("duel_id", "")) != duel_id:
		return _refuse("The duel '%s' is still pending, so '%s' was not started." % [String(pending_duel.get("duel_id", "")), duel_id])

	var seed_value := seed_override if seed_override > 0 else _new_seed()
	# Both decks are resolved here, before anything is promised: the pair is what
	# the field will deal, what the save records, and what a reload deals again.
	var pair := _resolve_duel_pair(duel_id)
	if not bool(pair.get("ok", false)):
		return _refuse(String(pair.get("error", "The decks for this duel could not be resolved, so it was not started.")))
	# A request can arrive while the same duel is already pending and armed. The
	# rollback below has to put that state back, not empty it: "leave the town as
	# it was" means the previous promise, its seed and its anchor.
	var previous_pending: Dictionary = pending_duel.duplicate(true)
	var previous_anchor: Dictionary = _town_anchor.duplicate(true)
	var previous_anchor_unapplied := _anchor_unapplied
	pending_duel = {
		"duel_id": duel_id,
		"npc_id": npc_id,
		"quest_id": quest_id,
		"seed": seed_value,
		"return_position": [here.x, here.y, here.z],
		"return_rotation_y": challenger.rotation.y,
		"decks": {
			"player": (pair.get("player", []) as Array).duplicate(),
			"opponent": (pair.get("opponent", []) as Array).duplicate(),
			"opponent_deck": String(pair.get("opponent_deck", "")),
			"rules": String(pair.get("rules", "")),
		},
	}
	_town_anchor = {"position": here, "rotation_y": challenger.rotation.y}
	_anchor_unapplied = true
	var save_status := _write_save()
	if save_status == SAVE_FAILED:
		# The duel never reached the disk, so it must not become the scene the
		# player is looking at: a duel that a restart would forget is worse than
		# no duel. Put back exactly what was there before the request - which may
		# be the same duel, still pending, with the seed and anchor it already had
		# - so the offer can be taken again.
		pending_duel = previous_pending
		_town_anchor = previous_anchor
		_anchor_unapplied = previous_anchor_unapplied
		return _refuse("The duel could not be saved, so it was not started. Try again.")
	duel_requested.emit(duel_id)
	_change_scene(FIELD_SCENE)
	return {"ok": true, "error": "", "duel": pending_duel.duplicate(true), "durable": save_status == SAVE_WRITTEN, "save_status": save_status}

## What the field asks for when it opens. It does not clear the record: a duel
## that never reaches a result must stay pending.
func take_pending_duel() -> Dictionary:
	return pending_duel.duplicate(true)

func is_pending() -> bool:
	return not pending_duel.is_empty()

## True when the pending duel belongs to this NPC, which is what makes talking to
## the challenger again resume it instead of replaying their offer.
func pending_for(npc_id: String) -> bool:
	return not pending_duel.is_empty() and String(pending_duel.get("npc_id", "")) == npc_id

## Re-enters a duel that was already accepted. The recorded seed and return
## position are kept, so the same duel is offered again rather than a new one.
func resume_pending_duel() -> Dictionary:
	last_refusal = ""
	if pending_duel.is_empty():
		return _refuse("No duel is pending, so there is nothing to resume.")
	_change_scene(FIELD_SCENE)
	return {"ok": true, "error": "", "duel": pending_duel.duplicate(true), "seed": int(pending_duel.get("seed", 0))}

# ------------------------------------------------------------------ the result

## Closes the pending duel with the outcome the field read from the engine.
## An unfinished outcome records that the duel stopped without a result and
## leaves the quest alone; the duel is no longer pending either way, because the
## player is no longer in it.
func resolve_duel(outcome: String) -> Dictionary:
	last_refusal = ""
	if pending_duel.is_empty():
		return _refuse("No duel is pending, so there is no result to record.")
	var resolved_outcome := outcome if OUTCOMES.has(outcome) else OUTCOME_UNFINISHED
	var duel := pending_duel.duplicate(true)
	# Everything below is rolled back if the write fails, so a result can be
	# recorded once, retried, and never lost or counted twice.
	var previous_results: Dictionary = duel_results.duplicate(true)
	var previous_history: Array[Dictionary] = duel_history.duplicate(true)
	var previous_last: Dictionary = last_result.duplicate(true)
	var quests := get_node_or_null("/root/QuestManager")
	var previous_quests: Dictionary = {}
	if quests != null and quests.has_method("snapshot_progress"):
		previous_quests = quests.call("snapshot_progress")
	var previous_completed: Array = []
	if quests != null:
		previous_completed = (quests.get("completed_quest_ids") as Array).duplicate()
	pending_duel = {}
	duel_results[String(duel.get("duel_id", ""))] = resolved_outcome
	last_result = {
		"duel_id": String(duel.get("duel_id", "")),
		"npc_id": String(duel.get("npc_id", "")),
		"quest_id": String(duel.get("quest_id", "")),
		"opponent_deck": String((duel.get("decks", {}) as Dictionary).get("opponent_deck", "")),
		"rules": String((duel.get("decks", {}) as Dictionary).get("rules", "")),
		"outcome": resolved_outcome,
		"resolved_at_unix": int(Time.get_unix_time_from_system()),
	}
	duel_history.append(last_result.duplicate(true))
	while duel_history.size() > MAX_DUEL_HISTORY_ENTRIES:
		duel_history.pop_front()
	_result_notice_shown = false
	var quest_completed := false
	if resolved_outcome == OUTCOME_WIN:
		# Completing the quest emits quest_completed, and SaveManager answers that
		# with a checkpoint of its own. This function writes the save below, so the
		# automatic one is suspended across the completion: one state change, one
		# write. Two writes leave a window where the disk already holds the result
		# while the code below is about to decide it does not.
		var save_manager := get_node_or_null("/root/SaveManager")
		if save_manager != null and save_manager.has_method("suspend_automatic_saves"):
			save_manager.call("suspend_automatic_saves")
		quest_completed = _complete_duel_quest(String(duel.get("quest_id", "")))
		if save_manager != null and save_manager.has_method("resume_automatic_saves"):
			save_manager.call("resume_automatic_saves")
	var save_status := _write_save()
	if save_status == SAVE_FAILED:
		# Nothing reached the disk, so nothing may change in memory either. The
		# duel stays pending with its own seed, the result is not recorded, and the
		# quest is put back exactly as it was: completed list, active quest and the
		# HUD text that said the challenge was answered. Rolling back the completed
		# list alone left the town announcing a win the save had refused.
		pending_duel = duel
		duel_results = previous_results
		duel_history = previous_history
		last_result = previous_last
		if quests != null:
			if not previous_quests.is_empty() and quests.has_method("restore_progress"):
				quests.call("restore_progress", previous_quests)
			else:
				var completed: Array = quests.get("completed_quest_ids")
				completed.clear()
				completed.append_array(previous_completed)
				quests.call("_refresh_hud")
		return {
			"ok": false,
			"error": "The result could not be saved, so it is still pending.",
			"duel": duel.duplicate(true),
			"outcome": resolved_outcome,
			"quest_completed": false,
			"durable": false,
			"save_status": save_status,
			"retryable": true,
		}
	duel_resolved.emit(String(duel.get("duel_id", "")), resolved_outcome)
	return {
		"ok": true,
		"error": "",
		"duel": duel,
		"outcome": resolved_outcome,
		"quest_completed": quest_completed,
		"durable": save_status == SAVE_WRITTEN,
		"save_status": save_status,
		"retryable": false,
	}

## The town shows the last result once per visit. A reload shows it again,
## because the result is what the save restored, not a passing animation.
func take_result_notice() -> Dictionary:
	if last_result.is_empty() or _result_notice_shown:
		return {}
	_result_notice_shown = true
	return last_result.duplicate(true)

func outcome_for(duel_id: String) -> String:
	return String(duel_results.get(duel_id, ""))

## Back to town from the field. A duel that is still running stays pending, which
## is the state a save can record and the town can offer again.
func return_to_town() -> void:
	_change_scene(TOWN_SCENE)

# ------------------------------------------------------------------ the position

## A position the town can actually place a player at.
func position_is_valid(position: Vector3) -> bool:
	if is_nan(position.x) or is_nan(position.y) or is_nan(position.z):
		return false
	if not (is_finite(position.x) and is_finite(position.y) and is_finite(position.z)):
		return false
	if absf(position.x) > TOWN_LIMIT or absf(position.z) > TOWN_LIMIT:
		return false
	return position.y >= TOWN_FLOOR_MIN and position.y <= TOWN_FLOOR_MAX

## The place the player returns to after a resolved or interrupted duel, or {}
## when the town has no anchor for them.
func return_transform() -> Dictionary:
	return _town_anchor.duplicate()

## The anchor, once. The town calls this when it loads so a reload cannot keep
## re-applying a position the player has walked away from.
func take_town_anchor() -> Dictionary:
	if not _anchor_unapplied or _town_anchor.is_empty():
		return {}
	_anchor_unapplied = false
	return _town_anchor.duplicate()

# ------------------------------------------------------------------ save state

## Everything this loop owns, in the shape SaveManager writes.
## In town the live player position is the truth; in the field there is no
## player node, so the anchor the duel was accepted from is.
func export_state() -> Dictionary:
	var town: Dictionary = {}
	var player := _player_node()
	if player != null and position_is_valid(player.global_position):
		town = {
			"position": [player.global_position.x, player.global_position.y, player.global_position.z],
			"rotation_y": player.rotation.y,
		}
	elif not _town_anchor.is_empty():
		var anchor_position: Vector3 = _town_anchor.get("position", Vector3.ZERO)
		if position_is_valid(anchor_position):
			town = {
				"position": [anchor_position.x, anchor_position.y, anchor_position.z],
				"rotation_y": float(_town_anchor.get("rotation_y", 0.0)),
			}
	return {
		"town": town,
		"duel": {
			"pending": pending_duel.duplicate(true),
			"results": duel_results.duplicate(true),
			"history": duel_history.duplicate(true),
			"last_result": last_result.duplicate(true),
		},
	}

## Adopts what SaveManager read off disk. The position is validated here, not in
## the save layer: a save is not a trusted source of places, and a refused
## position leaves the player where the scene put them and says so.
func restore_state(state: Dictionary) -> Dictionary:
	last_refusal = ""
	var town: Dictionary = state.get("town", {})
	var duel: Dictionary = state.get("duel", {})
	if typeof(town) != TYPE_DICTIONARY:
		town = {}
	if typeof(duel) != TYPE_DICTIONARY:
		duel = {}

	pending_duel = {}
	var stored_pending: Variant = duel.get("pending", {})
	if typeof(stored_pending) == TYPE_DICTIONARY and not (stored_pending as Dictionary).is_empty():
		var accepted := _sanitize_pending(stored_pending)
		if accepted.is_empty():
			last_refusal = _pending_refusal if not _pending_refusal.is_empty() else "The saved duel is incomplete, so it was not restored."
		else:
			pending_duel = accepted

	duel_results = {}
	var stored_results: Variant = duel.get("results", {})
	if typeof(stored_results) == TYPE_DICTIONARY:
		for key in stored_results:
			var value: Variant = stored_results[key]
			if typeof(value) == TYPE_STRING and OUTCOMES.has(String(value)):
				duel_results[String(key)] = String(value)

	last_result = {}
	var stored_last: Variant = duel.get("last_result", {})
	if typeof(stored_last) == TYPE_DICTIONARY and not (stored_last as Dictionary).is_empty():
		var outcome := String(stored_last.get("outcome", ""))
		if OUTCOMES.has(outcome):
			last_result = {
				"duel_id": String(stored_last.get("duel_id", "")),
				"npc_id": String(stored_last.get("npc_id", "")),
				"quest_id": String(stored_last.get("quest_id", "")),
				"opponent_deck": String(stored_last.get("opponent_deck", "")),
				"rules": String(stored_last.get("rules", "")),
				"outcome": outcome,
				"resolved_at_unix": int(stored_last.get("resolved_at_unix", 0)),
			}
	duel_history.clear()
	var stored_history: Variant = duel.get("history", [])
	if typeof(stored_history) == TYPE_ARRAY:
		for entry in stored_history:
			if typeof(entry) == TYPE_DICTIONARY and _valid_history_entry(entry):
				duel_history.append((entry as Dictionary).duplicate(true))
	while duel_history.size() > MAX_DUEL_HISTORY_ENTRIES:
		duel_history.pop_front()
	if duel_history.is_empty() and not last_result.is_empty() and _valid_history_entry(last_result):
		duel_history.append(last_result.duplicate(true))
	_result_notice_shown = false

	var restored_position := {}
	if not town.is_empty():
		restored_position = _sanitize_position(town)
		if restored_position.is_empty():
			last_refusal = "The saved position is not somewhere the town can place the player, so it was refused."
	if restored_position.is_empty() and not pending_duel.is_empty():
		# A pending duel carries its own return position; it is the anchor when the
		# save's town section is missing or was refused.
		var pending_anchor := _sanitize_position({
			"position": pending_duel.get("return_position", []),
			"rotation_y": pending_duel.get("return_rotation_y", 0.0),
		})
		if not pending_anchor.is_empty():
			restored_position = pending_anchor
	_town_anchor = restored_position.duplicate()
	_anchor_unapplied = not restored_position.is_empty()
	return {"ok": last_refusal.is_empty(), "error": last_refusal, "position": restored_position}

# ------------------------------------------------------------------ internals

## Clears campaign-only state after the player confirms a fresh start.
func reset_campaign_state() -> void:
	pending_duel.clear()
	duel_results.clear()
	duel_history.clear()
	last_result.clear()
	last_refusal = ""
	forced_seed = 0
	_result_notice_shown = false
	_town_anchor.clear()
	_anchor_unapplied = false
	_adopted = true

func _adopt_loaded_state() -> void:
	if _adopted:
		return
	_adopted = true
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager == null or not save_manager.has_method("take_loaded_state"):
		return
	var loaded: Dictionary = save_manager.call("take_loaded_state")
	if loaded.is_empty():
		return
	restore_state(loaded)

func _valid_history_entry(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var entry: Dictionary = value
	if String(entry.get("duel_id", "")).is_empty() or String(entry.get("npc_id", "")).is_empty():
		return false
	if not OUTCOMES.has(String(entry.get("outcome", ""))):
		return false
	return typeof(entry.get("resolved_at_unix", null)) == TYPE_INT

func _sanitize_pending(stored: Dictionary) -> Dictionary:
	_pending_refusal = ""
	for key in ["duel_id", "npc_id", "quest_id"]:
		if typeof(stored.get(key, null)) != TYPE_STRING or String(stored.get(key, "")).strip_edges().is_empty():
			return {}
	# A seed is a number, however the file spells it: ConfigFile round-trips an
	# int, but a hand-edited save can hold 4242.0 or "4242" and those are the same
	# duel. Only a value that is not a whole number at all is refused.
	var seed_value := 0
	var stored_seed: Variant = stored.get("seed", null)
	match typeof(stored_seed):
		TYPE_INT:
			seed_value = int(stored_seed)
		TYPE_FLOAT:
			var float_seed := float(stored_seed)
			if is_finite(float_seed) and floor(float_seed) == float_seed:
				seed_value = int(float_seed)
		TYPE_STRING:
			var text_seed := String(stored_seed).strip_edges()
			if text_seed.is_valid_int():
				seed_value = text_seed.to_int()
	# The seed is what makes a resumed duel the same duel. Zero or negative is
	# not a seed the field would ever start, and duel_field.gd substitutes the
	# clock for anything <= 0, so accepting one would silently turn the saved
	# duel into a different one. Refuse it here, where the reason is known.
	if seed_value <= 0:
		_pending_refusal = "The saved duel has no usable seed, so it was not restored."
		return {}
	# The three ids are not independent strings: the NPC record names the duel it
	# offers and the quest it gives. A save that names content this build does not
	# have is refused at load rather than restored into a loop that cannot finish
	# it.
	if not _content_matches(String(stored["duel_id"]), String(stored["npc_id"]), String(stored["quest_id"])):
		_pending_refusal = "The saved duel names content this build does not have, so it was not restored."
		return {}
	# The decks the duel was accepted with. A save written before the pair was
	# recorded carries none, and the field resolves it from the duel record; a
	# save that carries one must carry a playable one, because it is the pair a
	# restore will deal.
	var decks: Dictionary = {}
	var stored_decks: Variant = stored.get("decks", {})
	if typeof(stored_decks) == TYPE_DICTIONARY and not (stored_decks as Dictionary).is_empty():
		var pair := DuelDecks.validate_pair(stored_decks)
		if not bool(pair.get("ok", false)):
			_pending_refusal = String(pair.get("error", "The saved duel's decks are unusable, so it was not restored."))
			return {}
		decks = {
			"player": pair["player"],
			"opponent": pair["opponent"],
			"opponent_deck": String(pair.get("opponent_deck", "")),
			"rules": String(pair.get("rules", "")),
		}
	var position: Variant = stored.get("return_position", null)
	if typeof(position) != TYPE_ARRAY or (position as Array).size() != 3:
		return {}
	var values: Array = position
	for value in values:
		if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
			return {}
	var stored_position := Vector3(float(values[0]), float(values[1]), float(values[2]))
	if not position_is_valid(stored_position):
		return {}
	if typeof(stored.get("return_rotation_y", null)) != TYPE_FLOAT and typeof(stored.get("return_rotation_y", null)) != TYPE_INT:
		return {}
	return {
		"duel_id": String(stored["duel_id"]),
		"npc_id": String(stored["npc_id"]),
		"quest_id": String(stored["quest_id"]),
		"seed": seed_value,
		"return_position": [stored_position.x, stored_position.y, stored_position.z],
		"return_rotation_y": float(stored["return_rotation_y"]),
		"decks": decks,
	}

## The reason a pending record was refused, so restore_state can say which check
## failed instead of the one generic sentence it used to print for all of them.
var _pending_refusal := ""

## True when the three ids agree with each other and with the content package:
## the NPC exists, it offers this duel, and the quest it names exists and is that
## NPC's quest.
func _content_matches(duel_id: String, npc_id: String, quest_id: String) -> bool:
	var registry := get_node_or_null("/root/ContentRegistry")
	if registry == null:
		return false
	var npc: Dictionary = registry.call("get_npc", npc_id)
	if npc.is_empty():
		return false
	if String(npc.get("duel_id", "")) != duel_id:
		return false
	if quest_id.is_empty():
		return true
	var quest: Dictionary = registry.call("get_quest", quest_id)
	if quest.is_empty():
		return false
	return String(quest.get("giver_npc_id", "")) == npc_id

## Both decks for a duel, resolved from the duel's content record. The town asks
## this before it promises a duel, so a challenge whose decks cannot be dealt is
## refused while the player is still standing in front of the NPC.
func _resolve_duel_pair(duel_id: String) -> Dictionary:
	var registry := get_node_or_null("/root/ContentRegistry")
	if registry == null:
		return {"ok": false, "error": "The content registry is not available, so the duel was not started."}
	var record: Dictionary = registry.call("get_duel", duel_id)
	if record.is_empty():
		return {"ok": false, "error": "The duel '%s' has no content record, so it was not started." % duel_id}
	if _deck_library == null:
		_deck_library = LegacyDeckLibrary.new()
		if not _deck_library.load_from_files():
			return {"ok": false, "error": "The card data is unavailable, so the duel was not started: " + _deck_library.last_error}
	return DuelDecks.pair_for(record, _deck_library)

func _sanitize_position(town: Dictionary) -> Dictionary:
	var stored: Variant = town.get("position", null)
	if typeof(stored) != TYPE_ARRAY or (stored as Array).size() != 3:
		return {}
	var values: Array = stored
	for value in values:
		if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
			return {}
	var position := Vector3(float(values[0]), float(values[1]), float(values[2]))
	if not position_is_valid(position):
		return {}
	var rotation_value: Variant = town.get("rotation_y", 0.0)
	if typeof(rotation_value) != TYPE_FLOAT and typeof(rotation_value) != TYPE_INT:
		return {}
	return {"position": position, "rotation_y": float(rotation_value)}

## A win completes the quest its challenge record names, starting it first when a
## reload lost the active quest. A quest that cannot be started is not forced.
func _complete_duel_quest(quest_id: String) -> bool:
	if quest_id.is_empty():
		return false
	if QuestManager.is_quest_completed(quest_id):
		return true
	if not QuestManager.is_quest_active(quest_id):
		var quest: Dictionary = ContentRegistry.get_quest(quest_id)
		if quest.is_empty():
			return false
		var title := ContentRegistry.get_localized_text(String(quest.get("title_key", "")))
		var objective := ContentRegistry.get_localized_text(String(quest.get("objective_key", "")))
		if not QuestManager.start_quest(quest_id, title, objective):
			return false
	QuestManager.complete_quest(quest_id)
	return QuestManager.is_quest_completed(quest_id)

## What the last durable write did. "Not attempted" is not a failure: tests and
## the field's preview disable automatic saves on purpose, and a caller that
## treated that as a failed write would refuse work that is perfectly valid.
const SAVE_NOT_ATTEMPTED := 0
const SAVE_WRITTEN := 1
const SAVE_FAILED := 2

func _write_save() -> int:
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager == null or not bool(save_manager.get("automatic_saves_enabled")):
		return SAVE_NOT_ATTEMPTED
	return SAVE_WRITTEN if int(save_manager.call("save_game")) == OK else SAVE_FAILED

func _player_node() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player") as Node3D

func _new_seed() -> int:
	if forced_seed > 0:
		return forced_seed
	return maxi(1, int(Time.get_ticks_usec() & 0x7fffffff))

func _change_scene(path: String) -> void:
	var tree := get_tree()
	if tree == null:
		return
	tree.change_scene_to_file(path)

func _refuse(reason: String) -> Dictionary:
	last_refusal = reason
	return {"ok": false, "error": reason}
