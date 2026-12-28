class_name Speech
extends RefCounted
## Lines that people say, from the text file. Several lines of one kind end in _1, _2 and so on.
## People always speak Spanish. In English there are subtitles.

static var _last := {}


## All the keys of a kind of line.
static func keys(kind: String) -> Array[String]:
	var out: Array[String] = []
	while true:
		var key := "%s_%d" % [kind, out.size() + 1]
		if spanish(key) == key:
			return out
		out.append(key)
	return out


## One line, not the same twice in a row. An empty text when there is none.
static func pick(kind: String) -> String:
	var all := keys(kind)
	if all.size() > 1:
		all.erase(_last.get(kind, ""))
	if all.is_empty():
		return ""
	_last[kind] = all[randi() % all.size()]
	return _last[kind]


static func spanish(key: String) -> String:
	return _in("es", key)


static func subtitle(key: String) -> String:
	return _in("en", key) if TranslationServer.get_locale().begins_with("en") else ""


static func _in(language: String, key: String) -> String:
	var texts := TranslationServer.get_translation_object(language)
	var found := str(texts.get_message(key)) if texts != null else ""
	return found if not found.is_empty() else key
