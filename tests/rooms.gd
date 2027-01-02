extends SceneTree
## The list of rooms: what is believed from the network, and the room panel.
var g
var failed := false

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error("FAIL "+label)
	else: print("OK ",label)

func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.title.play.emit()
	g.open_fitting()
	var n = g.pair
	var w = n.finder
	check(not w.seeking and w.door==null,"nothing is open before the room panel")
	g.fitting.open_net()
	check(w.seeking and w.ears.size()>=1 and w.door==null,"the panel asks, but answers nobody")
	check(g.fitting.nobody.visible and not g.fitting.found[0].visible,"an empty list explains itself")
	var good := "LOST SPELL!|%d|%d|%s|%d|%d|%d"
	check(w.hear(good % [n.PROTOCOL,7,"*",2,1,2],"192.168.1.5"),"a room appears")
	check(not w.hear(good % [n.PROTOCOL,7,"*",2,1,2],"192.168.1.5"),"the same answer changes nothing")
	w.changed.emit()
	check(g.fitting.found[0].visible and g.fitting.found[0].text=="192.168.1.5   ·   2/6   ·   Гнилая топь, Кошмар","its line: "+g.fitting.found[0].text)
	check(not w.hear(good % [n.PROTOCOL,7,"*",2,1,2],"172.20.0.1") and w.list().size()==1 and w.list()[0].ip=="192.168.1.5","a virtual adapter does not replace the home one")
	w.hear(good % [n.PROTOCOL,9,"*",1,0,0],"172.20.0.1")
	check(w.hear(good % [n.PROTOCOL,9,"*",1,0,0],"192.168.1.9") and w.rooms[9].ip=="192.168.1.9","the home one replaces a virtual one")
	for bad in ["","LOST SPELL!","LOST SPELL!|1|2|*|3|4","LOST SPELL!|x|2|*|1|1|1","SPELL|1|2|*|1|1|1","LOST SPELL!|1|99999999999|*|1|1|1",good % [1,2,"8.8.8.8",1,1,1],good % [1,2,"[b]x[/b]",1,1,1]]:
		check(not w.hear(bad,"192.168.1.5"),"junk is ignored: "+bad)
	check(not w.hear(good % [n.PROTOCOL,11,"*",1,0,0],"8.8.8.8"),"strangers from outside are ignored")
	w.hear(good % [n.PROTOCOL,12,"10.0.0.4",500,77,-5],"10.0.0.4")
	check(w.rooms[12].mages==6 and w.rooms[12].place==g.Maps.LIST.size()-1 and w.rooms[12].level==0,"numbers stay in range")
	for i in 30: w.hear(good % [n.PROTOCOL,100+i,"*",1,0,0],"10.0.0.%d" % i)
	check(w.rooms.size()==8,"a flood does not grow the list")
	w.rooms.clear()
	w.hear(good % [n.PROTOCOL+1,3,"*",1,0,0],"192.168.1.5")
	w.hear(good % [n.PROTOCOL,4,"*",6,0,0],"192.168.1.6")
	w.changed.emit()
	check(g.fitting.found[0].disabled and g.fitting.found[0].text.ends_with("другая версия игры"),"another version is named")
	check(g.fitting.found[1].disabled,"a full room is closed")
	w.rooms[3].at -= 5000
	w.rooms[4].at -= 5000
	for i in 3: await process_frame
	check(w.rooms.is_empty() and g.fitting.nobody.visible,"silent rooms leave the list")
	check(n.local_address("192.168.0.3") and not n.local_address("8.8.8.8") and not n.local_address("172.32.0.1") and not n.local_address("*"),"only home addresses")
	check(n.from_home("::ffff:10.1.2.3") and not n.from_home("::ffff:8.8.8.8") and not n.from_home("2a00::1"),"the door knows strangers")
	g.fitting.ip.text = ""
	g.fitting.join()
	check(not n.active and g.fitting.status.text.begins_with("Впиши адрес"),"an empty address is explained")
	g.fitting.ip.text = "127.0.0.1"
	g.fitting.join()
	check(n.waiting and not w.seeking and g.fitting.create_button.disabled,"knocking")
	var end := Time.get_ticks_msec()+12000
	while n.active and Time.get_ticks_msec()<end: await process_frame
	check(not n.active and g.fitting.status.text.begins_with("На этом компьютере комнаты нет"),"the own address is explained")
	check(w.seeking and not g.fitting.join_button.disabled,"and the search goes on")
	check(g.fitting.net.visible and g.fitting.status.get_line_count()*23<=100,"the text fits")
	g.fitting.back()
	check(not w.seeking and w.ears.is_empty(),"leaving the panel ends the search")
	if not failed: print("PASS ROOMS")
	g.exit_walk(1 if failed else 0)
