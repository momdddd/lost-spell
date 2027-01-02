extends Control
## The wheel of gestures. Hold B, lean the mouse or the right stick, let go.
## A quick tap repeats the last gesture: there is no time to aim beside the
## listener. Legs go on walking meanwhile, only the eyes stand still.
const HUD := preload("res://ui/trail_hud.gd")
const Gestures := preload("res://world/gestures.gd")
const MIDDLE := Vector2(640,360)
const INNER := 56.
const OUTER := 182.
const REACH := 90.
const DEAD := 30.
const TAP := 180
var game
var on := false
var pointer := Vector2.ZERO
var chosen := 0
var opened := 0
var names: Array[Label] = []
var notes: Array[Label] = []
var centre: Label
var _grow := 0.

func setup(round_game) -> void:
	game = round_game
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280,720)
	pivot_offset = MIDDLE
	for i in range(1,Gestures.LIST.size()):
		var at := MIDDLE+_way(i)*122.
		names.append(_label(at+Vector2(-60,10),15,Gestures.LIST[i].name))
		notes.append(_label(at+Vector2(-60,30),12,""))
	centre = _label(MIDDLE+Vector2(-60,-11),14,"Отпусти B")
	hide()

func _label(at: Vector2, px: int, words: String) -> Label:
	var l: Label = game.hud._text(self,at,px,words,HUD.CREAM)
	l.size.x = 120
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## Number one is on top, the others go round like a clock.
static func _way(i: int) -> Vector2:
	return Vector2.UP.rotated((i-1)*TAU/6.)

func allowed() -> bool:
	return not (game.closing or get_tree().paused or game.title.visible or game.fitting.visible or game.hud.menu.visible or game.player.bound>0. or not game.player.accepts_input)

func open() -> void:
	if on or not allowed(): return
	on = true
	pointer = Vector2.ZERO
	chosen = 0
	_grow = 0.
	centre.text = "Отпусти B"
	# Messages step down from under the wheel.
	game.hud.notice.position.y = 566.
	opened = Time.get_ticks_msec()
	for i in names.size():
		var what: Dictionary = Gestures.LIST[i+1]
		var reach: float = 0. if game.player.ghost else what.heard if i+1==Gestures.Kind.TEASE else game.hunt.carries(what.heard)
		notes[i].text = "тихо" if reach<=0. else tr("шум на %d м") % roundi(reach)
		var tired: float = game.gestures.of(game.player).tired if i+1==Gestures.Kind.HUSH else 0.
		if tired>0.: notes[i].text = tr("не спасёт %d с") % ceili(tired)
		var tint := HUD.MINT if reach<=0. else HUD.GOLD if reach<=12. else Color("ff956b")
		notes[i].add_theme_color_override("font_color",tint)
		var faint: bool = game.player.ghost and not what.ghost
		for l in [names[i],notes[i]]: l.modulate.a = .4 if faint else 1.
	show()

func close() -> void:
	on = false
	game.hud.notice.position.y = 392.
	hide()

func finish() -> void:
	if not on: return
	var quick := chosen==0 and pointer.length()<DEAD and Time.get_ticks_msec()-opened<TAP
	var kind: int = game.gestures.last if quick else chosen
	close()
	if kind and allowed(): game.gestures.choose(kind)

## Movement of the mouse or the stick, see walker.look.
func push(pixels: Vector2) -> void:
	pointer = (pointer+pixels*.55).limit_length(REACH)
	var now := 0
	if pointer.length()>=DEAD: now = posmod(roundi(Vector2.UP.angle_to(pointer)/(TAU/6.)),6)+1
	if now==chosen: return
	chosen = now
	if chosen: game.feel.say("touch",1.,40)

func _process(dt: float) -> void:
	if not on: return
	# The key may be let go while the pause listens instead of the forest.
	if not allowed():
		close()
		return
	_grow = move_toward(_grow,1.,dt/.12)
	scale = Vector2.ONE*lerpf(.86,1.,1.-pow(1.-_grow,3.))
	modulate.a = _grow
	queue_redraw()

