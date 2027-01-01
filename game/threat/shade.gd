extends Node3D
## Temporary silhouette for gameplay tests. Forward is local +Z.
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
	mask.position = Vector3(0,2.68,.21)
	g = Batch.new()
	g.gem(Vector3(0,.08,0),Vector3(.346,.55,.31),COAL,8)
	for side in [-1.,1.]:
		var a := Vector3(side*.17,.17,0)
		var b := Vector3(side*.51,.39,-.015)
		var c := Vector3(side*.76,.82,-.09)
		g.beam(a,b,.121,.08,BARK)
		g.beam(b,c,.09,.045,ASH)
		g.beam(c,c+Vector3(side*.31,.29+.11*side,0),.048,.004,ASH)
		g.beam(b,b+Vector3(side*.56,.12,.06),.064,.007,BARK)
		g.beam(c,c+Vector3(-side*.07,.46-.12*side,0),.054,.002,BARK)
		g.beam(b,b+Vector3(-side*.12,.41,.08),.056,.002,BARK)
		g.beam(Vector3(side*.94,.48,.04),Vector3(side*.94,.18,.04),.008,.008,BRONZE)
		g.gem(Vector3(side*.94,.12,.04),Vector3(.032,.088,.032),BRONZE,6)
		var jaw := Vector3(side*.068,-.344,.32)
		var brow := Vector3(side*.205,.29,.21)
		g.beam(jaw,brow,.04,.152,Color("805246"),5)
		g.beam(brow,brow+Vector3(side*.13,.34,-.06),.153,.005,BARK,5)
		g.beam(jaw,Vector3(side*.01,-.52,.32),.044,.002,BRONZE,5)
	g.glow = 2.8
	for i in [-1,0,1]:
		g.gem(Vector3(.087*i,.024,.357),Vector3(.024,.234-.108*abs(i),.03),FIRE,5)
	g.glow = .92
	for i in 3:
		g.hoop(Vector3(0,.08,-.15),.53+i*.048,.012,BRONZE,.16+i*.29,PI-.16-i*.29,26)
	g.bake(mask,"ListeningMask")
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
