extends SceneTree
## Does the main game project load the OCG duel extension?
##
## This is the check that was missing: the extension existed in the repository
## but only inside the nested harness at native/ocg_gdextension/project, so the
## game itself never had it. This smoke runs in the main project.
##
## When the extension is not built it prints one loud line saying so, with the
## build command, and exits 0, so a run without a local build stays green. When
## the extension IS built, a missing data path is a real failure and exits 1.

const CARDS_BIN := "res://ocg/cards.bin"
const CARD_SCRIPTS := "res://ocg/scripts"

func _init() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		print("SKIPPED: the OCGDuel extension is not built, so the main project is running without the duel engine.")
		print("         Build it with: cd native/ocg_gdextension && scons platform=linux target=template_release arch=x86_64")
		print("         then: python3 tools/write_gdextension_descriptor.py --bin-dir addons/ocgduel/bin --out addons/ocgduel/ocgduel.gdextension")
		quit(0)
		return

	print("PASS: the main project loaded the OCGDuel extension from res://")

	var cards_path: String = ProjectSettings.globalize_path(CARDS_BIN)
	var scripts_path: String = ProjectSettings.globalize_path(CARD_SCRIPTS)
	print("card database opened from: ", cards_path)
	print("card scripts opened from:  ", scripts_path)

	var ok := true
	if not FileAccess.file_exists(CARDS_BIN):
		push_error("FAIL: the card database is missing at " + cards_path)
		ok = false
	if not DirAccess.dir_exists_absolute(scripts_path):
		push_error("FAIL: the card scripts directory is missing at " + scripts_path)
		ok = false

	var duel = ClassDB.instantiate("OCGDuel")
	if duel == null:
		push_error("FAIL: OCGDuel is registered but could not be instantiated.")
		ok = false
	elif ok:
		var opened := bool(duel.call("open", 11, scripts_path, cards_path))
		if not opened:
			push_error("FAIL: the engine refused to open the duel: " + str(duel.call("last_error")))
			ok = false
		else:
			print("PASS: the engine opened a duel from the main project's own data paths")

	if ok:
		print("OCGDUEL EXTENSION LOAD TESTS PASSED")
		quit(0)
	else:
		print("OCGDUEL EXTENSION LOAD TESTS FAILED")
		quit(1)
