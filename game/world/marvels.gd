extends Node3D
## Eight named places and what each of them does when somebody presses E.
## All of them help against the monster and none of them for free: mana with
## hiccups, speed with burning heels, a hand that points but has to be woken up
## with a knock. The host decides and shares a counter for every place. Every
## computer plays the rest from it and moves its own mage.
const Woods := preload("res://world/woods.gd")
const Wilds := preload("res://world/wilds.gd")
const Flesh := preload("res://threat/flesh.gd")
const Site := Wilds.Site
const COUNT := 8
## Counter with seat and detail, seconds of rest, then who wears the shell.
const WIDTH := COUNT*2+1
const REACH := 3.1
const RESTS := [45.,40.,45.,40.,60.,45.,120.,50.]
const ACTS := ["Глотнуть из ключа","Пробежать по углям","Постучать в гроб","Прыгнуть на паутину","Сыграть на рёбрах","Пощекотать дуб","Надеть скорлупу","Встать в круг"]
const TIPS := [
	"Глоток вернёт всю ману. И подарит икоту",
	"Разуйся и беги: пятки горят 12 секунд",
	"Постучи, и рука покажет, где монстр",
	"Паутина подбросит мага и поймает монстра",
	"Кости сыграют сами. Монстр придёт слушать",
	"Пощекочи дуб. Он чихнёт на всех, кто рядом",
	"Скорлупа спасёт от одних зубов. Но кудахчет",
	"Круг закинет в другое место. В какое, не скажет"]
## The detail of an event.
enum { MAGE, CAUGHT, LOST }
const HICCUPS := 24.
const HIC := 3.4
const HEELS := 12.
const WAKE := 1.1
const POINTS := 11.
## The ribs need a moment, so that the player can leave before the concert.
const PRELUDE := 4.
const CONCERT := 8.
const TICKLE := 1.7
const BLAST := 8.
const LIFT := 1.5
const CLUCK := 13.
var game
## Off in a forest opened directly, so that the tests can repeat a walk.
var awake := false
var serial := [0,0,0,0,0,0,0,0]
var seat := [0,0,0,0,0,0,0,0]
var detail := [0,0,0,0,0,0,0,0]
var rest := [0.,0.,0.,0.,0.,0.,0.,0.]
## Seconds since the last event of a place.
var age := [999.,999.,999.,999.,999.,999.,999.,999.]
## Who wears the shell of the big egg, -1 nobody.
var wearer := -1
var clucking := 0.
var voices: Array[AudioStreamPlayer3D] = []
var hiccup: AudioStreamPlayer3D
var hen: AudioStreamPlayer3D
var crack: AudioStreamPlayer3D
var hand := Node3D.new()
var finger: OmniLight3D
var shell: MeshInstance3D
var notes: Array[MeshInstance3D] = []
var puffs := CPUParticles3D.new()
var words := Label3D.new()
var cured := false

