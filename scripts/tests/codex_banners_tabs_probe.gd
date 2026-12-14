extends SceneTree

var _failures: PackedStringArray = []

const CODEX_TABS: Array[String] = [
	"overview",
	"history",
	"units",
	"heroes",
	"diplomacy",
	"capital",
	"music",
]

const BANNERS_TABS: Array[String] = [
	"lore",
	"units",
	"structures",
	"tactics",
	"history",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var codex_source: String = _read_source("res://scripts/scenes/codex_screen.gd")
	var banners_source: String = _read_source("res://scripts/scenes/banners_screen.gd")
	_expect(not codex_source.is_empty(), "Codex source opens")
	_expect(not banners_source.is_empty(), "Banners source opens")

	_expect(codex_source.contains("FactionLoreCatalogScript"), "Codex consumes centralized faction lore")
	_expect(banners_source.contains("FactionLoreCatalogScript"), "Banners consumes centralized faction lore")
	_expect(not codex_source.contains("later codex " + "pass"), "Codex has no authored-tab placeholder copy")
	_expect(not banners_source.contains("later " + "pass"), "Banners has no disabled-tab placeholder copy")
	_expect(not codex_source.contains("topic.disabled = true"), "Codex topic bookmarks are selectable")
	_expect(codex_source.contains("_select_topic"), "Codex implements topic selection")
	_expect(codex_source.contains("topic_rows"), "Codex topic detail reads centralized topic rows")
	_expect(not banners_source.contains("disabled = not active"), "Banners tabs are selectable")

	for tab: String in CODEX_TABS:
		_expect(codex_source.contains("_populate_%s_tab" % tab),
			"Codex implements %s tab population" % tab.capitalize())
	for tab: String in BANNERS_TABS:
		_expect(banners_source.contains("_build_banners_%s_tab" % tab),
			"Banners implements %s tab body" % tab.capitalize())

	_finish()


func _read_source(path: String) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text: String = f.get_as_text()
	f.close()
	return text


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] codex banners tabs probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
