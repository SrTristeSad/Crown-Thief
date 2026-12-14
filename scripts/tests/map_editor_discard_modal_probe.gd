extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var source: String = _read_source("res://scripts/editor/map_editor.gd")
	_expect(not source.is_empty(), "Map editor source opens")
	_expect(source.contains("signal discard_dialog_answered"), "Map editor exposes discard modal answer signal")
	_expect(source.count("await _confirm_discard()") >= 3, "dirty New/Open/Back paths await the discard modal")
	_expect(source.contains("_show_discard_modal"), "Map editor builds a discard modal overlay")
	_expect(source.contains("DiscardChangesModal"), "discard modal has a stable node name")
	_expect(source.contains("mouse_filter = Control.MOUSE_FILTER_STOP"), "discard modal blocks editor clicks behind it")
	_expect(source.contains("Keep Editing"), "discard modal offers a safe cancel action")
	_expect(source.contains("Discard Changes"), "discard modal has an explicit destructive action")
	_expect(source.contains("grab_focus"), "discard modal defaults focus to the safe action")
	_expect(not source.contains("future polish pass"), "discard confirmation is no longer deferred polish")
	_expect(not source.contains("push_warning(\"Discarding unsaved map changes.\""), "discard no longer silently accepts through warning")
	_finish()


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] map editor discard modal probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