func _ready() -> void:
	game = get_parent()
	var sounds := ["gulp","sizzle","knuckles","boing","ribs","sneeze","pluck","whirl"]
	for i in COUNT:
		voices.append(game.audio._source(load("res://sound/%s.wav" % sounds[i]),Vector3.ZERO,11. if i in [Site.BONES,Site.OAK] else 7.,60. if i in [Site.BONES,Site.OAK] else 34.,&"Magic"))
	hiccup = game.audio._source(preload("res://sound/hic.wav"),Vector3.ZERO,6.,28.,&"Magic")
	hen = game.audio._source(preload("res://sound/cluck.wav"),Vector3.ZERO,6.,28.,&"Magic")
	crack = game.audio._source(preload("res://sound/eggshell.wav"),Vector3.ZERO,8.,40.,&"Magic")
	_hand()
	_shell()
	for i in 7:
		var g := Flesh.new()
		g.glow = 2.2
		g.gem(Vector3.ZERO,Vector3(.09,.07,.09),Color("ffe9a8"),8)
		g.beam(Vector3(.08,0,0),Vector3(.08,.34,0),.018,.018,Color("ffe9a8"),5)
		g.beam(Vector3(.08,.34,0),Vector3(.2,.24,0),.03,.01,Color("ffe9a8"),5)
		notes.append(g.bake(self,"Note",false))
		notes[i].hide()
	puffs.emitting = false
	puffs.one_shot = true
	puffs.amount = 46
	puffs.lifetime = 1.5
	puffs.explosiveness = .96
	puffs.spread = 180.
	puffs.flatness = .55
	puffs.gravity = Vector3(0,-3.4,0)
	puffs.damping_min = 2.
	puffs.damping_max = 4.
	puffs.angular_velocity_min = -300.
	puffs.angular_velocity_max = 300.
	var leaf := BoxMesh.new()
	leaf.size = Vector3(.13,.012,.08)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color("2a2a24")
	leaf.material = mat
	puffs.mesh = leaf
	add_child(puffs)
	words.font = preload("res://ui/Lora.ttf")
	words.font_size = 72
	words.pixel_size = .006
	words.outline_size = 16
	words.modulate = Color("ffe9b0")
	words.outline_modulate = Color("1d120c")
	words.no_depth_test = true
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(words)
	words.hide()

## Bony, polite, and very tired of visitors.
func _hand() -> void:
	var g := Flesh.new()
	g.glow = .35
	var bone := Color("cfe6cf")
	g.tube([Vector3(0,-.2,0),Vector3(.03,.35,0),Vector3(0,.8,0)],[Vector2(.06,.05),Vector2(.045,.04),Vector2(.06,.05)],bone,7)
	g.gem(Vector3(0,.84,-.03),Vector3(.12,.07,.13),bone,8)
	# One finger points ahead, the others are folded.
	g.beam(Vector3(0,.85,-.1),Vector3(0,.88,-.3),.035,.03,bone,6)
	g.beam(Vector3(0,.88,-.3),Vector3(0,.88,-.52),.032,.018,bone,6)
	for i in 3:
		var x := .05*(i+1)-.02
		g.beam(Vector3(x,.84,-.1),Vector3(x+.01,.81,-.22),.027,.024,bone,5)
		g.beam(Vector3(x+.01,.81,-.22),Vector3(x,.75,-.13),.024,.018,bone,5)
	g.beam(Vector3(-.07,.83,-.04),Vector3(-.14,.95,-.1),.03,.02,bone,5)
	g.glow = .05
	g.beam(Vector3(0,.3,0),Vector3(0,.52,0),.15,.1,Color("4c3b5c"),8)
	g.bake(hand,"Bones",false)
	hand.scale = Vector3.ONE*1.25
	finger = OmniLight3D.new()
	finger.light_color = Color("9dffd0")
	finger.omni_range = 4.
	finger.position = Vector3(0,1.1,0)
	hand.add_child(finger)
	add_child(hand)
	hand.hide()

## The lower half of an egg with a broken edge. Legs below, a hat above.
func _shell() -> void:
	var g := Flesh.new()
	var tone := Color("c9d4f4")
	g.glow = .16
	var sides := 18
	var rows := [[.3,.17],[.42,.3],[.62,.42],[.86,.47],[1.1,.43]]
	for r in rows.size()-1:
		for i in sides:
			var q := []
			for c in [[r,i],[r,i+1],[r+1,i+1],[r+1,i]]:
				var h: float = rows[c[0]][0]
				if c[0]==rows.size()-1: h += .11 if c[1]%2 else -.05
				q.append(Vector3(cos(c[1]*TAU/sides)*rows[c[0]][1],h,sin(c[1]*TAU/sides)*rows[c[0]][1]))
			var tint: Color = g.shade_of(tone if (i*7+r*3)%11 else Color("8f8fd0"))
			g.tri(q[0],q[2],q[1],tint)
			g.tri(q[0],q[3],q[2],tint)
			g.tri(q[0]*Vector3(.96,1,.96),q[1]*Vector3(.96,1,.96),q[2]*Vector3(.96,1,.96),tint.darkened(.3))
			g.tri(q[0]*Vector3(.96,1,.96),q[2]*Vector3(.96,1,.96),q[3]*Vector3(.96,1,.96),tint.darkened(.3))
	shell = g.bake(self,"Shell")
	shell.hide()

