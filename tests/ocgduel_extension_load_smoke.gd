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
const DESCRIPTOR := "res://addons/ocgduel/ocgduel.gdextension"
## The built library, whichever platform this checkout was built for. The
## descriptor generator already emits windows/macos entries when those binaries
## exist, so a Windows or macOS build must not be reported as missing.
const LIBRARY_CANDIDATES := [
	"res://addons/ocgduel/bin/libocgduel.so",
	"res://addons/ocgduel/bin/libocgduel.dll",
	"res://addons/ocgduel/bin/libocgduel.dylib",
]

func _library_present() -> bool:
	for path in LIBRARY_CANDIDATES:
		if FileAccess.file_exists(path):
			return true
	return false

func _init() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		print("SKIPPED: the OCGDuel extension is not built, so the main project is running without the duel engine.")
		print("         Build it with: cd native/ocg_gdextension && scons platform=linux target=template_release arch=x86_64")
		print("         then: python3 tools/write_gdextension_descriptor.py --bin-dir addons/ocgduel/bin --out addons/ocgduel/ocgduel.gdextension")
		quit(0)
		return

	# The class existing is not proof that it came from this project: another
	# extension on the machine could register the same name. Require the
	# descriptor and the library that this project ships before claiming it.
	var from_this_project := FileAccess.file_exists(DESCRIPTOR) and _library_present()
	if not from_this_project:
		push_error("FAIL: OCGDuel is registered but this project's descriptor or library is missing, so the class did not come from res://addons/ocgduel.")
		print("OCGDUEL EXTENSION LOAD TESTS FAILED")
		quit(1)
		return
	print("PASS: the main project loaded the OCGDuel extension from res://addons/ocgduel")

	var ok := true
	var cards_path: String = ProjectSettings.globalize_path(CARDS_BIN)
	var scripts_path: String = ProjectSettings.globalize_path(CARD_SCRIPTS)

	# Validate first, print second: a failing run must not print a path it has
	# not yet shown to exist.
	if not FileAccess.file_exists(CARDS_BIN):
		push_error("FAIL: the card database is missing at " + cards_path)
		ok = false
	if not DirAccess.dir_exists_absolute(scripts_path):
		push_error("FAIL: the card scripts directory is missing at " + scripts_path)
		ok = false

	if ok:
		print("card database opened from: ", cards_path)
		print("card scripts opened from:  ", scripts_path)

	var duel = ClassDB.instantiate("OCGDuel")
	if duel == null:
		push_error("FAIL: OCGDuel is registered but could not be instantiated.")
		ok = false
	elif ok:
		var opened := bool(duel.call("open", 11, scripts_path, cards_path))
		if not opened:
			push_error("FAIL: the engine refused to open the duel: " + str(duel.call("last_error")))
			ok = false
		elif not bool(duel.call("seat_open", 11)):
			push_error("FAIL: the engine opened, but its native seat host could not be opened: " + str(duel.call("last_error")))
			ok = false
		else:
			var seat0_token := int(duel.call("seat_token", 0))
			var seat1_token := int(duel.call("seat_token", 1))
			if seat0_token == 0 or seat1_token == 0 or seat0_token == seat1_token:
				push_error("FAIL: the native seat host did not issue two distinct seat tokens.")
				ok = false
			else:
				print("PASS: the main project opened the OCG engine and its native two-seat host")

	if ok:
		print("OCGDUEL EXTENSION LOAD TESTS PASSED")
		quit(0)
	else:
		print("OCGDUEL EXTENSION LOAD TESTS FAILED")
		quit(1)
