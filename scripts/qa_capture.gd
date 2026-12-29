extends RefCounted
## Screenshots for QA runs of an exported build. Only used when the QA
## environment variable is set; nothing in normal play calls this.
##
## This is a QA-harness helper, not a general one. It needs a real renderer:
## under `--headless` there is no renderer, `RenderingServer.frame_post_draw`
## never fires, and awaiting it parks the caller until the run is killed by its
## timeout. That is not a capture that went missing, it is a blackout, and it
## has already cost two runs. So nothing outside the QA harness may call this and
## expect it to work in a headless build, and `shot()` asks `can_capture()`
## before it awaits anything.

const DIRECTORY := "user://qa"

static func can_capture() -> bool:
	return DisplayServer.get_name() != "headless"

## The reason a shot will be skipped, or "" when a real renderer is present.
## Callers put this in their result line, so a frame-less run reads as a skip
## instead of as a picture somebody lost.
static func skip_reason() -> String:
	if can_capture():
		return ""
	return "skipped: headless"

## Returns "" when a PNG was written, or the skip reason when it was not.
static func shot(node: Node, name: String) -> String:
	var reason := skip_reason()
	if reason != "":
		print("QA_SHOT_SKIPPED %s (%s)" % [name, reason])
		return reason
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	var image := node.get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [ProjectSettings.globalize_path(DIRECTORY), name]
	image.save_png(path)
	print("QA_SHOT " + path)
	return ""