## A new night, and also the end of one: nothing may hang in the air.
func reset() -> void:
	serial.fill(0)
	seat.fill(0)
	detail.fill(0)
	rest.fill(0.)
	age.fill(999.)
	wearer = -1
	cured = false
	clucking = 0.
	hand.hide()
	words.hide()
	puffs.emitting = false
	for n in notes: n.hide()
	for v in voices+[hiccup,hen,crack]: v.stop()
	game.player.heels = 0.
	_dress()

static func spot_of(kind: int) -> Vector2:
	return Wilds.site_of(Woods.here,kind).at

## The place within reach, -1 if there is none.
func near(m: Node3D) -> int:
	if not awake: return -1
	var p := Vector2(m.position.x,m.position.z)
	for s in Woods.here.sites: if p.distance_to(s.at)<REACH+(.5 if s.kind==Site.BONES else 0.): return s.kind
	return -1

func ready_for(m: Node3D) -> int:
	var k := near(m)
	if k<0 or rest[k]>0. or m.ghost or m.bound>0. or m.hugged or game.finished or game.porter.busy(m): return -1
	if k==Site.NEST and wearer>=0 or m.magic.code==-4: return -1
	return k

## It has just answered: a second press of E means nothing yet.
func fresh(m: Node3D) -> bool:
	var k := near(m)
	return k>=0 and age[k]<2.

# Host.

func use(actor: Node3D) -> bool:
	var k := ready_for(actor)
	if k<0: return false
	var extra := MAGE
	match k:
		Site.SPRING: actor.magic.mana = actor.magic.MANA
		Site.NEST:
			wearer = game.pair.seat_of(actor)
			clucking = 0.
		Site.CIRCLE: extra = _elsewhere()
	_event(k,game.pair.seat_of(actor),extra)
	return true

## Any other place, if possible not into the arms of the monster.
func _elsewhere() -> int:
	var best := []
	for s in Woods.here.sites:
		if s.kind!=Site.CIRCLE and s.gate.distance_to(game.hunt.spot)>18.: best.append(s.kind)
	return best.pick_random() if not best.is_empty() else Site.SPRING

func _event(k: int, who: int, extra: int) -> void:
	serial[k] = (serial[k]+1)%90
	seat[k] = who
	detail[k] = extra
	rest[k] = RESTS[k]
	age[k] = 0.
	_tell(k)

## The teeth closed on an egg.
func shield(m: Node3D) -> bool:
	if wearer<0 or wearer!=game.pair.seat_of(m): return false
	wearer = -1
	_event(Site.NEST,game.pair.seat_of(m),CAUGHT)
	var h = game.hunt
	h.topple()
	h.mode = h.Mode.SEARCH
	h.memory = h.TUMBLE+1.5
	return true

func _rule(dt: float) -> void:
	for k in COUNT: rest[k] = maxf(0.,rest[k]-dt)
	var h = game.hunt
	if wearer>=0:
		var m: Node3D = game.pair.mage(wearer)
		if not game.pair.here(m) or m.ghost:
			wearer = -1
			_event(Site.NEST,0,LOST)
	# It runs after somebody and does not look at the ceiling.
	if h.visible and h.mode==h.Mode.FOLLOW and h.tumbled<=0. and h.frozen<=0. and rest[Site.WEBS]<=0. and h.spot.distance_to(spot_of(Site.WEBS))<REACH:
		h.topple()
		_event(Site.WEBS,0,CAUGHT)
	if _passes(Site.GRAVES,0.,dt): h.hear(_at(Site.GRAVES),h.carries(9.))
	if age[Site.BONES]>PRELUDE and age[Site.BONES]<PRELUDE+CONCERT and fmod(age[Site.BONES],1.)<dt:
		h.hear(_at(Site.BONES),60.,true)
		_noise(_at(Site.BONES))
	if _passes(Site.OAK,TICKLE,dt): _sneeze()

