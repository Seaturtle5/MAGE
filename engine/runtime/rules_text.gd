class_name RulesText
extends RefCounted
## The game's own words from a rules definition (one of its type per game, the
## first loaded): a text field, or one line of a field of `key: text` lines
## (`0: You ready your [item.name].`). Without the definition or the field the
## engine's plain line is used, so a game without the rules still reads.


## The rules definition of a type in use, or "".
static func rules_id(game, type: String) -> String:
	var defs: Dictionary = game.content.all_of(type)
	return "" if defs.is_empty() else str(defs.keys()[0])


## A text field of the rules, unrendered (markup and all), or `fallback`.
static func raw(game, type: String, field: String, fallback: String) -> String:
	var id := rules_id(game, type)
	return fallback if id == "" else game.content.typed_value(type, id, field, fallback)


## The line `key: text` of a rules field, unrendered, or `fallback` when there is none.
static func line(game, type: String, field: String, key: String, fallback: String) -> String:
	var id := rules_id(game, type)
	var d: FscParser.Definition = game.content.get_def(type, id) if id != "" else null
	if d == null or not d.fields.has(field):
		return fallback
	for l: FscParser.Line in d.fields[field].children:
		var parts := l.text.split(":", true, 1)
		if not l.is_blank() and parts.size() == 2 and parts[0].strip_edges() == key:
			return parts[1].strip_edges()
	return fallback


## A text rendered as plain words ("" stays ""; a broken text falls back to `fallback`).
static func plain(game, template: String, fallback: String = "") -> String:
	if template.strip_edges() == "":
		return ""
	var t := TextTemplate.compile(template)
	if t.has("error"):
		t = TextTemplate.compile(fallback)
	return "" if t.has("error") else TextTemplate.plain(game.render(t))


## Says a text as a paragraph (nothing for an empty text).
static func say(game, template: String, quiet: bool = false) -> void:
	if quiet or template.strip_edges() == "":
		return
	var t := TextTemplate.compile(template)
	if not t.has("error"):
		game.emit({"type": "paragraph", "spans": game.render(t)})


## Validation: a second definition is ignored; text fields and the lines of
## `key: text` fields must be valid text, keys whole numbers.
static func check(v, type: String, texts: Array, lines: Array) -> void:
	var defs: Dictionary = v.db.all_of(type)
	for id in defs.keys().slice(1):
		var d: FscParser.Definition = v.db.get_def(type, id)
		v._path = d.path
		v._warn(d.line, "Only one %s is used (%s); this one is ignored." % [type, defs.keys()[0]])
	for id in defs:
		var d: FscParser.Definition = v.db.get_def(type, id)
		v._path = d.path
		for name: String in texts:
			if d.fields.has(name):
				v._check_text_field(d.fields[name].value, d.fields[name].line, "%s:%s" % [type, id])
		for name: String in lines:
			if not d.fields.has(name):
				continue
			for l: FscParser.Line in d.fields[name].children:
				if l.is_blank():
					continue
				var parts := l.text.split(":", true, 1)
				if parts.size() != 2 or not parts[0].strip_edges().is_valid_int():
					v._err(l.number, "A line of '%s' is written 'number: text', such as '0: some text'." % name)
				else:
					v._check_text_field(parts[1].strip_edges(), l.number, "%s:%s" % [type, id])
