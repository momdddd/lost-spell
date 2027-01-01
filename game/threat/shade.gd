extends Node3D
## The listener is blind: a bark mask with sound slits, a hinged jaw and two
## torn ears taller than its head. The ears tell the player what it is doing:
## hanging on patrol, turning while it searches, upright in a chase, flat when
## it leaves. Forward is local +Z.
const Batch := preload("res://world/facets.gd")
const ASH := Color("18222d")
const BARK := Color("2a2834")
const COAL := Color("0c101d")
const BRONZE := Color("c88857")
const FIRE := Color("ff8544")
var torso := Node3D.new()
var mask := Node3D.new()
var arms: Array[Node3D] = []
var flame := OmniLight3D.new()
var pulse := Node3D.new()
var time := 0.
var tension := 0.
## 0..1 from the round clock. Grows the body and opens a second row of eyes.
var fury := 0.
var scowl := Node3D.new()
var ears: Array[Node3D] = []
var jaw := Node3D.new()
## Set by the hunt: walking away after a catch.
var leaving := false
## 1 right after a catch, fades within a second. Arms wide, jaw open.
var lunge := 0.
var perk := 0.

func _ready() -> void:
	add_child(torso)
	var g := Batch.new()
	g.beam(Vector3(0,.74,-.11),Vector3.UP*1.72,.24,.17,COAL,9)
	g.beam(Vector3.UP*1.72,Vector3.UP*2.39,.17,.48,ASH,9)
	g.beam(Vector3.UP*2.39,Vector3.UP*2.66,.48,.18,BARK,9)
	for j in 17:
		var a := TAU*j/17.
		var d := Vector3(sin(a),0,cos(a))
		var tip := Vector3.UP*(.13+.5*absf(sin(j*2.91)))+d*(.36+.19*cos(j*3.7))+Vector3.FORWARD*.17
		var joint := Vector3.UP*1.38+d*.21
		var root := d*.47+Vector3.UP*2.37
		var edge := d.cross(Vector3.UP)
		var color: Color = [ASH,BARK,COAL][j%3]
		g.quad(root-edge*.13,root+edge*.13,joint+edge*.07,joint-edge*.07,color)
		g.tri(joint-edge*.1,joint+edge*.1,tip,color)
		g.beam(root+Vector3.UP*.13,root+d*.26-Vector3.UP*(.21+.34*absf(cos(a*6))),.16,.003,ASH,5)
	for side in [-1.,1.]:
		for i in 4:
			var t := Vector3(0,1.88+.127*i,.25+.057*i)
			g.beam(t,t+Vector3(side*(.21+.057*i),.17,-.13),.024,.011,BRONZE,5)
	g.glow = 1.1
	g.gem(Vector3(0,2.05,.346),Vector3(.052,.16,.054),FIRE)
	g.bake(torso,"Mantle")
	torso.add_child(mask)
	mask.position = Vector3(0,2.8,.25)
	g = Batch.new()
	g.gem(Vector3(0,.08,0),Vector3(.346,.55,.31),COAL,8)
	for side in [-1.,1.]:
		g.beam(Vector3(side*.12,.2,-.04),Vector3(side*.34,.34,-.05),.13,.1,BARK)
		g.beam(Vector3(side*.07,.42,-.02),Vector3(side*.13,.86+.1*side,-.12),.07,.003,BARK,5)
		var chin := Vector3(side*.068,-.344,.32)
		var brow := Vector3(side*.205,.29,.21)
		g.beam(chin,brow,.04,.152,Color("805246"),5)
		g.beam(brow,brow+Vector3(side*.13,.34,-.06),.153,.005,BARK,5)
		g.beam(chin,Vector3(side*.01,-.52,.32),.044,.002,BRONZE,5)
	g.glow = 2.8
	for i in [-1,0,1]:
		g.gem(Vector3(.087*i,.024,.357),Vector3(.024,.234-.108*abs(i),.03),FIRE,5)
	g.glow = .92
	for i in 3:
		g.hoop(Vector3(0,.08,-.15),.53+i*.048,.012,BRONZE,.16+i*.29,PI-.16-i*.29,26)
	g.bake(mask,"ListeningMask")
	for side in [-1.,1.]:
		var ear := Node3D.new()
		mask.add_child(ear)
		ear.position = Vector3(side*.3,.3,-.05)
		_ear(ear,side)
		ears.append(ear)
	mask.add_child(jaw)
	jaw.position = Vector3(0,-.27,.2)
	jaw.scale = Vector3.ONE*1.25
	g = Batch.new()
	g.beam(Vector3(0,-.02,0),Vector3(0,-.13,.2),.17,.11,COAL,7)
	for side in [-1.,1.]:
		g.beam(Vector3(side*.15,.02,0),Vector3(side*.05,-.13,.27),.05,.03,Color("805246"),5)
	for i in range(-2,3):
		var tooth := Vector3(.047*i,-.05-.012*absf(i),.27-.03*absf(i))
		g.beam(tooth,tooth+Vector3(0,.13-.02*absf(i),.01),.017,.002,Color("f0d8a8"),4)
	g.glow = 1.5
	g.gem(Vector3(0,-.02,.1),Vector3(.1,.03,.11),FIRE,7)
	g.bake(jaw,"Jaw")
	mask.add_child(scowl)
	g = Batch.new()
	g.glow = 3.2
	for side in [-1.,1.]:
		for i in 3:
			g.gem(Vector3(side*(.15+.07*i),.1+.13*i,.42-.03*i),Vector3(.036,.085-.014*i,.03),Color("ff3b22"),5)
	g.glow = 1.9
	for i in range(-3,4):
		g.beam(Vector3(.05*i,-.24-.012*absf(i),.43),Vector3(.056*i,-.43+.02*absf(i),.47),.016,.002,Color("ff5a2e"),4)
	g.bake(scowl,"Scowl",false)
	mask.add_child(flame)
	flame.position = Vector3(0,-.14,.58)
	flame.omni_range = 2.8
	flame.light_color = FIRE
	for side in [-1.,1.]:
		var arm := Node3D.new()
		torso.add_child(arm)
		arms.append(arm)
		arm.position = Vector3(side*.55,2.33,0)
		var elbow := Vector3(side*.35,-.83,-.17)
		var hand := Vector3(side*.23,-1.57,.46)
		g = Batch.new()
		g.beam(Vector3.ZERO,elbow,.144,.075,BARK)
		g.beam(elbow,elbow+Vector3(side*.16,.28,-.15),.09,.002,ASH)
		g.beam(elbow,hand,.092,.049,COAL)
		g.beam(hand,hand+Vector3.UP*.062,.076,.09,BRONZE)
		g.gem(hand-Vector3.UP*.096,Vector3(.098,.157,.119),ASH)
		for i in range(-1,3):
			var claw := hand+Vector3(side*.061*i,-.33,.118*i)
			g.beam(hand-Vector3.UP*.11,claw,.041,.022,ASH,5)
			g.beam(claw,claw+Vector3(-side*.066,-.19,.15),.023,.003,BRONZE,5)
		g.bake(arm,"Rake")
	add_child(pulse)
	g = Batch.new()
	g.glow = 1.7
	for i in 8:
		g.hoop(Vector3.ZERO,.62,.02,FIRE,i*PI/4.,i*PI/4.+.56,8,false)
	g.bake(pulse,"Footprint",false)

