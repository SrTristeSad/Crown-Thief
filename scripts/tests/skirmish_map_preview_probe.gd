extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ScreenScript: GDScript = load("res://scripts/scenes/skirmish_setup.gd")
	_expect(ScreenScript != null, "Skirmish setup script loads")
	if ScreenScript == null:
		_finish()
		return
	var screen: Control = ScreenScript.new()
	root.add_child(screen)

	var preview: TextureRect = _find_node(screen, "MapPreviewTexture") as TextureRect
	_expect(preview != null, "Skirmish setup renders a named map preview TextureRect")
	if preview != null:
		_expect(preview.texture != null, "map preview TextureRect uses a loaded catalog texture")
		_expect(preview.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED,
			"map preview preserves cover aspect")
	var caption: Label = _find_node(screen, "MapPreviewCaption") as Label
	_expect(caption != null, "Skirmish setup renders a named map preview caption")
	if caption != null:
		_expect(caption.tooltip_text.contains("res://"), "map preview caption records source asset path")

	var source_file: FileAccess = FileAccess.open("res://scripts/scenes/skirmish_setup.gd", FileAccess.READ)
	_expect(source_file != null, "Skirmish setup source opens")
	if source_file != null:
		var source: String = source_file.get_as_text()
		source_file.close()
		_expect(source.contains("preview_asset"), "Skirmish setup reads MapCatalog preview_asset")
		_expect(not source.contains("Big preview " + "placeholder"), "Skirmish setup no longer uses preview stand-in copy")
		_expect(not source.contains(".tres"), "Skirmish setup preview copy does not claim a .tres render")

	root.remove_child(screen)
	screen.queue_free()
	_finish()


func _find_node(root_node: Node, node_name: String) -> Node:
	if root_node.name == node_name:
		return root_node
	for child in root_node.get_children():
		var found: Node = _find_node(child, node_name)
		if found != null:
			return found
	return null


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] skirmish map preview probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
