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

const PROMPT_BUDGET := 400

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
	var stopped_at := ""
	var ended := false
	var retries := 0
	var prompt_kinds := {}
	var prompt_budget_hit := false

	# The smoke answers every prompt with the first option the engine offers. That
	# is legal but it does not win a duel: in CI the run reached 3892 prompts and
	# 3892 accepted submissions with no retries and the duel was still asking for
	# a choice. So the run is bounded by the prompts it answers, not by the duel
	# ending. Each answered prompt costs two iterations (the poll that renders it
	# and the poll that follows the submission), so the iteration budget is twice
	# the prompt budget plus slack.
	for step in range(PROMPT_BUDGET * 2 + 10):
		var view: Dictionary = controller.poll()
		for event in view.get("events", []):
			if str(event.get("kind", "")) == "prompt":
				var kind_name := str(event.get("prompt", {}).get("kind", "?"))
				prompt_kinds[kind_name] = int(prompt_kinds.get(kind_name, 0)) + 1
			elif int(event.get("type", -1)) == 1:
				retries += 1
		match str(view.get("state", "")):
			Controller.STATE_AWAITING_CHOICE:
				if verified_prompts >= PROMPT_BUDGET:
					prompt_budget_hit = true
					break
				verified_prompts += 1
				var ids: Array = controller.option_ids()
				_expect(not ids.is_empty(), "a verified prompt in a real duel offers at least one engine action")
				if ids.is_empty():
					break
				var result: Dictionary = controller.choose(str(ids[0]))
				if not bool(result.get("ok", false)):
					push_error("FAIL: the controller refused an option it had offered: " + str(result.get("error", "")))
					failures += 1
					break
				submissions += 1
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
	_expect(submissions >= 1, "at least one controller-encoded response reached the real engine")
	if prompt_budget_hit:
		print("PROMPT BUDGET REACHED after %d prompts and %d submissions; the duel was still asking for a choice" % [verified_prompts, submissions])
	var reported: bool = controller.state == Controller.STATE_UNSUPPORTED or controller.state == Controller.STATE_ENDED or controller.state == Controller.STATE_READY or controller.state == Controller.STATE_AWAITING_CHOICE
	if not reported:
		print("STEP BUDGET EXHAUSTED after %d prompts and %d submissions; controller state: %s" % [verified_prompts, submissions, str(controller.state)])
	_expect(reported, "the run ends in a reported state, not a guess")
	if controller.state == Controller.STATE_UNSUPPORTED:
		_expect(not stopped_at.is_empty(), "stopping at an unverified prompt is reported with its type")
		print("STOPPED AT UNVERIFIED PROMPT: ", stopped_at)
	_expect(retries == 0, "the engine never rejected a controller response (no retries)")
	print("verified prompts=%d submissions=%d retries=%d ended=%s" % [verified_prompts, submissions, retries, str(ended)])
	print("prompt kinds handled: ", prompt_kinds)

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
