extends Node3D
const Woods := preload("res://world/woods.gd")
const STEPS := [preload("res://sound/step0.wav"),preload("res://sound/step1.wav"),preload("res://sound/step2.wav")]
var steps := AudioStreamPlayer.new()
var spark := AudioStreamPlayer.new()
var safe := AudioStreamPlayer.new()
var bell: AudioStreamPlayer3D
var crack: AudioStreamPlayer3D
var step_index := 0
var countdown := 5.0
var reply := -1.0
var listen := true

func _ready() -> void:
	for player in [steps,spark,safe]:
		add_child(player)
	spark.stream = preload("res://sound/spark.wav")
	spark.volume_db = -14.5
	safe.stream = preload("res://sound/return.wav")
	safe.process_mode = Node.PROCESS_MODE_ALWAYS
	safe.volume_db = -8.5
	var wind := AudioStreamPlayer.new()
	add_child(wind)
	wind.stream = _loop(preload("res://sound/wind.wav"))
	wind.volume_db = -12.0
	wind.play()
	var fire := _source(_loop(preload("res://sound/fire.wav")),Woods.FIRE+Vector3.UP*0.72,3.5,15)
	fire.volume_db = -8
	fire.play()
	bell = _source(preload("res://sound/bell.wav"),Woods.BELL+Vector3.UP*1.8,8.0,47.0)
	crack = _source(preload("res://sound/branch.wav"),Woods.BELL+Vector3(3.4,0.7,-2.0),5,25)
	crack.volume_db = -4.5

func _loop(sample: AudioStreamWAV) -> AudioStreamWAV:
	var copy := sample.duplicate() as AudioStreamWAV
	copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
	copy.loop_end = int(round(copy.get_length()*copy.mix_rate))
	return copy

func _source(sample: AudioStreamWAV, pos: Vector3, reach: float, cutoff: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.position = pos
	p.stream = sample
	p.unit_size = reach
	p.max_distance = cutoff
	p.max_db = 0.0
	add_child(p)
	return p

func on_step(run: bool) -> void:
	steps.stream = STEPS[step_index%3]
	steps.volume_db = -7.7 if run else -11.2
	steps.pitch_scale = (1.07 if run else 0.95)+0.065*sin(step_index*4.0)
	step_index += 1
	steps.play()

func reset() -> void:
	countdown = 5.0
	reply = -1.0
	listen = true
	for player in [bell,safe,crack,spark,steps]:
		player.stop()

func ring() -> void:
	listen = false
	bell.pitch_scale = 0.93
	bell.volume_db = -4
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
			bell.pitch_scale = 1.19
			bell.volume_db = -10.5
			bell.play()
			countdown = 11.0
	elif reply>0:
		reply -= delta
		if reply<=0: crack.play()
