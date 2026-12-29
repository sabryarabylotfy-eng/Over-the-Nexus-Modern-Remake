extends Node
## The board draws a face only where the duel said there is one.
##
## A set card is a back on the table, for its owner as much as for the rival: the
## board shows the table, and the identity the seat is allowed to know lives in
## the data, not in the picture. A face-up card is a face. This pins both, in
## both seats' rows, so the rule cannot drift into whatever the last render did.

const BoardView = preload("res://scripts/duel_board_view.gd")

var failures := 0

func _ready() -> void:
	await _run()
	get_tree().quit(0 if failures == 0 else 1)

func _expect(condition: bool, what: String) -> void:
	if condition:
		print("PASS: " + what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _backs_in(row_box: Node) -> int:
	var count := 0
	for slot in row_box.get_children():
		for child in slot.get_children():
			for label in child.get_children():
				if label is Label and String(label.text) == "CARD\nBACK":
					count += 1
	return count

func _faces_in(row_box: Node) -> int:
	var count := 0
	for slot in row_box.get_children():
		for child in slot.get_children():
			for label in child.get_children():
				if label is Label and String(label.text) != "CARD\nBACK" and String(label.text) != "FACE\nDOWN":
					count += 1
	return count

func _run() -> void:
	await get_tree().process_frame
	var view := BoardView.new()
	add_child(view)
	await get_tree().process_frame
	view.configure("", {"46986414": "Dark Magician", "55144522": "Pot of Greed"})
	var state := {
		"lp": [7000, 6500],
		"hand": [46986414],
		"hand_counts": [1, 2],
		"mzones": [
			[{"code": 46986414, "up": true}, {}, {}, {}, {}],
			[{"code": 55144522, "up": true}, {}, {}, {}, {}],
		],
		"szones": [
			[{"code": 55144522, "up": false}, {}, {}, {}, {}],
			[{"code": 46986414, "up": false}, {}, {}, {}, {}],
		],
		"graves": [1, 0],
		"deck": [33, 34],
		"turn_player": 0,
		"phase": "MAIN 1",
		"message": "",
	}
	view.refresh(state)
	await get_tree().process_frame
	var you_monsters: Node = view.get("_you_zones")[0][0].get_parent()
	var you_spells: Node = view.get("_you_zones")[1][0].get_parent()
	var opp_monsters: Node = view.get("_opp_zones")[0][0].get_parent()
	var opp_spells: Node = view.get("_opp_zones")[1][0].get_parent()
	_expect(_faces_in(you_monsters) == 1, "his face-up monster is drawn as a face")
	_expect(_backs_in(you_spells) == 1, "his own set card is drawn as a back")
	_expect(_faces_in(opp_monsters) == 1, "the rival's face-up monster is drawn as a face")
	_expect(_backs_in(opp_spells) == 1, "the rival's set card is drawn as a back")
	# His hand is his: it never draws a back for a card he holds.
	var hand: Node = view.get("_hand_row")
	var hand_backs := 0
	for child in hand.get_children():
		for label in child.get_children():
			if label is Label and (String(label.text) == "CARD\nBACK" or String(label.text) == "FACE\nDOWN"):
				hand_backs += 1
	_expect(hand_backs == 0, "his hand draws no card backs")
	if failures == 0:
		print("BOARD VIEW TESTS PASSED")
	else:
		push_error("BOARD VIEW TESTS FAILED: %d" % failures)
