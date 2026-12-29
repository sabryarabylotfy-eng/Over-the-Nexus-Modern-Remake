extends SceneTree
## Drives a real duel through DuelController against the built GDExtension.
##
## This proves the boundary in the engine rather than against fixtures: every
## response that reaches the core is one the controller encoded from a verified
## prompt, and the run stops at the first prompt type the controller has no
## verified layout for instead of guessing.
##
## It is copied into the native proof project by the GDExtension workflow, which
## is the only place the extension is built and loaded.

const Controller = preload("res://scripts/duel_controller.gd")

const DECK := [
	46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522, 55144522,
	83764718, 83764718,
	26202165, 26202165, 26202165,
	54652250, 54652250,
	89631139, 89631139, 89631139, 89631139, 89631139,
	46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522,
	26202165, 26202165, 26202165,
	54652250, 54652250, 54652250,
	89631139, 89631139, 89631139,
	46986414, 46986414, 46986414,
	55144522, 55144522, 55144522,
]

var failures := 0

func _init() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		print("SKIPPED: the OCGDuel extension is not registered in this project.")
		quit(0)
		return

	# The class is reached through ClassDB so this file still parses in the main
	# project, where the extension is deliberately not loaded.
	var duel = ClassDB.instantiate("OCGDuel")
	if duel == null:
		print("SKIPPED: the OCGDuel class could not be instantiated.")
		quit(0)
		return
	if not bool(duel.call("open", 11, ProjectSettings.globalize_path("res://scripts"), ProjectSettings.globalize_path("res://cards.bin"))):
		print("open failed: ", duel.call("last_error"))
		quit(1)
		return
	var deck := PackedInt32Array(DECK)
	if not bool(duel.call("add_deck", 0, deck)) or not bool(duel.call("add_deck", 1, deck)):
		print("deck rejected: ", duel.call("last_error"))
		quit(1)
		return
	duel.call("start")

	var controller = Controller.new()
	_expect(controller.attach(duel), "the real extension is accepted as a duel source")

	var verified_prompts := 0
	var submissions := 0
	var accepted_responses := 0
	var stopped_at := ""
	var ended := false

	for step in range(400):
		controller.poll()
		# Seat identity never changes; inspect each viewer projection and answer
		# only through the seat that owns the active engine prompt.
		var human_view: Dictionary = controller.ui_state(0)
		var opponent_view: Dictionary = controller.ui_state(1)
		var human_awaiting := bool(human_view.get("awaiting_player_input", false))
		var opponent_awaiting := bool(opponent_view.get("awaiting_player_input", false))
		var active_seat := 0 if human_awaiting else 1 if opponent_awaiting else -1
		var view: Dictionary = human_view if active_seat == 0 else opponent_view if active_seat == 1 else human_view
		if controller.state == Controller.STATE_AWAITING_CHOICE:
			_expect(human_awaiting != opponent_awaiting, "exactly one fixed seat owns each active engine prompt")
			_expect(int(view.get("player", -1)) == active_seat, "the projected prompt owner matches the fixed seat selected to answer")
		match str(view.get("state", "")):
			Controller.STATE_AWAITING_CHOICE:
				verified_prompts += 1
				_expect(active_seat >= 0, "a real prompt is visible only to its owning seat")
				if active_seat < 0:
					break
				var ids: Array = controller.option_ids(active_seat)
				_expect(not ids.is_empty(), "the owning seat receives at least one engine action")
				if ids.is_empty():
					break
				# A second poll before choosing must not advance the core or consume
				# its implicit default response.
				var prompt_kind_before := str(view.get("prompt_kind", ""))
				var player_before := int(view.get("player", -1))
				controller.poll()
				var repeated_view: Dictionary = controller.ui_state(active_seat)
				_expect(repeated_view.state == Controller.STATE_AWAITING_CHOICE, "a repeated poll leaves the real engine prompt awaiting input")
				_expect(str(repeated_view.get("prompt_kind", "")) == prompt_kind_before and int(repeated_view.get("player", -1)) == player_before, "a repeated poll preserves the real prompt identity")
				# Comparing two absences is not a check. The payload has to be
				# there, and non-empty, before anything is said about it.
				_expect(view.has("prompt") and repeated_view.has("prompt"), "both views carry a prompt payload at all")
				var prompt_payload: Variant = view.get("prompt", null)
				_expect(typeof(prompt_payload) == TYPE_DICTIONARY and not (prompt_payload as Dictionary).is_empty(), "the real-engine prompt payload is present and not empty")
				var flags_payload: Variant = view.get("flags", null)
				_expect(typeof(flags_payload) == TYPE_DICTIONARY and not (flags_payload as Dictionary).is_empty(), "the real-engine prompt flags are present and not empty")
				_expect(repeated_view.get("prompt", {}) == view.get("prompt", {}), "a repeated poll preserves the complete real-engine prompt payload")
				_expect(repeated_view.get("flags", {}) == view.get("flags", {}), "a repeated poll preserves the prompt flags")
				_expect(controller.option_ids(active_seat) == ids, "a repeated poll preserves the exact real-engine option list")
				var result: Dictionary
				if str(view.get("prompt_kind", "")) == "select_card" and int(view.get("flags", {}).get("max", 1)) > 1:
					# Multi-card prompts are toggles until the minimum is met;
					# submit the complete selection, never a one-card partial.
					for option_id in ids:
						if str(option_id) == "select_card:submit" or str(option_id) == "select_card:cancel":
							continue
						result = controller.choose_for_seat(active_seat, str(option_id))
						if not bool(result.get("ok", false)):
							break
						if controller.option_ids(active_seat).has("select_card:submit"):
							break
					if controller.option_ids(active_seat).has("select_card:submit"):
						result = controller.choose_for_seat(active_seat, "select_card:submit")
					else:
						result = {"ok": false, "error": "multi-card prompt could not reach its required minimum"}
				else:
					result = controller.choose_for_seat(active_seat, str(ids[0]))
				if not bool(result.get("ok", false)):
					push_error("FAIL: the controller refused an offered/complete selection: " + str(result.get("error", "")))
					failures += 1
					break
				if bool(result.get("toggled", false)):
					push_error("FAIL: the smoke ended on a selection toggle instead of submitting a complete response")
					failures += 1
					break
				submissions += 1
				# Poll immediately after submission: a rejected response becomes
				# MSG_RETRY and must fail this smoke instead of being counted as
				# a successful controller submission.
				controller.poll()
				_expect(controller.state != Controller.STATE_ERROR, "the real engine did not reject the submitted response")
				if controller.state != Controller.STATE_ERROR:
					accepted_responses += 1
			Controller.STATE_UNSUPPORTED:
				stopped_at = str(view.get("message", ""))
				break
			Controller.STATE_ENDED:
				ended = true
				break
			Controller.STATE_ERROR:
				push_error("FAIL: the controller reported an error in a real duel: " + str(view.get("message", "")))
				failures += 1
				break
			_:
				pass

	_expect(verified_prompts >= 1, "at least one verified prompt was rendered from the real engine")
	_expect(submissions >= 1, "at least one controller-encoded response was submitted")
	_expect(accepted_responses >= 1, "at least one submitted response was followed by a non-error engine state")
	_expect(controller.state == Controller.STATE_UNSUPPORTED or controller.state == Controller.STATE_ENDED or controller.state == Controller.STATE_READY, "the run ends in a reported state, not a guess")
	if controller.state == Controller.STATE_UNSUPPORTED:
		_expect(not stopped_at.is_empty(), "stopping at an unverified prompt is reported with its type")
		print("STOPPED AT UNVERIFIED PROMPT: ", stopped_at)
	print("verified prompts=%d submissions=%d ended=%s" % [verified_prompts, submissions, str(ended)])

	if failures == 0:
		print("DUEL CONTROLLER EXTENSION TESTS PASSED")
		quit(0)
	else:
		push_error("DUEL CONTROLLER EXTENSION TESTS FAILED: %d failure(s)" % failures)
		quit(1)

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
