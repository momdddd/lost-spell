extends SceneTree
## One look for every button, slider and field. Writes game/ui/theme.tres:
## godot --headless --path game --script ../tools/theme.gd
const CREAM := Color("fff0d0")
const GOLD := Color("eebc70")
const MINT := Color("8cf6dc")
const DARK := Color("0c2223")

## A thick lower edge makes a button look like a thing that can be pushed in.
func box(bg: Color, border: Color, lower := 3, left := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.border_width_bottom = lower
	s.set_corner_radius_all(9)
	s.content_margin_left = left
	s.content_margin_right = 8
	s.content_margin_top = 4+(3-lower)
	s.content_margin_bottom = 4+lower-1
	return s

func font(file: String) -> FontVariation:
	# The letters are kept inside the resource. A font that has to be imported
	# first would be missing when a fresh copy of the project is opened.
	var raw := FontFile.new()
	raw.data = FileAccess.get_file_as_bytes(file)
	raw.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var f := FontVariation.new()
	f.base_font = raw
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"):650}
	return f

func buttons(t: Theme, type: String, bright: bool, left := 8) -> void:
	var faces := {
		"normal":box(MINT,Color("4fb59d"),3,left),"hover":box(CREAM,Color("c9a878"),3,left),"pressed":box(GOLD,Color("a87b3c"),1,left),
	} if bright else {
		"normal":box(Color("163031"),Color("415b58"),3,left),"hover":box(Color("24524e"),MINT,3,left),"pressed":box(Color("1d403f"),GOLD,1,left),
	}
	faces.hover_pressed = faces.pressed
	faces.disabled = box(Color("10211fb0"),Color("2b3f3d"),1,left)
	var ring := box(Color.TRANSPARENT,GOLD,3,left)
	ring.set_border_width_all(2)
	ring.border_width_bottom = 3
	ring.draw_center = false
	faces.focus = ring
	for state in faces: t.set_stylebox(state,type,faces[state])
	for tone in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]: t.set_color(tone,type,DARK if bright else CREAM)
	t.set_color("font_disabled_color",type,Color("8a9c97"))

func _initialize() -> void:
	var words := font(ProjectSettings.globalize_path("res://").path_join("../tools/fonts/Nunito-latin.woff2"))
	words.fallbacks = [font(ProjectSettings.globalize_path("res://").path_join("../tools/fonts/Nunito-cyrillic.woff2"))]
	ResourceSaver.save(words,"res://ui/words.res")
	var t := Theme.new()
	t.default_font = load("res://ui/words.res")
	t.default_font_size = 16
	buttons(t,"Button",false)
	buttons(t,"OptionButton",false,12)
	for v in [["Primary",true,8],["Entry",false,22],["PrimaryEntry",true,22]]:
		t.set_type_variation(v[0],"Button")
		buttons(t,v[0],v[1],v[2])
	for state in ["normal","pressed","hover","hover_pressed","disabled"]: t.set_stylebox(state,"CheckBox",StyleBoxEmpty.new())
	var ring := box(Color.TRANSPARENT,GOLD,1)
	ring.draw_center = false
	t.set_stylebox("focus","CheckBox",ring)
	t.set_color("font_color","CheckBox",CREAM)
	for tone in ["font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]: t.set_color(tone,"CheckBox",MINT if tone.contains("hover") else CREAM)
	for state in [["slider",Color("213e42")],["grabber_area",MINT],["grabber_area_highlight",GOLD]]:
		var line := StyleBoxFlat.new()
		line.bg_color = state[1]
		line.set_corner_radius_all(4)
		line.content_margin_top = 4
		line.content_margin_bottom = 4
		t.set_stylebox(state[0],"HSlider",line)
	t.set_stylebox("focus","HSlider",ring)
	var field := box(Color("07151b"),Color("437170"),1,12)
	t.set_stylebox("normal","LineEdit",field)
	t.set_stylebox("read_only","LineEdit",box(Color("10211fb0"),Color("2b3f3d"),1,12))
	t.set_stylebox("focus","LineEdit",ring)
	t.set_color("font_color","LineEdit",CREAM)
	t.set_color("font_placeholder_color","LineEdit",Color("7f9692"))
	t.set_stylebox("panel","PopupMenu",box(Color("0b1a20"),Color("a38a61"),1))
	t.set_stylebox("hover","PopupMenu",box(Color("24524e"),MINT,1))
	t.set_color("font_color","PopupMenu",CREAM)
	t.set_color("font_hover_color","PopupMenu",CREAM)
	print("THEME ",error_string(ResourceSaver.save(t,"res://ui/theme.tres")))
	quit()