func _sneeze() -> void:
	var h = game.hunt
	var at := _at(Site.OAK)
	_noise(at)
	if h.visible and h.frozen<=0. and h.spot.distance_to(spot_of(Site.OAK))<BLAST:
		var oak: Node3D = game.woods.haunts.get_node("Place%d" % Site.OAK)
		h.repel(oak)
		h.topple()
	else: h.hear(at,45.,true)

func _noise(at: Vector3) -> void:
	game.thief.startle(at)
	game.shriekers.startle(at)
	game.hugger.startle(at)
	game.courtier.startle(at)

# Everybody.

func _at(k: int) -> Vector3:
	return Woods.from_point(spot_of(k))

## Did the event of this place pass that second in this frame?
func _passes(k: int, when: float, dt: float) -> bool:
	return age[k]>when and age[k]-dt<=when

func _physics_process(dt: float) -> void:
	if not awake or game.closing or game.finished: return
	for k in COUNT: age[k] += dt
	if not game.pair.guest: _rule(dt)
	_play(dt)

func _play(dt: float) -> void:
	var p = game.player
	var h = game.hunt
	# Hiccups: a hop and a noise. A good fright cures them.
	var s := Site.SPRING
	if age[s]<HICCUPS:
		var m: Node3D = game.pair.mage(seat[s])
		if not game.pair.here(m): cured = true
		if not cured and age[s]>2. and h.visible and h.mode==h.Mode.FOLLOW and h.spot.distance_to(Vector2(m.position.x,m.position.z))<9.:
			cured = true
			if m==p: game.hud.flash("Икота прошла с перепугу",2.)
		if not cured and game.pair.here(m) and not m.ghost and m.bound<=0. and int(age[s]/HIC)>int((age[s]-dt)/HIC): _hic(m)
	p.heels = 0. if p.ghost or p.wading or p.bound>0. else maxf(0.,p.heels-dt)
	if age[Site.EMBERS]<6. and fmod(age[Site.EMBERS],1.5)<dt and age[Site.EMBERS]>.3:
		var m: Node3D = game.pair.mage(seat[Site.EMBERS])
		if game.pair.here(m) and not m.ghost: m.magic.art.remark(["Ай!","Ой!","Уй!","Фух!"][int(age[Site.EMBERS]/1.5)%4],.8)
	_point(dt)
	_concert()
	var o: float = age[Site.OAK]
	if o<TICKLE+1.2:
		words.visible = true
		# On the side of whoever looks, or the trunk would hide it.
		var look: Vector3 = p.position-_at(Site.OAK)
		look.y = 0.
		words.position = _at(Site.OAK)+look.normalized()*1.9+Vector3.UP*(1.7+.25*o)
		words.text = "А-а…" if o<.7 else "А-а-а…" if o<TICKLE else "АПЧХИ!"
		words.scale = Vector3.ONE*(1.+.25*o if o<TICKLE else 2.-.5*(o-TICKLE))
	elif words.visible: words.hide()
	if _passes(Site.OAK,TICKLE,dt): _gust()
	# A moment later a guest knows as well whether it fell.
	if _passes(Site.OAK,TICKLE+.5,dt) and seat[Site.OAK]==game.pair.me and h.tumbled>0.: game.deeds.sneezed += 1
	if _passes(Site.CIRCLE,LIFT,dt): _fling()
	if wearer>=0:
		clucking += dt
		if clucking>CLUCK:
			clucking = 0.
			var m: Node3D = game.pair.mage(wearer)
			hen.position = m.position
			hen.play()
			m.magic.art.remark("Ко-ко?",1.4)
			if not game.pair.guest: h.hear(m.position,h.carries(7.))
	_dress()

