extends Node
## Voices of the night forest. They are only heard here, never sent over the
## network and never heard by the listener. One of them tells the truth: the
## crickets fall silent when the listener is close.
const Woods := preload("res://world/woods.gd")
const CALLS := {
	"owl":{"sound":preload("res://sound/owl.wav"),"high":5.,"near":11.,"far":19.,"db":-9.5},
	"creak":{"sound":preload("res://sound/creak.wav"),"high":3.,"near":7.,"far":14.,"db":-8.},
	"rustle":{"sound":preload("res://sound/rustle.wav"),"high":.3,"near":5.5,"far":11.,"db":-10.},
	"frog":{"sound":preload("res://sound/frog.wav"),"high":.1,"near":7.,"far":13.,"db":-10.},
	"bloop":{"sound":preload("res://sound/bloop.wav"),"high":-.2,"near":6.,"far":13.,"db":-9.},
	"wings":{"sound":preload("res://sound/wings.wav"),"high":4.,"near":6.,"far":12.,"db":-8.},
	"moan":{"sound":preload("res://sound/moan.wav"),"high":4.,"near":18.,"far":24.,"db":-5.},
}
const CLOSE := 8.
const CALM := 17.
var game
var crickets := AudioStreamPlayer.new()
var voice: AudioStreamPlayer3D
var pot: AudioStreamPlayer3D
## 0 calm forest, 1 dead silence.
var hush := 0.
var wait := 6.
var last := ""
var heard := 0
var dice := RandomNumberGenerator.new()

func _ready() -> void:
	game = get_parent()
	dice.randomize()
	game.audio.add_child(crickets)
	crickets.stream = game.audio._loop(preload("res://sound/crickets.wav"))
	crickets.bus = &"Forest"
	crickets.volume_db = -60.
	crickets.play()
	voice = game.audio._source(CALLS.owl.sound,Vector3.ZERO,9.,40.)
	pot = game.audio._source(game.audio._loop(preload("res://sound/bubbles.wav")),Woods.FIRE+Vector3.UP*1.1,2.2,9.)
	pot.volume_db = -11.

func reset() -> void:
	wait = 6.
	hush = 0.
	voice.stop()
	pot.stop()

## How frightened the forest is by what is out there.
func dread() -> float:
	if game.finished: return 0.
	if game.hunt.mode==game.hunt.Mode.FOLLOW: return 1.
	return 1.-smoothstep(CLOSE,CALM,game.hunt.shade.position.distance_to(game.player.position))

func pick() -> String:
	var pool := ["owl","owl","creak","creak","rustle","rustle","frog","wings"]
	if game.woods.mire: pool.append_array(["frog","frog","frog","frog","bloop","bloop","bloop"])
	if game.rage>.5: pool.append_array(["moan","moan","creak"])
	pool = pool.filter(func(k): return k!=last)
	return pool[dice.randi()%pool.size()]

func call_out(kind: String) -> void:
	last = kind
	heard += 1
	var c: Dictionary = CALLS[kind]
	var at: Vector3 = game.player.position
	var d := Vector2.RIGHT.rotated(dice.randf()*TAU)*dice.randf_range(c.near,c.far)
	voice.position = Woods.pos(at.x+d.x,at.z+d.y)+Vector3.UP*float(c.high)
	voice.stream = c.sound
	voice.volume_db = c.db
	voice.pitch_scale = dice.randf_range(.92,1.08)
	voice.play()

func _process(dt: float) -> void:
	if game.closing: return
	# Silence falls fast and the night dares to speak again only slowly.
	var fear := dread()
	hush = move_toward(hush,fear,dt*(1.6 if fear>hush else .22))
	crickets.volume_db = lerpf(-12.,-60.,hush*hush)
	if game.kettle.done>0 and not pot.playing: pot.play()
	elif game.kettle.done==0 and pot.playing: pot.stop()
	if hush>.45:
		if voice.playing: voice.volume_db = move_toward(voice.volume_db,-60.,dt*45.)
		wait = maxf(wait,2.5)
		return
	wait -= dt
	if wait>0. or game.finished: return
	call_out(pick())
	wait = dice.randf_range(6.,15.)
