extends GutTest
## Validates that every res:// .tscn / .tres string literal in .gd code
## points at a file that exists. Catches renamed or mistyped scene paths at
## test time instead of crashing at runtime — e.g. the 2026-07-02 dungeon
## merchant crash from pushing the nonexistent scenes/shop/shop.tscn.
##
## Literals containing a percent sign (format placeholders) are skipped —
## those are runtime-built paths validated by their own systems.

const SCAN_DIRS: Array = ["res://scenes", "res://scripts", "res://tests"]

## Paths that are intentionally nonexistent (negative-test fixtures).
const ALLOWED_MISSING: Array = [
	"res://data/encounters/this_file_does_not_exist.tres",
	]

var _path_regex: RegEx


func before_all() -> void:
	_path_regex = RegEx.new()
	_path_regex.compile("\"(res://[^\"]+\\.(?:tscn|tres))\"")


func _collect_gd_files(path: String, out: Array) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if not dir:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		var full: String = path + "/" + entry
		if dir.current_is_dir():
			_collect_gd_files(full, out)
		elif entry.ends_with(".gd"):
			out.append(full)
		entry = dir.get_next()


func test_all_resource_path_literals_exist() -> void:
	var files: Array = []
	for i in range(SCAN_DIRS.size()):
		_collect_gd_files(SCAN_DIRS[i], files)
	assert_gt(files.size(), 50, "scan should find the project's .gd files")

	var checked: int = 0
	var missing: Array = []
	for i in range(files.size()):
		var f: FileAccess = FileAccess.open(files[i], FileAccess.READ)
		if not f:
			continue
		var text: String = f.get_as_text()
		f.close()
		for m in _path_regex.search_all(text):
			var res_path: String = m.get_string(1)
			if "%" in res_path or res_path in ALLOWED_MISSING:
				continue  # format string or intentional negative-test fixture
			checked += 1
			if not ResourceLoader.exists(res_path):
				missing.append("%s -> %s" % [files[i], res_path])

	assert_gt(checked, 20, "sanity: should find resource references to check")
	assert_eq(missing.size(), 0,
		"Dangling resource references:\n" + "\n".join(PackedStringArray(missing)))
