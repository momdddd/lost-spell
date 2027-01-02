extends RefCounted
## What the local mage got up to tonight. Ends in one silly title.
var mishaps := 0
var casts := 0
var shrieks := 0
var foiled := 0
var hugs := 0
var bows := 0
var huffs := 0
var lobs := 0
var slips := 0
var tripped := 0
var sneezed := 0
var snared := 0
var hatched := 0
var pebbles := 0
var quiet_time := 0.
var run_time := 0.
var walk_time := 0.
var high_jumps := 0

func watch(player, dt: float) -> void:
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
	if speed<.4 or player.ghost: return
	if player.quiet: quiet_time += dt
	elif speed>3.2: run_time += dt
	else: walk_time += dt

func title(won: bool, falls: int, spare: int) -> String:
	var moving := maxf(1.,quiet_time+run_time+walk_time)
	if hatched>=1: return "Вылупился вовремя"
	if sneezed>=1: return "Аллергия на монстров"
	if snared>=1: return "Паук со стажем"
	if tripped>=1: return "Уронил Слухача"
	if slips>=3: return "Король маслят"
	if shrieks>=3: return "Дирижёр грибного хора"
	if lobs>=2: return "Метатель друзей"
	if bows>=2: return "Душа общества"
	if huffs>=2: return "Невежа года"
	if hugs>=2: return "Лучший друг пня"
	if mishaps>=3: return "Ходячая осечка"
	if foiled>=2: return "Гроза Хапуна"
	if falls>=3: return "Любимец Слухача"
	if won and spare<=20: return "Успел в последний миг"
	if run_time/moving>.5: return "Топот на весь лес"
	if won and falls==0 and quiet_time/moving>.4: return "Шёпот в тапочках"
	if won and falls==0: return "Тень среди деревьев"
	if pebbles>=5: return "Камнепад"
	if casts>=8: return "Фейерверк на ножках"
	if won: return "Маг средней громкости"
	return "Почти дошёл"

func facts(player) -> String:
	return tr("Пройдено %d м   ·   Осечек %d из %d   ·   Разбужено крикунов %d") % [roundi(player.distance_walked),mishaps,casts,shrieks]
