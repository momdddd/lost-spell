extends RefCounted
## Feet that stand on the ground. A planted foot keeps its place in the world
## until its turn comes, so the body walks instead of sliding.
const Woods := preload("res://world/woods.gd")
signal landed(foot: int, at: Vector3)
var count := 2
## Where in the cycle every foot lifts off.
var beats := [0.,.5]
var swing := .42
var lift := .2
var stride := 1.4
var phase := 0.
var speed := 0.
var heading := Vector3.ZERO
var at: Array[Vector3] = []
var from: Array[Vector3] = []
## 0 planted, otherwise how far the foot is through its step.
var air := []
var last := Vector3.INF

func _init(feet: int) -> void:
	count = feet
	for i in feet:
		at.append(Vector3.ZERO)
		from.append(Vector3.ZERO)
		air.append(0.)

## Homes are resting places in world space for the current body position.
func move(body: Vector3, homes: Array, dt: float) -> void:
	if dt<=0.: return
	var step := body-last
	step.y = 0.
	if last==Vector3.INF or step.length()>1.3:
		for i in count:
			at[i] = Woods.pos(homes[i].x,homes[i].z)
			air[i] = 0.
		speed = 0.
		last = body
		return
	last = body
	speed = lerpf(speed,minf(step.length()/dt,9.),1.-exp(-dt*14.))
	if step.length()>.002: heading = heading.lerp(step.normalized(),1.-exp(-dt*12.))
	var rate := speed/stride
	# Standing or turning on the spot: shuffle until every foot is at home.
	var restless := false
	for i in count:
		if speed<.3 and (air[i]>0. or at[i].distance_to(homes[i])>.34): restless = true
	if restless: rate = maxf(rate,1.25)
	phase = fposmod(phase+rate*dt,1.)
	var pull := clampf(speed/.6,0.,1.)
	for i in count:
		var t := fposmod(phase-beats[i],1.)/swing
		# A step keeps its own clock: switching between walk and gallop never
		# throws a foot that is already in the air.
		if air[i]==0. and t<.5 and (restless or speed>.15):
			from[i] = at[i]
			air[i] = .0001
		elif air[i]>0.: air[i] += rate*dt/swing
		if air[i]<=0.: continue
		if air[i]>=1.:
			air[i] = 0.
			at[i] = Woods.pos(at[i].x,at[i].z)
			landed.emit(i,at[i])
			continue
		t = air[i]
		var ahead := stride*((1.-t)*swing+(1.-swing)*.5)*pull
		var goal: Vector3 = homes[i]+heading*ahead
		var p: Vector3 = from[i].lerp(goal,t*t*(3.-2.*t))
		at[i] = Woods.pos(p.x,p.z)+Vector3.UP*lift*sin(PI*t)*(.45+.55*pull)
