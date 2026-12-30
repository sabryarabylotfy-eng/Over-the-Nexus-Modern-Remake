extends RefCounted
class_name DuelSeatSource
## Real engine state for the duel field, through the seat-aware controller.
##
## Seat 0 is the human and seat 1 is the opponent: the seat is fixed at open()
## and never swapped, whatever the coin toss does. Every read and every answer
## goes through DuelController, so this layer inherits its guarantees: only this
## seat's view, a prompt bound to the host's prompt_id, a refusal for a stale,
## duplicate, replayed or other-seat submission, and a fail-closed state for a
## prompt family the controller does not render.
##
## The one thing taken straight from the controller is the draws this seat is
## allowed to see; everything else here is presentation.

const Controller = preload("res://scripts/duel_controller.gd")

var available := false
var message := ""
var phase := "unavailable"
var hand: Array[int] = []
var zones: Dictionary = {}
var prompt: Dictionary = {}
var options: Array = []
var prompt_id := 0
var seat := 0
var deck_count := 0
var winner := -1
var rival_hand := 0
var life_points := 8000
var rival_life_points := 8000

var controller = null
## The board this seat draws on, when one is attached. A declared attack is the
## one duel event a state dictionary cannot carry, so the layer that answers the
## attack option tells the board directly.
var field: Node = null
var _duel: Object = null

func open(seed_value: int, deck: Array, scripts_dir: String, cards_bin: String, play_seat := 0) -> bool:
	seat = play_seat
	hand.clear()
	zones.clear()
	prompt = {}
	options = []
	prompt_id = 0
	if seat != 0 and seat != 1:
		phase = "unavailable"
		message = "Seat must be 0 (human) or 1 (opponent)."
		return false
	if not ClassDB.class_exists("OCGDuel"):
		phase = "unavailable"
		message = "The native duel extension is not loaded, so the field stays a preview."
		return false
	_duel = ClassDB.instantiate("OCGDuel")
	if not bool(_duel.call("open", seed_value, scripts_dir, cards_bin)):
		phase = "error"
		message = "The engine refused to open: %s" % str(_duel.call("last_error"))
		return false
	var packed := PackedInt32Array(deck)
	if not bool(_duel.call("add_deck", 0, packed)) or not bool(_duel.call("add_deck", 1, packed)):
		phase = "error"
		message = "The engine refused the deck: %s" % str(_duel.call("last_error"))
		return false
	_duel.call("start")
	if not bool(_duel.call("seat_open", seed_value)):
		phase = "error"
		message = "The seat host refused to open: %s" % str(_duel.call("last_error"))
		return false
	controller = Controller.new()
	if not bool(controller.attach(_duel, seat)):
		phase = "error"
		message = "Seat %d could not attach: %s" % [seat, controller.message]
		return false
	deck_count = deck.size()
	available = true
	phase = "ready"
	message = "Real duel open, seed %d. Seat %d." % [seed_value, seat]
	return true

## One seat view through the controller. Own draws grow the hand; a prompt the
## controller renders becomes the question; anything else is its fail-closed
## state, passed through as it stands.
func poll() -> void:
	if not available:
		return
	var view: Dictionary = controller.poll()
	phase = str(view.get("state", "error"))
	message = str(view.get("message", ""))
	winner = int(controller.winner)
	var lp: Dictionary = controller.own_life_points()
	life_points = int(lp.get("player", life_points))
	rival_life_points = int(lp.get("rival", rival_life_points))
	prompt = view.get("prompt", {})
	options = view.get("options", [])
	prompt_id = int(view.get("prompt_id", 0))
	for placement in controller.own_placements():
		var code := int(placement.get("code", 0))
		var location := int(placement.get("location", 0))
		var sequence := int(placement.get("sequence", 0))
		var position := int(placement.get("position", 0))
		var zone := ("monster%d" % sequence) if location == 0x04 else ("spell%d" % sequence)
		if sequence < 0 or sequence > 4:
			continue
		zones[zone] = {
			"id": code,
			"face_down": (position & 0x8) != 0,
			"defense": (position & 0x4) != 0,
		}
		# The card left the hand: drop one copy, not every copy of that code.
		var at := hand.find(code)
		if at != -1:
			hand.remove_at(at)
	# The hand is a multiset: a draw adds a copy, a placement removes one copy.
	# A cap on duplicates would under-count a legal deck that holds several
	# copies of a card, and a real deck can hold forty of the same one.
	for code in controller.own_draw_codes():
		hand.append(code)

## Answer by option id, with the prompt id the host handed out. The controller
## refuses a stale or foreign id before anything reaches the engine.
func answer(option_id: String) -> Dictionary:
	if phase != "awaiting_choice" or prompt_id <= 0:
		return {"ok": false, "error": "No prompt is awaiting an answer."}
	var result: Dictionary = controller.choose(option_id, prompt_id)
	if not bool(result.get("ok", false)):
		message = str(result.get("error", "the controller refused the choice"))
		return result
	# A toggle is not an answer: the prompt is still open, so the id stays bound
	# and the phase stays awaiting_choice. Reporting a toggle as an answer is how
	# a selection prompt used to spin: the id was dropped, the same prompt came
	# back, and the policy toggled the same card again for ever.
	if bool(result.get("toggled", false)):
		var selected: Array = result.get("selected", [])
		message = "Selected %d card(s); prompt %d is still open." % [selected.size(), prompt_id]
		phase = "awaiting_choice"
		return result
	var placement: Dictionary = result.get("placement", {})
	if not placement.is_empty():
		_apply_placement(placement)
	# A declared attack is not in the state this seat hands the board, so the
	# board is told here, where the choice was actually made.
	var attack: Dictionary = result.get("attack", {})
	if not attack.is_empty() and field != null and is_instance_valid(field):
		field.announce_attack(str(attack.get("zone", "")), seat)
	prompt = {}
	options = []
	prompt_id = 0
	phase = "ready"
	message = "Answered prompt %d with %s." % [int(result.get("prompt_id", 0)), option_id]
	return result

## A card this seat just played goes onto its own board, and one copy leaves the
## hand. The identity comes from the choice the player made; the zone comes with
## it, so nothing here is inferred from another seat's data.
func _apply_placement(placement: Dictionary) -> void:
	var sequence := int(placement.get("sequence", -1))
	if sequence < 0 or sequence > 4:
		return
	var zone := ("monster%d" % sequence) if int(placement.get("location", 0)) == 0x04 else ("spell%d" % sequence)
	zones[zone] = {
		"id": int(placement.get("code", 0)),
		"face_down": bool(placement.get("face_down", false)),
		"defense": false,
	}
	var code := int(placement.get("code", 0))
	var at := hand.find(code)
	if at != -1:
		hand.remove_at(at)

## The state dictionary the field draws. Only what this seat may see.
func field_state() -> Dictionary:
	return {
		"player": {"lp": life_points, "hand": hand.duplicate(), "zones": zones.duplicate(true), "deck": deck_count, "extra": 0},
		"rival": {"lp": rival_life_points, "hand_count": rival_hand, "zones": {}, "deck": 0, "extra": 0},
	}

func option_ids() -> Array:
	var ids: Array = []
	for option in options:
		ids.append(str(option.get("id", "")))
	return ids