## A cupped leaf of bark with a torn rim. Opens towards +Z, grows along +Y.
func _ear(at: Node3D, side: float) -> void:
	var g := Batch.new()
	var rows := 7
	var rim: Array = []
	for i in rows+1:
		var t := float(i)/rows
		var w := .07+.3*sin(PI*pow(t,.75))*(1.-.25*t)
		var y := 1.22*t
		var back := -.17*sin(PI*t)
		# Every other rib sticks out of the rim, one bite is missing.
		var tear := .8 if i==4 and side>0. else 1.+.16*float(i%2)
		rim.append([Vector3(-w*tear,y+.05*float(i%2),.02),Vector3(0,y,back),Vector3(w*tear,y+.06*float(i%2),.02)])
	for i in rows:
		for half in 2:
			var a: Vector3 = rim[i][half]
			var b: Vector3 = rim[i][half+1]
			var c: Vector3 = rim[i+1][half+1]
			var d: Vector3 = rim[i+1][half]
			g.glow = .1
			g.quad(a,b,c,d,Color("54302f") if (i+half)%2 else Color("683a34"))
			g.glow = 0.
			var off := Vector3.FORWARD*.022
			g.quad(b+off,a+off,d+off,c+off,ASH if i%2 else BARK)
	g.beam(Vector3(0,-.12,0),Vector3(0,.1,-.03),.09,.1,BARK,7)
	g.beam(Vector3(0,.05,-.05),Vector3(0,1.3,-.03),.035,.004,BARK,5)
	g.hoop(Vector3(side*.33,.6,.02),.06,.014,BRONZE,0.,TAU,12)
	g.beam(Vector3(side*.33,.54,.02),Vector3(side*.33,.36,.02),.006,.006,BRONZE,4)
	g.gem(Vector3(side*.33,.3,.02),Vector3(.03,.08,.03),BRONZE,6)
	g.bake(at,"Ear")

