extends SceneTree
## Everything lying in the project: scripts parse, paths lead somewhere, and
## each sound is used, heard, not broken and not a copy of another one.
## How pleasant a sound is only a person can tell.
const LOUD := -5.
const FAINT := -45.
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)

func files(at: String, ends: String) -> Array:
	var all := []
	for d in DirAccess.get_directories_at(at):
		if not d.begins_with("."): all.append_array(files(at.path_join(d),ends))
	for f in DirAccess.get_files_at(at):
		if f.ends_with(ends): all.append(at.path_join(f))
	return all

func db(v: float) -> float:
	return linear_to_db(maxf(v,1e-6))

func run():
	var scripts := files("res://",".gd")
	var code := ""
	var path := RegEx.create_from_string("\"(res://[^\"%*]+\\.[a-z0-9]+)\"")
	var asked := 0
	for f: String in scripts:
		var s: GDScript = load(f)
		if s==null or not s.can_instantiate(): check(false,"%s does not parse" % f)
		code += FileAccess.get_file_as_string(f)
	for f: String in files("res://",".tscn")+files("res://",".tres")+["res://project.godot"]: code += FileAccess.get_file_as_string(f)
	for m in path.search_all(code):
		asked += 1
		if not ResourceLoader.exists(m.get_string(1)) and not FileAccess.file_exists(m.get_string(1)): check(false,"nothing at "+m.get_string(1))
	check(scripts.size()>40 and asked>100,"%d scripts parse, %d paths lead somewhere" % [scripts.size(),asked])
	var known := {}
	var sounds := files("res://",".wav")
	for f: String in sounds:
		var title := f.get_file().get_basename()
		# The imported one is compressed, its numbers mean nothing here.
		var s := AudioStreamWAV.load_from_file(f,{"compress/mode":0})
		if s==null or s.format!=AudioStreamWAV.FORMAT_16_BITS:
			check(false,title+" is not a 16 bit sound")
			continue
		# step1.wav is asked for as step%d.wav.
		if not code.contains("/"+title+".wav") and not RegEx.create_from_string("\\b"+title.rstrip("0123456789")+"\\b").search(code): check(false,"nobody plays "+title)
		# Asked once: every look at s.data copies all of it.
		var data := s.data
		var wide := 4 if s.stereo else 2
		var key := hash(data)
		if known.has(key): check(false,"%s is a copy of %s" % [title,known[key]])
		known[key] = title
		var n := data.size()/wide
		var top := 0.
		var sum := 0.
		var mean := 0.
		var flat := 0
		var worst := 0
		for i in n:
			var v := data.decode_s16(i*wide)/32768.
			top = maxf(top,absf(v))
			sum += v*v
			mean += v
			flat = flat+1 if absf(v)>.999 else 0
			worst = maxi(worst,flat)
		var power := db(sqrt(sum/n))
		print("%-12s %5.2f s   peak %5.1f   loudness %5.1f dB" % [title,s.get_length(),db(top),power])
		if power<FAINT: check(false,title+" can hardly be heard")
		if power>LOUD: check(false,title+" is far too loud")
		if worst>3: check(false,title+" is clipped")
		if absf(mean/n)>.02: check(false,title+" is off its middle, it will click")
		# A sound that begins or ends in the middle of a wave clicks as well.
		var seam := absf(data.decode_s16(0)-data.decode_s16((n-1)*wide))/32768.
		if seam>.12: check(false,"%s clicks between the end and the start, %.2f" % [title,seam])
	check(sounds.size()>20,"%d sounds" % sounds.size())
	if not failed: print("PASS ASSETS")
	quit(1 if failed else 0)
