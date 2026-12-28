class_name BuildInfo
extends RefCounted
## Reads the build stamp written by tools/build/export_android.sh.
## In the editor there is no stamp, so it reports a local build.

const STAMP_PATH := "res://data/build/build_info.json"


static func read() -> Dictionary:
	var info := {
		"version": str(ProjectSettings.get_setting("application/config/version")),
		"code": 0,
		"commit": "local",
		"date": "",
		# A build for testing has a few more buttons. The one for the store has not.
		"test": true,
	}
	if not FileAccess.file_exists(STAMP_PATH):
		return info
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAMP_PATH))
	if parsed is Dictionary:
		info.merge(parsed, true)
	return info


static func is_test() -> bool:
	return bool(read().test)


static func label() -> String:
	var info := read()
	return ("%s (%d) %s %s" % [info.version, int(info.code), info.commit, info.date]).strip_edges()
