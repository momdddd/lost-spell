extends SceneTree
## Every check with one command, on Windows too:
##   godot --headless --path game --script ../tests/all.gd
## After -- names of tests can follow, then only those run. Each test gets
## its own user data, so settings and the diary of the player stay as they are.
## The tests talk over each other on the screen, the list at the end is the answer.
## Needs free UDP ports 24731 and 24732: close the game first.
const ALONE := ["assets","round","variety","night","hunt","spells","kettle","voice","journal","shriekers","thief","maps","hamlet","options","forest","gait","trail","primer","wild","hugger","courtier","pact","porter","toad","bestiary","beasts","slicks","mana","day","recipes","marvels","check","omens","title","wizards","chronicle","feel","finale","gestures","pad","english","happenings 0","happenings 1","happenings 2","errand 0","errand 1","errand 2"]
## One after another, they share the ports.
const NET := ["loopback","rooms","pair","pair reverse","pair voice","pair ghost","pair gesture","pair bow","pair lug","pair odd","pair day","pair hug","pair mire","pair hamlet","party 4","storm 4"]
const TOGETHER := 4
const LIMIT := 240000
var home := ProjectSettings.globalize_path("res://").path_join("../tests").simplify_path()
var place := OS.get_cache_dir().path_join("lost-spell-tests")
var bad: Array[String] = []
var done := 0
var report: Array[String] = []

func _initialize(): call_deferred("run")

## Only ever called for folders this script made in the cache.
func _clear(at: String) -> void:
	if not at.begins_with(place+"/") or not DirAccess.dir_exists_absolute(at): return
	for d in DirAccess.get_directories_at(at): _clear(at.path_join(d))
	for f in DirAccess.get_files_at(at): DirAccess.remove_absolute(at.path_join(f))
	DirAccess.remove_absolute(at)

func start(title: String, extra := "", more := []) -> Dictionary:
	var words := title.split(" ")
	var id := (title+extra+(str(more[-1]) if extra=="guest" and more else "")).replace(" ","_")
	var room := place.path_join(id)
	# A diary left by the last run would change the answer.
	_clear(room)
	DirAccess.make_dir_recursive_absolute(room)
	# Where Windows, Linux and macOS keep user data.
	for key in ["APPDATA","XDG_DATA_HOME","HOME"]:
		if key=="HOME" and OS.get_name()!="macOS": continue
		OS.set_environment(key,room)
	var log := room.path_join("log.txt")
	var args := ["--headless","--path",ProjectSettings.globalize_path("res://"),"--log-file",log,"--script",home.path_join(words[0]+".gd")]
	if words[0]!="check" and words[0] not in ["loopback","pair","party","storm"]: args.append_array(["--fixed-fps","60"])
	if words[0]=="check": args.append_array(["--quit-after","50"])
	var tail := Array(words.slice(1))
	if extra: tail.push_front(extra)
	tail.append_array(more)
	if not tail.is_empty(): args.append_array(["--"]+tail)
	return {"title":title+(" "+extra if extra else ""),"pid":OS.create_process(OS.get_executable_path(),args),"log":log,"since":Time.get_ticks_msec()}

## True when it is over. Prints the verdict and what went wrong.
func over(job: Dictionary) -> bool:
	var late: bool = Time.get_ticks_msec()-job.since>LIMIT
	if job.pid>0 and OS.is_process_running(job.pid):
		if not late: return false
		OS.kill(job.pid)
	done += 1
	var text := FileAccess.get_file_as_string(job.log)
	var errors := []
	for line in text.split("\n"):
		if line.contains("SCRIPT ERROR") or line.contains("FAIL") or line.contains("Parse Error"): errors.append(line.left(200))
	var well: bool = job.pid>0 and not late and errors.is_empty() and RegEx.create_from_string("(?m)^PASS").search(text)!=null and OS.get_process_exit_code(job.pid)==0
	report.append("%s  %-18s %3d s" % ["OK  " if well else "FAIL",job.title,(Time.get_ticks_msec()-job.since)/1000])
	if not well:
		bad.append(job.title)
		for line in errors.slice(0,6): report.append("      "+line)
		report.append("      "+job.log)
	return true

func finish(jobs: Array) -> void:
	while not jobs.is_empty():
		jobs = jobs.filter(func(j): return not over(j))
		OS.delay_msec(100)

func run():
	var wanted := OS.get_cmdline_user_args()
	var mine := func(t: String): return wanted.is_empty() or t.get_slice(" ",0) in wanted or (t if " " in t else t+" plain").replace(" ","_") in wanted
	var queue: Array = ALONE.filter(mine)
	var jobs := []
	while not queue.is_empty() or not jobs.is_empty():
		while jobs.size()<TOGETHER and not queue.is_empty(): jobs.append(start(queue.pop_front()))
		jobs = jobs.filter(func(j): return not over(j))
		OS.delay_msec(100)
	for title: String in NET.filter(mine):
		if title.begins_with("pair"):
			var host := start(title,"host")
			for i in 150:
				if FileAccess.get_file_as_string(host.log).contains("READY"): break
				OS.delay_msec(100)
			finish([host,start(title,"guest")])
		elif title.begins_with("party") or title.begins_with("storm"):
			# Four copies of the game in one room.
			var shared := place.path_join("storm_answers")
			var rest := []
			if title.begins_with("storm"):
				_clear(shared)
				DirAccess.make_dir_recursive_absolute(shared)
				rest = ["30",shared,str(randi()%1000)]
			var jobs_here := [start(title,"host",rest)]
			for i in 150:
				if FileAccess.get_file_as_string(jobs_here[0].log).contains("READY"): break
				OS.delay_msec(100)
			for k in range(1,int(title.get_slice(" ",1))): jobs_here.append(start(title,"guest",rest+[str(k)]))
			finish(jobs_here)
		else: finish([start(title)])
	print("\n\n","\n".join(report),"\n")
	if done==0: print("No such test")
	elif bad.is_empty(): print("PASS ALL, %d checks" % done)
	else: print("FAILED: ",", ".join(bad))
	quit(0 if done and bad.is_empty() else 1)
