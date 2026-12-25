extends RefCounted
# The walks on disk (#79, D-015, Experiment). One file per walk, all in the same format:
#   user://save.json           the session: the walk nobody has decided about yet, or a walk in free mode
#   user://journeys/<id>.json  a journey: a session the player kept. Keeping moves the file, it never copies it
# The profile (the photos and their notes in user://photos) is apart from both: nothing here touches it.
# Format 2: {v, id, free, area, player, state, weather, photo, car}; car (car.gd where()) may be missing. Files from before build 22 have no v, id, free or weather and load as an
# ordinary session; they are rewritten as 2 only when that walk is saved. A file from a newer version is refused and left alone.

const V := 2
const MAX := 65536
const UNREADABLE := "Den sparade promenaden går inte att läsa"
const NEWER := "Promenaden är sparad i en nyare version av spelet"
const NO_PLACE := "Platsen finns inte i den här versionen av spelet"
static var session := "user://save.json"  # variables so the tests keep off the player's own
static var dir := "user://journeys"


static func new_id() -> String:  # when it began, and four random digits so that two in one second differ
	return "%s-%04x" % [Time.get_datetime_string_from_system().replace(":", "-"), randi() & 0xffff]


static func write(path: String, d: Dictionary) -> bool:  # written beside the old file, read back and only then put in its place: a failure leaves the old one as it was
	var text := JSON.stringify(d)
	var part := path + ".part"  # never read as a save
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null: return false
	f.store_string(text)
	f.close()
	# shortcut: on Windows Godot's rename removes the old file first, so a crash in that instant leaves only the .part; keep a second copy if it ever happens
	if FileAccess.get_file_as_string(part) == text and DirAccess.rename_absolute(part, path) == OK: return true
	DirAccess.remove_absolute(part)
	return false


static func read(path: String) -> Dictionary:  # err: why it cannot be walked, "" when it can
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX: return {err = UNREADABLE}
	var json := JSON.new()  # parse_string would print an error for a damaged file
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary: return {err = UNREADABLE}
	var d: Dictionary = json.data
	var v = d.get("v", 1.0)
	if not d.has("area"): d.area = "moheda"  # saves from before there was more than one place
	d.err = UNREADABLE if not v is float or not d.area is String else NEWER if v > V else NO_PLACE if not Areas.ALL.has(d.area) else ""
	return d


static func list() -> PackedStringArray:  # the journeys, last walked first
	var a := []
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		if f.ends_with(".json"): a.append([FileAccess.get_modified_time(dir + "/" + f), dir + "/" + f])
	a.sort()
	a.reverse()
	return PackedStringArray(a.map(func(x: Array) -> String: return x[1]))


static func latest() -> String:  # the walk Fortsätt opens: whichever was saved last
	var js := list()
	if js.is_empty() or (FileAccess.file_exists(session) and FileAccess.get_modified_time(session) >= FileAccess.get_modified_time(js[0])): return session
	return js[0]


static func keep() -> String:  # the session becomes a journey, as it stands on disk (an old or damaged one too); its new path, or "" and nothing has changed
	var id = read(session).get("id")
	if not id is String or not id.is_valid_filename() or FileAccess.file_exists("%s/%s.json" % [dir, id]): id = new_id()
	var path := "%s/%s.json" % [dir, id]
	DirAccess.make_dir_recursive_absolute(dir)
	return path if DirAccess.rename_absolute(session, path) == OK else ""


static func make_way() -> bool:  # before a new walk takes the session's place: one never decided about is kept rather than lost
	if not FileAccess.file_exists(session): return true
	var free = read(session).get("free")
	return (free is bool and free) or keep() != ""


static func counts(rec: Dictionary) -> bool:  # may a photo's note earn journal or awards (neither exists yet)? Not in free mode, and not from before build 22, when anyone could change time and weather
	return rec.get("walk") is String and rec.walk != "" and rec.get("free") is bool and not rec.free