func _hic(m: Node3D) -> void:
	hiccup.position = m.position+Vector3.UP
	hiccup.pitch_scale = randf_range(.93,1.12)
	hiccup.play()
	m.magic.art.remark("Ик!",.9)
	if m==game.player and m.is_on_floor() and not m.lugged and m.magic.code==0: m.shove = Vector3(m.velocity.x,3.1,m.velocity.z)
	if not game.pair.guest: game.hunt.hear(m.position,game.hunt.carries(8.))

func _point(dt: float) -> void:
	var t: float = age[Site.GRAVES]-WAKE
	hand.visible = t>0. and t<POINTS
	if not hand.visible: return
	var s: Dictionary = Wilds.site_of(Woods.here,Site.GRAVES)
	hand.position = _at(Site.GRAVES)+Vector3(0,.72-.95*(1.-smoothstep(0.,.5,t))-.95*smoothstep(POINTS-.7,POINTS,t),0)
	var way: Vector2 = game.hunt.spot-s.at
	var turn := atan2(-way.x,-way.y)
	hand.rotation.y = lerp_angle(hand.rotation.y,turn,1.-exp(-dt*5.)) if t>.1 else turn+2.
	hand.rotation.z = .05*sin(t*9.)
	if _passes(Site.GRAVES,WAKE+.5,dt) and game.player.position.distance_to(hand.position)<9.:
		var far := way.length()
		game.hud.flash("Рука показывает на монстра   ·   рядом!" if far<14. else "Рука показывает на монстра   ·   недалеко" if far<34. else "Рука показывает на монстра   ·   далеко",3.)

func _concert() -> void:
	var t: float = age[Site.BONES]-PRELUDE
	for i in notes.size():
		var u := fmod(t+i*.37,1.9)/1.9
		notes[i].visible = t>0. and t<CONCERT
		if not notes[i].visible: continue
		notes[i].position = _at(Site.BONES)+Vector3(2.6*sin(i*2.4)+.3*sin(t*3.+i),1.2+3.4*u,2.3*cos(i*1.7))
		notes[i].scale = Vector3.ONE*maxf(.05,sin(u*PI))*1.5

## Everybody flies, friends as well.
func _gust() -> void:
	_puff(_at(Site.OAK)+Vector3.UP*1.8,Color("c98a4c"),9.)
	for m in game.pair.crew(): if m.position.distance_to(_at(Site.OAK))<BLAST and not m.ghost and m.bound<=0.: m.mage.slip = 1.
	var p = game.player
	var gap: Vector3 = p.position-_at(Site.OAK)
	gap.y = 0.
	if gap.length()>BLAST or p.ghost or p.bound>0.: return
	p.launch(gap)
	p.slip = p.SLIP
	game.hud.flash("Будь здоров!",1.8)

func _fling() -> void:
	var p = game.player
	var from := _at(Site.CIRCLE)
	var to: Dictionary = Wilds.site_of(Woods.here,detail[Site.CIRCLE])
	var flat: Vector2 = to.at+(to.gate-to.at).normalized()*3.1
	_puff(from+Vector3.UP,Color("7dffcf"),5.)
	if Vector2(p.position.x,p.position.z).distance_to(spot_of(Site.CIRCLE))>REACH+.9 or p.ghost or p.bound>0. or p.lugged: return
	# Two mages must not land inside one another.
	var step := Vector2.from_angle(game.pair.me*TAU/6.)*.45 if game.pair.active else Vector2.ZERO
	p.velocity = Vector3.ZERO
	p.position = Woods.from_point(flat+step)+Vector3.UP*.9
	p.reset_physics_interpolation()
	game.hud.flash(tr("Круг закинул тебя сюда: ")+tr(Wilds.NAMES[to.kind]),3.)

func _puff(at: Vector3, tint: Color, speed: float) -> void:
	puffs.position = at
	puffs.color = tint
	puffs.initial_velocity_min = speed*.5
	puffs.initial_velocity_max = speed
	puffs.restart()