func sway(dt: float, alert: bool, searching: bool) -> void:
	time += dt
	tension = lerpf(tension,float(alert),1.-exp(-dt*5.))
	torso.position.y = .045*sin(time*2.5)-.18*tension
	torso.rotation.x = .024*sin(time*1.5)+.144*tension
	mask.rotation.z = .09*sin(time*2.1)+.36*float(searching)
	mask.rotation.y = (.72 if searching else .12)*sin(time*2.45)
	for i in 2:
		arms[i].rotation.x = (-.12-.55*tension)+(.17+.25*tension)*sin(time*(3.+2.*tension)+i*PI)
		arms[i].rotation.z = (-1. if i==0 else 1.)*(.15+.15*tension)
	perk = lerpf(perk,1. if alert else (.72 if searching else (-.55 if leaving else 0.)),1.-exp(-dt*7.))
	lunge = move_toward(lunge,0.,dt*1.1)
	var burst := sin(minf(lunge*1.6,1.)*PI*.5)
	for i in 2:
		var side := 1. if i else -1.
		# Each ear hunts for sound on its own. The chase locks both forward.
		var seek := sin(time*(1.3 if i else 1.7)+i*2.1)
		ears[i].rotation.z = -side*lerpf(1.25,.34,clampf(perk,-.8,1.))+side*.05*sin(time*2.5)
		ears[i].rotation.y = side*.35*(1.-maxf(perk,0.))+seek*(.75 if searching else .3)*(1.-tension)
		ears[i].rotation.x = .22*tension-.5*maxf(-perk,0.)+.1*seek*(1.-tension)
		# Quick flicks, like a cat bothered by a fly.
		ears[i].rotation.z += side*.22*pow(maxf(0.,sin(time*1.1+i*2.6)),40.)
		arms[i].rotation.x -= burst*1.5
		arms[i].rotation.z += side*burst*.55
	jaw.rotation.x = .1+.5*tension+.07*sin(time*9.)*tension+.65*burst
	torso.rotation.x += .35*burst
	flame.light_energy = .52+.83*tension+.12*sin(time*5.)
	scale = Vector3.ONE*(1.+.2*fury)
	scowl.visible = fury>.3
	scowl.scale = Vector3.ONE*lerpf(.6,1.,clampf((fury-.3)/.4,0.,1.))
	flame.light_color = FIRE.lerp(Color("ff2a18"),fury)
	flame.light_energy *= 1.+.9*fury
	# Short broken twitches of the head, only once it is angry.
	if fury>.3: mask.rotation.z += .3*fury*signf(sin(time*23.))*pow(maxf(0.,sin(time*1.7)),12.)
	pulse.visible = alert
	pulse.rotation.y = time
	pulse.position.y = .116
	pulse.scale = Vector3.ONE*(1.+.09*sin(time*5.))

static func briars(parent: Node3D) -> MeshInstance3D:
	var g := Batch.new()
	for i in 14:
		var d := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/14.)
		var base := d*.69-Vector3.UP*.12
		var joint := d*.32+Vector3.UP*(.24+.08*cos(5.*i))
		g.glow = .28
		g.beam(base,joint,.102,.059,BARK,5)
		g.beam(joint,d*.46+Vector3.UP*(.52+.13*sin(i*3.)),.063,.001,BRONZE,5)
		g.glow = 2.
		g.gem(joint,Vector3(.024,.081,.024),FIRE)
	return g.bake(parent,"Thorns")
