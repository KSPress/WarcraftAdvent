extends Control

const ROW = [0,1,1,2,3,3,4,5,5,6]
const SIDE = [0,-1,1,0,-1,1,0,-1,1,0]
const GOLD = Color("#ffd26c")
const STEEL = Color("#878892")
const SHADOW = Color("#08080e")
var nodes = {}
var schools = []
var badges = []
var selected = ""
var active = ""
var font
var scale_unit = 1.0

func configure(ui,actor,choice,callback,preview=false):
	name = "TalentTree"
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size.y = 386
	mouse_filter = MOUSE_FILTER_PASS
	var book = ui.book
	var job = actor["class"]
	active = actor.kit.spec
	selected = choice
	schools = book.SCHOOL_ART[job]
	scale_unit = 1.75 if preview else 1.0
	font = ui.reading_font
	for lane in schools:
		badges.append(ui.services.school_icon(ui,actor,lane))
		var spells = book.class_kits[job][lane]
		for i in range(spells.size()):
			var spell = spells[i]
			var id = spell.id
			var parents = book.talent_parents(job,lane,i)
			var learned = book.ability_known(actor,id)
			var path = book.talent_path_problem(actor,lane,id)
			var reason = book.ability_lock(actor,id)
			var button = Button.new()
			button.name = "Talent_"+id
			button.flat = true
			button.mouse_filter = MOUSE_FILTER_PASS
			button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			button.accessibility_name = lane+" · "+spell.name
			button.tooltip_text = "%s · %d class points
%s
%s" % [spell.name,book.TALENT_LEVELS[i],spell.description,
				"Learned" if learned else reason if reason else path if path else book.coin_text(book.ability_cost(actor,id))]
			for style in ["normal","hover","pressed","focus","disabled"]:
				button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
			button.pressed.connect(callback.bind(id))
			for event in [button.mouse_entered,button.mouse_exited,button.focus_entered,button.focus_exited]:
				event.connect(queue_redraw)
			add_child(button)
			nodes[id] = {"button":button,"art":ui.texture(ui.spell_art(actor,spell)),"lane":lane,"i":i,
				"learned":learned,"open":not reason and not path,"parents":parents,"pos":Vector2.ZERO}
	resized.connect(queue_redraw)
	queue_redraw()

func caption(pos,value,points,color,limit):
	while points>8 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>limit: points-=1
	var start = pos+Vector2(-limit/2,points*.34)
	draw_string_outline(font,start,value,HORIZONTAL_ALIGNMENT_CENTER,limit,points,3,SHADOW)
	draw_string(font,start,value,HORIZONTAL_ALIGNMENT_CENTER,limit,points,color)

func _draw():
	if nodes.is_empty(): return
	var w = size.x/3
	var top = 73*scale_unit
	var step = (size.y-top-36*scale_unit)/6
	var r = minf(w*.197,step*.39)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0d1019"))
	for col in range(3):
		var x = w*(col+.5)
		var tint = [Color("#ac5125"),Color("#5553a1"),Color("#147682")][col]
		var lane = schools[col]
		draw_rect(Rect2(w*col,0,w,size.y),tint*Color(1,1,1,.14))
		for j in range(12):
			draw_circle(Vector2(x,size.y*.42),w*(.34+j*.062),Color(tint,.023))
		draw_texture_rect(badges[col],Rect2(x-w*.47,size.y*.36,w*.94,w*.94),false,Color(1,1,1,.14))
		var icon = 23*scale_unit
		draw_texture_rect(badges[col],Rect2(x-icon/2,2,icon,icon),false)
		caption(Vector2(x,33*scale_unit),lane,int(14*scale_unit),GOLD if lane==active else Color.WHITE,w-4)
	for node in nodes.values():
		var point = Vector2(w*(schools.find(node.lane)+.5+.245*SIDE[node.i]),top+step*ROW[node.i])
		node.pos = point
		var reach = minf(w*.24,step*.49)
		node.button.size = Vector2.ONE*reach*2
		node.button.position = point-Vector2.ONE*reach
	for node in nodes.values():
		for spell in node.parents:
			var parent = nodes[spell.id]
			var dir = parent.pos.direction_to(node.pos)
			var tip = node.pos-dir*(r+2)
			var color = GOLD if parent.learned else Color("#73747d")
			draw_line(parent.pos,tip,SHADOW,4,true)
			draw_line(parent.pos,tip,color,2,true)
			var base = tip-dir*r*.35
			var wing = dir.orthogonal()*r*.21
			draw_colored_polygon(PackedVector2Array([tip,base-wing,base+wing]),color)
	for id in nodes:
		var n = nodes[id]
		var point = n.pos
		var focus = selected==id or n.button.is_hovered() or n.button.has_focus()
		var color = Color.WHITE if focus else GOLD if n.learned else Color("#ffe5a2") if n.open else STEEL
		if n.learned or focus or n.open:
			for ring in range(6):
				draw_circle(point,r+ring*1.5,Color(GOLD,.09 if not focus else .16))
		var round_icon = SIDE[n.i]!=0
		var poly = PackedVector2Array()
		var uv = PackedVector2Array()
		for j in range(36 if round_icon else 8):
			var v = Vector2.from_angle(TAU*j/36) if round_icon else Vector2.from_angle(PI/8+TAU*j/8)/cos(PI/8)
			poly.append(point+v*r)
			uv.append((v+Vector2.ONE)/2)
		draw_colored_polygon(poly,Color.WHITE if n.learned or n.open or focus else Color(.43,.43,.47),uv,n.art)
		poly.append(poly[0])
		draw_polyline(poly,SHADOW,5,true)
		draw_polyline(poly,color,2.5,true)
		if n.i in [0,9]:
			for sign_x in [-1,1]:
				var gem = point+Vector2(sign_x*(r+3),0)
				draw_colored_polygon(PackedVector2Array([gem+Vector2(0,-5),gem+Vector2(4,0),gem+Vector2(0,5),gem-Vector2(4,0)]),color)
		if n.learned:
			draw_circle(point+Vector2(.74,.72)*r,r*.35,SHADOW)
			caption(point+Vector2(.74,.72)*r,"1",int(r*.68),GOLD,r*.72)