## What is heard and said the moment it happens.
func _tell(k: int) -> void:
	var m: Node3D = game.pair.mage(seat[k])
	var mine: bool = m==game.player and detail[k]!=LOST
	var v := voices[k]
	v.position = _at(k)+Vector3.UP
	if k!=Site.NEST or detail[k]==MAGE: v.play()
	if mine and not (k==Site.WEBS and detail[k]==CAUGHT): game.player.reached = .8
	match k:
		Site.SPRING:
			cured = false
			if mine: game.hud.flash("Мана полная! Ик…   ·   Испуг лечит икоту",3.)
		Site.EMBERS:
			if mine:
				game.player.heels = HEELS
				game.hud.flash("Пятки горят! Беги. Вода потушит",2.6)
		Site.GRAVES: if mine: game.hud.flash("Тук-тук…",1.2)
		Site.WEBS:
			if detail[k]==CAUGHT:
				_puff(_at(k)+Vector3.UP*2.,Color("cfd2e6"),4.)
				if game.player.position.distance_to(_at(k))<22.:
					game.hud.flash("Слухач запутался в паутине! Беги",2.4)
					game.deeds.snared += 1
			elif mine:
				var ahead: Vector3 = -game.player.view.global_basis.z
				ahead.y = 0.
				game.player.shove = ahead.normalized()*7.5+Vector3.UP*(6.4 if Woods.index==2 else 8.6)
				game.player.slip = game.player.SLIP
				m.magic.art.remark("Уи-и-и!",1.4)
			else:
				m.mage.slip = 1.
				m.magic.art.remark("Уи-и-и!",1.4)
		Site.BONES: if mine: game.hud.flash("Сейчас кости заиграют. Уходи!",2.4)
		Site.NEST:
			clucking = 0.
			if detail[k]==CAUGHT:
				crack.position = m.position+Vector3.UP
				crack.play()
				_puff(m.position+Vector3.UP,Color("c9d4f4"),5.)
				m.magic.art.remark("Вылупился!",1.6)
				if mine:
					var to := Woods.from_point(game.hunt.spot)
					game.player.launch(game.player.position-to)
					game.deeds.hatched += 1
					game.hud.flash("Скорлупа спасла! Беги, пока он плюётся",2.6)
			elif mine: game.hud.flash("Ты в скорлупе. Одни зубы она выдержит",3.)
		Site.CIRCLE: if mine: game.hud.flash("Камни считают до трёх…",1.4)

## The shell goes along with whoever wears it.
func _dress() -> void:
	var m: Node3D = game.pair.mage(wearer) if wearer>=0 else null
	game.hud.egg(m==game.player and not game.player.third)
	if m==null:
		shell.hide()
		return
	var body: Node3D = game.player.avatar if m==game.player else m.mage
	if shell.get_parent()!=body: shell.reparent(body,false)
	shell.transform = Transform3D.IDENTITY
	shell.visible = not (absi(m.magic.code)==3 or m.magic.code==-7 or m.ghost) and (m!=game.player or game.player.third)

func append_to(d: PackedFloat32Array) -> void:
	for k in COUNT: d.append_array(PackedFloat32Array([serial[k]*100+seat[k]*10+detail[k],rest[k]]))
	d.append(wearer)

func sync(d: PackedFloat32Array, off: int) -> void:
	if game.finished: return
	wearer = clampi(int(d[off+COUNT*2]),-1,5)
	for k in COUNT:
		var code := clampi(int(d[off+2*k]),0,9999)
		rest[k] = clampf(d[off+2*k+1],0.,RESTS[k])
		if code/100==serial[k]: continue
		serial[k] = code/100
		seat[k] = clampi(code%100/10,0,5)
		detail[k] = code%10
		age[k] = RESTS[k]-rest[k]
		# Whoever comes late missed it.
		if age[k]<1.: _tell(k)
