extends Node3D
const Woods := preload("res://world/woods.gd")
const STEPS := [
	preload("res://sound/step0.wav"),preload("res://sound/step1.wav"),
	preload("res://sound/step2.wav"),preload("res://sound/step3.wav")
]
const SPLASH := [preload("res://sound/splash0.wav"),preload("res://sound/splash1.wav")]
const MIX_FILE := "user://audio.cfg"
var levels := {"Forest":80, "Footsteps":75, "Magic":80, "Creatures":80, "Interface":70, "Music":60}
## Heard the same everywhere: they answer the player, they are not in a place.
## Each has one meaning, with its own loudness.
const ANSWERS := {
	"pluck":[preload("res://sound/pluck.wav"),-18.],"drop":[preload("res://sound/drop.wav"),-14.],
	"brewed":[preload("res://sound/brewed.wav"),-13.],"muffled":[preload("res://sound/muffled.wav"),-14.],
	"portal":[preload("res://sound/portal.wav"),-15.],"dusk":[preload("res://sound/dusk.wav"),-14.],
	"cast":[preload("res://sound/cast.wav"),-16.],"misfire":[preload("res://sound/misfire.wav"),-20.],
	"spit":[preload("res://sound/spit.wav"),-10.],
	"tick":[preload("res://sound/tick.wav"),-22.],
}
var answers := {}
var enabled := true
## Set by the round controller: the next step lands in water.
var wading := false
var _dirty := false
var steps := AudioStreamPlayer.new()
var landing := AudioStreamPlayer.new()
var spark := AudioStreamPlayer.new()
var safe := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var fire: AudioStreamPlayer3D
var frost: AudioStreamPlayer3D
var bell: AudioStreamPlayer3D
var crack: AudioStreamPlayer3D
var step_index := 0
var countdown := 5.0
var reply := -1.0
var listen := true

func _ready() -> void:
	_load_mix()
	for player in [steps,landing,spark,safe]:
		add_child(player)
	steps.bus = &"Footsteps"
	landing.bus = &"Footsteps"
	landing.stream = preload("res://sound/land.wav")
	spark.bus = &"Magic"
	spark.stream = preload("res://sound/spark.wav")
	spark.volume_db = -10.5
	safe.bus = &"Magic"
	safe.stream = preload("res://sound/return.wav")
	safe.process_mode = Node.PROCESS_MODE_ALWAYS
	safe.volume_db = -10.5
	for key in ANSWERS:
		var p := AudioStreamPlayer.new()
		p.stream = ANSWERS[key][0]
		p.volume_db = ANSWERS[key][1]
		p.bus = &"Magic"
		# The last one is heard with the menu already over the forest.
		if key=="dusk": p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		answers[key] = p
	add_child(wind)
	wind.stream = _loop(preload("res://sound/wind.wav"))
	wind.bus = &"Forest"
	wind.volume_db = -22.5
	wind.play()
	fire = _source(_loop(preload("res://sound/fire.wav")),Woods.FIRE+Vector3.UP*0.72,3.5,15)
	fire.volume_db = -10.0
	fire.max_db = -11.0
	fire.play()
	bell = _source(preload("res://sound/bell.wav"),Woods.BELL+Vector3.UP*1.8,8.0,47.0)
	bell.bus = &"Magic"
	frost = _source(ANSWERS.cast[0],Vector3.ZERO,8.,36.,&"Magic")
	frost.pitch_scale = 1.35
	frost.volume_db = -5.
	crack = _source(preload("res://sound/branch.wav"),Woods.BELL+Vector3(3.4,0.7,-2.0),5,25)
	crack.volume_db = -6.0

## The bell hangs elsewhere on another map.
func settle() -> void:
	bell.position = Woods.BELL+Vector3.UP*1.8
	crack.position = Woods.BELL+Vector3(3.4,0.7,-2.0)

func _load_mix() -> void:
	var config := ConfigFile.new()
	if config.load(MIX_FILE)==OK:
		var on = config.get_value("audio","enabled",true)
		if on is bool: enabled = on
		for group in levels:
			# A broken file must not leave anybody deaf or deafened.
			var value = config.get_value("audio",group,levels[group])
			if (value is int or value is float) and is_finite(value): levels[group] = clampi(int(value),0,100)
	AudioServer.set_bus_mute(0,not enabled)
	for group in levels:
		_apply_level(group)

func _apply_level(group: String) -> void:
	var index := AudioServer.get_bus_index(group)
	var fraction := float(levels[group])*0.01
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(fraction,0.001)))
	AudioServer.set_bus_mute(index,fraction==0.0)

func set_level(group: String,value: int) -> void:
	levels[group] = clampi(value,0,100)
	_apply_level(group)
	_dirty = true

func set_enabled(on: bool) -> void:
	enabled = on
	AudioServer.set_bus_mute(0,not enabled)
	_dirty = true

func save_mix() -> void:
	if not _dirty: return
	var config := ConfigFile.new()
	config.set_value("audio","enabled",enabled)
	for group in levels:
		config.set_value("audio",group,levels[group])
	if config.save(MIX_FILE)==OK:
		_dirty = false
	else:
		push_warning("Не удалось сохранить громкость в "+MIX_FILE)

func _loop(sample: AudioStreamWAV) -> AudioStreamWAV:
	var copy := sample.duplicate() as AudioStreamWAV
	copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
	copy.loop_end = int(round(copy.get_length()*copy.mix_rate))
	return copy

func _source(sample: AudioStreamWAV, pos: Vector3, reach: float, cutoff: float, bus := &"Forest") -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.position = pos
	p.stream = sample
	p.unit_size = reach
	p.max_distance = cutoff
	p.bus = bus
	p.max_db = -6.0
	add_child(p)
	return p

## Ice sounds where it grows, not in the ears of the one who casts it.
func chill(at: Vector3) -> void:
	frost.position = at
	frost.play()

func say(key: String, pitch := 1.) -> void:
	answers[key].pitch_scale = pitch
	answers[key].play()

func on_step(run: bool) -> void:
	steps.stream = SPLASH[step_index%2] if wading else STEPS[step_index%STEPS.size()]
	steps.volume_db = -8.5 if run else -10.5
	steps.pitch_scale = (1.035 if run else 0.97)+0.038*sin(step_index*4.0)
	step_index += 1
	steps.play()

func on_landing(speed: float) -> void:
	landing.volume_db = lerpf(-13.0,-7.0,clampf((speed-2.7)/4.0,0,1))
	landing.play()

func reset() -> void:
	countdown = 5.0
	reply = -1.0
	listen = true
	for player in [bell,safe,crack,spark,steps,landing]+answers.values():
		player.stop()
	# Nothing of the last night rings on in the new one.
	for p in get_children():
		if p is AudioStreamPlayer3D and p.stream is AudioStreamWAV and p.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED: p.stop()

func ring() -> void:
	listen = false
	bell.pitch_scale = 0.93
	bell.max_db = -4
	bell.volume_db = -6
	bell.play()
	reply = 1.8

func silence() -> void:
	set_process(false)
	for player in get_children():
		player.stop()

func _process(delta: float) -> void:
	if listen:
		countdown -= delta
		if countdown<=0:
			bell.pitch_scale = 1.056
			bell.max_db = -10.5
			bell.volume_db = -9.0
			bell.play()
			countdown = 11.0
	elif reply>0:
		reply -= delta
		if reply<=0: crack.play()
