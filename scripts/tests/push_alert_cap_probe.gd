extends SceneTree
## Regression: v0.2 shipped with a deferred-free trap in
## HUD.push_alert — `while _alert_box.get_child_count() > 3:
## _alert_box.get_child(0).queue_free()`. queue_free is deferred so
## the child stays in the tree until end-of-frame and child_count
## never drops within the call. The loop spun forever, allocating
## into the deferred-free queue (RSS grew unbounded, main thread at
## 100% CPU). Fix: remove_child first, then queue_free.
##
## This probe locks that fix in two ways:
##  1. Source-text check — hud.gd no longer contains the trap shape.
##  2. Behavioural check — the corrected pattern caps a VBoxContainer
##     at 3 children within a single function call.

const HUD_DIR := "res://scripts/ui"

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect_hud_sources_have_no_deferred_free_trap()
	_expect_cap_pattern_terminates_synchronously()
	_finish()


func _expect_hud_sources_have_no_deferred_free_trap() -> void:
	var dir: DirAccess = DirAccess.open(HUD_DIR)
	_expect(dir != null, "%s opens for listing" % HUD_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".gd"):
			var path: String = "%s/%s" % [HUD_DIR, name]
			_scan_source_for_trap(path)
		name = dir.get_next()
	dir.list_dir_end()


func _scan_source_for_trap(path: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		_expect(false, "%s opens for reading" % path)
		return
	var src: String = f.get_as_text()
	f.close()
	# The bug pattern: a while-loop on get_child_count followed by
	# queue_free, with no remove_child between them. Scan line-by-
	# line so we don't false-positive on the fixed remove_child +
	# queue_free pair.
	var lines: PackedStringArray = src.split("\n")
	var trap_found: bool = false
	var trap_line: int = -1
	for i in range(lines.size()):
		var line: String = lines[i]
		if not line.contains("while") or not line.contains("get_child_count"):
			continue
		var window: String = ""
		for j in range(i + 1, mini(i + 5, lines.size())):
			window += lines[j] + "\n"
		var has_remove_child: bool = window.contains("remove_child")
		var has_queue_free: bool = window.contains("queue_free")
		if has_queue_free and not has_remove_child:
			trap_found = true
			trap_line = i + 1
			break
	_expect(not trap_found,
		"%s does not contain the deferred-free trap" % path +
		(" (line %d)" % trap_line if trap_found else ""))


func _expect_cap_pattern_terminates_synchronously() -> void:
	# Re-implements the corrected cap logic. Asserts that 50 child
	# nodes get capped to 3 within a single function call — i.e. the
	# loop terminates instead of spinning on a stale get_child_count.
	var box := VBoxContainer.new()
	root.add_child(box)
	for i in range(50):
		var p := Panel.new()
		box.add_child(p)
		while box.get_child_count() > 3:
			var old: Node = box.get_child(0)
			box.remove_child(old)
			old.queue_free()
	_expect(box.get_child_count() == 3,
		"cap pattern terminates with exactly 3 children (got %d)" % box.get_child_count())
	root.remove_child(box)
	box.queue_free()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] push alert cap probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
