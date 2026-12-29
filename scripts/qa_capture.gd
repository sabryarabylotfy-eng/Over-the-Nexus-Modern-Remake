extends RefCounted
## Screenshots for QA runs of an exported build. Only used when the QA
## environment variable is set; nothing in normal play calls this.

const DIRECTORY := "user://qa"

static func shot(node: Node, name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	var image := node.get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [ProjectSettings.globalize_path(DIRECTORY), name]
	image.save_png(path)
	print("QA_SHOT " + path)