func _draw() -> void:
	for i in range(1,Gestures.LIST.size()):
		var picked := i==chosen
		var mid := _way(i).angle()
		var far := OUTER+(10. if picked else 0.)
		var shape := PackedVector2Array()
		for k in 15: shape.append(MIDDLE+Vector2.from_angle(mid-.495+.99*k/14.)*far)
		for k in 15: shape.append(MIDDLE+Vector2.from_angle(mid+.47-.94*k/14.)*INNER)
		draw_colored_polygon(shape,Color("24524ef2") if picked else Color("0b1c20f4"))
		shape.append(shape[0])
		draw_polyline(shape,HUD.GOLD if picked else Color("9c855999"),2.4 if picked else 1.2,true)
		# What the polite one is waiting for.
		if i==game.courtier.wish(game.player) and not picked:
			draw_polyline(shape,Color(HUD.GOLD,.65+.35*sin(Time.get_ticks_msec()*.008)),3.4,true)
		var faint: bool = game.player.ghost and not Gestures.LIST[i].ghost
		_glyph(i,MIDDLE+_way(i)*122.+Vector2(0,-14),Color(HUD.GOLD if picked else HUD.MINT,.4 if faint else 1.))
	draw_circle(MIDDLE,INNER-7.,Color("0b1c20f4"))
	draw_arc(MIDDLE,INNER-7.,0,TAU,40,Color("9c855999"),1.2,true)
	if pointer.length()>6.: draw_circle(MIDDLE+pointer.limit_length(INNER-14.),3.5,HUD.GOLD)

func _glyph(i: int, p: Vector2, c: Color) -> void:
	match i:
		Gestures.Kind.CALL:
			# A hand that waves.
			draw_line(p+Vector2(0,13),p+Vector2(0,2),c,5.,true)
			for k in 4: draw_line(p+Vector2(-5+3.4*k,1),p+Vector2(-9+6*k,-11+absf(k-1.5)*2),c,2.6,true)
			for s in [-1.,1.]: draw_arc(p+Vector2(0,-2),17,PI*.5-s*(PI*.5+.35),PI*.5-s*(PI*.5-.25),6,c,1.6,true)
		Gestures.Kind.HUSH:
			# A face with a finger on the lips.
			draw_arc(p,12,PI*.5+.45,PI*2.5-.45,24,c,2.,true)
			for s in [-1.,1.]: draw_circle(p+Vector2(4.5*s,-4),1.8,c)
			draw_line(p+Vector2(0,1),p+Vector2(0,15),c,4.4,true)
			draw_circle(p+Vector2(0,1),2.2,c)
		Gestures.Kind.POINT:
			draw_line(p+Vector2(-14,2),p+Vector2(5,2),c,4.,true)
			draw_polyline([p+Vector2(1,-7),p+Vector2(12,2),p+Vector2(1,11)],c,2.6,true)
			draw_circle(p+Vector2(16,-9),2.4,c)
		Gestures.Kind.HARK:
			draw_arc(p+Vector2(-2,-2),9,-PI*.95,PI*.35,16,c,2.6,true)
			draw_arc(p+Vector2(-1,-1),4,-PI*.8,PI*.5,10,c,2.,true)
			draw_line(p+Vector2(2,6),p+Vector2(-3,12),c,2.6,true)
			for r in [6.,11.]: draw_arc(p+Vector2(8,-2),r,-.6,.6,8,c,1.7,true)
		Gestures.Kind.TEASE:
			draw_arc(p,12,0,TAU,26,c,2.,true)
			for s in [-1.,1.]: draw_circle(p+Vector2(4.5*s,-3.5),1.8,c)
			draw_line(p+Vector2(-6,3.5),p+Vector2(6,3.5),c,2.,true)
			draw_polyline([p+Vector2(-1,4),p+Vector2(-1,8),p+Vector2(2,10),p+Vector2(5,8),p+Vector2(5,4)],c,2.2,true)
		Gestures.Kind.DANCE:
			for x in [-7.,7.]:
				draw_circle(p+Vector2(x-2,9-.3*x),3.4,c)
				draw_line(p+Vector2(x+1,9-.3*x),p+Vector2(x+1,-9-.3*x),c,2.,true)
			draw_line(p+Vector2(-6,-7),p+Vector2(8,-11),c,3.,true)
