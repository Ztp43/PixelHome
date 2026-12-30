extends Control
const Home = preload("res://home.gd")
const Plan=Home.Plan
const Builder=preload("res://ui/build_panel.gd")
var seasons=preload("res://rendering/seasons.gd").new()
var street=preload("res://rendering/street.gd").new()
var town=preload("res://ui/town.gd").new()
var entrance=preload("res://ui/entrance.gd").new()
var house=preload("res://rendering/house_renderer.gd").new()
var builder:Builder
const Stairs=preload("res://rendering/stairs.gd")
var floors=preload("res://ui/floor_panel.gd").new()
const SHEET = preload("res://art/furniture.png")
const HOUSE = preload("res://art/icon.png")
const Resident = preload("res://resident.gd")
const PERSON = preload("res://art/resident.png")
const Activities = preload("res://activities.gd")
const Journal = preload("res://journal.gd")
const BED = preload("res://art/sleep.png")
const TV = preload("res://art/aquarium.png")
const FRONT = preload("res://art/seat_front.png")
const INK = Color("483932")
const HAZEL = Color("987357")
const PAPER = Color("fffbed")
const LEAF = Color("326659")
const PALE = Color("dfebda")
const LINE = Color("dec9a2")
const HONEY = Color("ffcc76")
const BRICK = Color("ac4939")
const CARD = Vector2(108,163)
const ROOM_CENTER = Vector2(515,444)
const TABS = ["全部","家具","装饰","桌面"]
const STEP = 9
var home
var player: Resident
var action: Activities
var journal := Journal.new()
var under_mouse := -1
var strolling := true
var manual_test := false
var regular := SystemFont.new()
var bold := SystemFont.new()
var atlas: Image
var crop := {}
var buttons := {}
var zoom := 1.0
var pan := Vector2.ZERO
var mouse := Vector2(-1,-1)
var down := Vector2.ZERO
var panning := false
var pressed := -1
var selected := -1
var moving := false
var turn := 0
var grid := false
var tab := 0
var page := 0
var message := ""
var notice_id := 0
var help_open := false
var confirm_empty := false
var in_test := false
var hover := ""
var top_hits: Array = []
var scale_room: float:
	get: return 1.41*zoom
var origin: Vector2:
	get: return ROOM_CENTER+pan-Vector2(0,100)*scale_room

func _ready() -> void:
	in_test = "--test-ui" in OS.get_cmdline_user_args()
	home = Home.new("") if in_test else Home.new()
	player = Resident.new(home.items,home.plan)
	if home.level!=0:player.at=Vector2(home.plan.landing)+Vector2(.5,.5)
	seasons.update_calendar(Time.get_datetime_dict_from_system())
	house.tick(self,0)
	home.resident_cell=Vector2i(player.at.floor())
	fit_house()
	action = Activities.new(player)
	home.layout_changed.connect(func(_layout):action.cancel())
	home.layout_changed.connect(func(state):
		player.rebuild(state,home.plan)
		home.resident_cell=Vector2i(player.at.floor()))
	home.rewarded.connect(notify)
	regular.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans SC","SimHei","WenQuanYi Zen Hei","Droid Sans Fallback"])
	bold.font_names = regular.font_names
	bold.font_weight = 700
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	atlas = SHEET.get_image()
	for idx in range(Home.COUNT*4):
		var region = tile(idx)
		var cropped = atlas.get_region(region).get_used_rect()
		cropped.position += region.position
		crop[idx] = cropped
	if home.recovered: notify("主存档异常，已从备份恢复")
	if in_test: call_deferred("test_ui")
	queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and player!=null:
		entrance.cancel()
		if town.visible:town.stop()
		if not floors.in_flight():floors.walking_to=-1
		else:floors.cancel_ascent()
		if action.pending>=0:action.cancel()
		player.stop()
		panning=false
		if builder!=null:builder.dragging=false
		pressed=-1
		queue_redraw()

func _process(delta: float) -> void:
	if home!=null and not manual_test:
		house.tick(self,delta)
		seasons.tick(self,delta)
		if house.light_time==0:
			seasons.update_calendar(Time.get_datetime_dict_from_system())
			if home.book.refresh(Time.get_date_string_from_system()):queue_redraw()
	if town.visible:
		if not manual_test:town.tick(self,delta)
		return
	if seasons.visible or floors.visible or floors.choosing or journal.visible or help_open or confirm_empty or not strolling or manual_test: return
	tick_player(delta)

func tick_player(delta: float) -> void:
	var before := player.at
	var changed=floors.in_flight() or player.advance(delta)
	floors.tick(self,delta)
	if entrance.tick(self,delta):changed=true
	if town.visible:return
	home.resident_cell=Vector2i(player.at.floor())
	var arrived=action.tick(delta)
	if arrived>=0:
		if arrived in Activities.SEATS:home.award(1)
		elif arrived==1:home.award(2)
		elif arrived in Activities.BOOKS:home.award(3)
		elif arrived==5:home.award(4)
	if changed or action.active>=0:
		if (before!=player.at or floors.in_flight()) and not panning:
			# Keep the feet in the playable viewport when the room is zoomed in.
			var feet=player_feet()
			var safe=feet.clamp(Vector2(68,maxf(218,113+78*scale_room)),Vector2(956,757))
			pan+=(safe-feet)*minf(1.0,delta*12)
		queue_redraw()

func mode(walk: bool) -> void:
	floors.stop()
	action.cancel()
	player.stop()
	reset_interaction()
	strolling=walk
	home.resident_cell=Vector2i(player.at.floor())

func travel_to(at: Vector2) -> void:
	entrance.cancel()
	floors.stop()
	action.cancel()
	message=""
	var problem=player.go_to(unproject(at))
	if problem!="":notify(problem)
	queue_redraw()

func use_object(id: int) -> void:
	entrance.cancel()
	floors.stop()
	message=""
	var problem=action.start(id,home.items)
	if problem!="":notify(problem)
	queue_redraw()

func use_nearest() -> void:
	floors.stop()
	if entrance.approaching or entrance.returning:
		entrance.cancel()
		player.stop()
		queue_redraw()
		return
	if action.active>=0 or action.pending>=0:
		action.cancel()
		queue_redraw()
		return
	if entrance.nearby(self):
		entrance.leave(self)
		return
	var id=action.nearest(home.items)
	if id>=0:use_object(id)
	else:notify("走近家具按 E，或直接点击要使用的家具")

func attached() -> bool:
	return action.active==1 or action.active in Activities.SEATS

func scene_layer(sheet: Texture2D, id: int, frame_index: int) -> void:
	var base=pos(id,home.items[id],home.items)
	var dest=Rect2((base-Vector2(96,134)*scale_room).round(),(Vector2(192,192)*scale_room).round())
	draw_texture_rect_region(sheet,dest,Rect2(384*action.turn,384*frame_index,384,384),house.tint)

func draw_activity(id: int) -> void:
	var phase=action.elapsed
	if id==1:
		scene_layer(BED,id,int(fmod(phase,1.9)>.96))
		var head=project(action.anchor-Activities.FRONTS[action.turn]*.75,36)
		for i in range(2):
			var f=fmod(phase*.54+i*.5,1.0)
			var shift=Vector2(22+f*17,-12-f*32)*scale_room
			txt("z" if i==0 else "Z",head.x+shift.x,head.y+shift.y,roundi(15*scale_room),Color(0.19,0.31,0.44,1.0-f*.7),true)
	elif id==5:
		scene_layer(TV,id,floori(phase*5)%12)
	elif id in Activities.SEATS:
		var z=21 if id==6 else (17 if id in [8,33] else 18)
		var base=project(action.anchor+Activities.FRONTS[action.turn]*.055,z)
		var factor=1.12*scale_room
		var progress=clampf(phase/.26,0,1)
		base=(project(player.at)-Vector2(0,7*factor)).lerp(base,smoothstep(0,1,progress))
		base.y-=sin(progress*PI)*8*scale_room
		var frame_index=11+(2 if fmod(phase,3.1)>2.96 else int(fmod(phase,2)>1))
		var dst=Rect2((base-Vector2(20,55)*factor).round(),(Vector2(40,76)*factor).round())
		draw_texture_rect_region(PERSON,dst,Rect2(40*frame_index,76*player.facing,40,76))
		if id not in [8,33]:
			scene_layer(FRONT,id,{0:0,7:1,31:2,6:3}[id])

func draw_book() -> void:
	var anchor=project(player.at,69)
	draw_set_transform(anchor,0,Vector2.ONE*scale_room)
	panel(Rect2(-19,-14,38,24),PAPER,7,INK,1)
	for side in [-1,1]:
		var x=side*6
		draw_rect(Rect2(x-6,-8,12,12),LEAF)
		draw_rect(Rect2(x-5,-9,10,11),HONEY if side==1 and fmod(action.elapsed,2)>.9 else Color("ffebbc"))
		for line in range(3):draw_rect(Rect2(x-3,-7+line*3,6,1),HAZEL)
	draw_set_transform(Vector2.ZERO)

func draw_route() -> void:
	if player.route.is_empty():return
	var prev=project(player.at)
	var gap=13.0
	for next in player.route:
		var goal=project(next)
		var length=prev.distance_to(goal)
		while gap<length:
			var spot=prev.move_toward(goal,gap)
			draw_circle(spot,3.6,Color("496541cc"))
			draw_circle(spot,2.2,Color("fff5b9"))
			gap+=13
		gap-=length
		prev=goal
	draw_set_transform(prev,0,Vector2(1,0.55))
	draw_circle(Vector2.ZERO,15,Color("317451ad"))
	draw_arc(Vector2.ZERO,13,0,TAU,32,Color("fff9c8"),3.6,true)
	draw_circle(Vector2.ZERO,5,Color("ffe58e"))
	draw_set_transform(Vector2.ZERO)

func player_feet() -> Vector2:
	if entrance.progress>0:return entrance.feet(self)
	return Stairs.feet(self,home.plan,floors.progress) if floors.in_flight() else project(player.at)

func draw_player() -> void:
	draw_resident(player,player_feet(),1.12*scale_room)

func draw_resident(actor:Resident,feet:Vector2,size_px:float) -> void:
	draw_set_transform(feet,0,Vector2(size_px,size_px*.39))
	draw_circle(Vector2.ZERO,10.6,Color("56322e56"))
	draw_circle(Vector2.ZERO,7,Color("50302c42"))
	draw_set_transform(Vector2.ZERO)
	var src=Rect2(40*actor.frame,76*actor.facing,40,76)
	var dst=Rect2((feet-Vector2(20,70)*size_px).round(),(src.size*size_px).round())
	draw_texture_rect_region(PERSON,dst,src)

func notify(s: String) -> void:
	message = s
	notice_id += 1
	var n = notice_id
	queue_redraw()
	await get_tree().create_timer(2.4).timeout
	if n==notice_id:
		message = ""
		queue_redraw()

func tile(idx: int) -> Rect2i:
	return Rect2i(idx%8*384,floori(idx/8.0)*384,384,384)

func txt(t: String, x: float, y: float, s:=18, c:=INK, heavy:=false, w:=0.0) -> void:
	var font = bold if heavy else regular
	var start = x
	if w>0: start += (w-font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x)*0.5
	draw_string(font,Vector2(round(start),round(y)),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)

func panel(r: Rect2,c: Color,radius:=12,edge:=Color.TRANSPARENT,width:=0,shadow:=0) -> void:
	var box = StyleBoxFlat.new()
	box.bg_color = c
	box.set_corner_radius_all(radius)
	box.border_color = edge
	box.set_border_width_all(width)
	if shadow>0:
		box.shadow_size = shadow
		box.shadow_offset = Vector2(0,shadow*0.65)
		box.shadow_color = Color("61391c28")
	draw_style_box(box,r)

func mark(x: float,y: float,c: Color) -> void:
	draw_polyline(PackedVector2Array([Vector2(x-5,y),Vector2(x-1,y+4),Vector2(x+6,y-4)]),c,2.6,true)

func symbol(k: String,o: Vector2,c: Color) -> void:
	var x=o.x
	var y=o.y
	match k:
		"undo","redo","spin":
			var d=1 if k=="undo" else -1
			for j in range(2):
				draw_line(o+Vector2(-10*d,-5),o+Vector2(-4*d,-5+(6 if j else -6)),c,2.8,true)
			draw_line(o+Vector2(-10*d,-5),o+Vector2(4*d,-5),c,2.8,true)
			draw_arc(o+Vector2(4*d,2),7,-PI/2,-PI/2+PI*d,20,c,2.8,true)
			draw_line(o+Vector2(4*d,9),o+Vector2(-5*d,9),c,2.8,true)
		"grid":
			for i in range(4):
				var q=o+Vector2(i%2*12-10,floor(i/2.0)*12-10)
				draw_rect(Rect2(q,Vector2(8,8)),c,false,2)
		"minus","plus":
			draw_line(o-Vector2(8,0),o+Vector2(8,0),c,3,true)
			if k=="plus":draw_line(o-Vector2(0,8),o+Vector2(0,8),c,3,true)
		"prev","next":
			var d=1 if k=="prev" else -1
			draw_polyline(PackedVector2Array([o+Vector2(4*d,-8),o+Vector2(-4*d,0),o+Vector2(4*d,8)]),c,3,true)
		"help": txt("?",x-13,y+8,24,c,true,26)
		"box":
			panel(Rect2(x-14,y-8,28,20),Color("cb8450"),3,c,2)
			panel(Rect2(x-16,y-12,32,9),Color("efb76e"),2,c,2)
			panel(Rect2(x-4,y-5,8,9),HONEY,1,c,2)
		"close":
			for d in [-1,1]:draw_line(o+Vector2(-7,7*d),o+Vector2(7,-7*d),c,2.6,true)

func btn(key: String, r: Rect2, title: String="", enabled:=true, active:=false, icon: String="") -> void:
	var on = key==hover and enabled
	var fill = LEAF if active else (Color("ffe3a2") if on else PAPER)
	var fg = PAPER if active else (INK if enabled else Color("bcab92"))
	panel(r,fill,11,Color("244e44") if active else (HAZEL if on else LINE),2,3 if enabled else 0)
	if active:
		draw_line(r.position+Vector2(10,4),r.position+Vector2(r.size.x-10,4),Color("ffffff34"),2)
	if key=="build":
		panel(r,Color("f6c26c") if not on else HONEY,11,Color("b67e45"),2,2)
	if enabled: buttons[key] = r
	if icon!="": symbol(icon,r.get_center(),fg)
	if title!="": txt(title,r.position.x,r.get_center().y+6,17,fg,true,r.size.x)

func background() -> void:
	if builder!=null and not builder.overview:
		seasons.background(self)
	else:
		street.render(self)

func project(uv: Vector2, z:=0.0) -> Vector2:
	return origin+Vector2((uv.x-uv.y)*32,(uv.x+uv.y)*16-z)*scale_room

func unproject(at: Vector2) -> Vector2:
	var t=(at-origin)/scale_room
	return Vector2(t.y/32+t.x/64,t.y/32-t.x/64)

func pos(id: int, row: Array, state: Array) -> Vector2:
	match Home.type_of(id):
		2:
			var base=state[row[0]]
			var uv=Home.rect(row[0],base)
			var offset=0.0 if uv.size==Vector2i.ONE else row[1]-0.5
			var dir=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP][base[2]]
			var mid=Vector2(uv.position)+Vector2(uv.size)*0.5
			return project(mid+dir*offset,Home.TABLES[row[0]])
		3:
			return project(Plan.midpoint(Plan.hanging(row)),Home.HEIGHT[row[-1]])
	var bounds=Home.rect(id,row)
	return project(Vector2(bounds.position)+Vector2(bounds.size)*0.5)

func diamond(r: Rect2i,c: Color,border: Color,z:=0.0) -> void:
	var a=Vector2(r.position)
	var b=Vector2(r.end)
	var pts=PackedVector2Array([project(a,z),project(Vector2(b.x,a.y),z),project(b,z),project(Vector2(a.x,b.y),z),project(a,z)])
	draw_colored_polygon(pts,c)
	if border.a>0: draw_polyline(pts,border,2.0,true)

func sprite_at(id: int,row: Array,state: Array,ghost: bool,valid: bool,hilite: bool,opacity:=1.0,in_front:=false) -> void:
	var idx=id*4+row[2]
	var anchor=pos(id,row,state)
	var area=Rect2(crop[idx])
	var factor=scale_room*.5
	if Home.type_of(id)==3 and id in [22,24]:factor*=.60
	var corner=anchor+(area.position-Vector2(tile(idx).position)-Vector2(192,268))*factor
	var dst=Rect2(corner.round(),(area.size*factor).round())
	if hilite:
		draw_arc(anchor-Vector2(0,3),8,0,TAU,20,HONEY,2,true)
		var box=dst.grow(4)
		for u in [-1,1]:
			for v in [-1,1]:
				var a=box.get_center()+box.size*Vector2(u,v)*0.5
				draw_polyline(PackedVector2Array([a-Vector2(10*u,0),a,a-Vector2(0,10*v)]),Color("fff9af"),3,true)
	var tint=Color.WHITE
	if ghost: tint=Color(1,1,1,0.82) if valid else Color(1,0.49,0.45,0.74)
	elif in_front and strolling and Home.type_of(id)==0 and id!=action.active:
		# Keep the resident visible when a tall object is between them and the camera.
		var face=player_feet()-Vector2(0,35*scale_room)
		if dst.has_point(face):
			var px=area.position+(face-dst.position)*area.size/dst.size
			if atlas.get_pixelv(Vector2i(px)).a>.5:
				tint.a=.52
	tint*=house.tint
	tint.a*=opacity
	draw_texture_rect_region(SHEET,dst,area,tint)
	if not ghost: top_hits.append([id,dst,area])

func pick(at: Vector2) -> int:
	for k in range(top_hits.size()-1,-1,-1):
		var info=top_hits[k]
		if info[0]==Home.ENTRY:
			if strolling and entrance.hit(self,info[1],at):return Home.ENTRY
			continue
		if info[0]==Home.STAIR:
			if strolling and Stairs.hit(self,home.plan,at):return Home.STAIR
			continue
		if not info[1].has_point(at): continue
		var pixel=info[2].position+(at-info[1].position)*info[2].size/info[1].size
		if atlas.get_pixelv(Vector2i(pixel)).a>0.2: return info[0]
	return -1

func candidate(at: Vector2) -> Array:
	var uv=unproject(at)
	var d=Home.dims(selected,turn)
	match Home.type_of(selected):
		2:
			var best: Array=[]
			var dist=43.0
			for base in Home.TABLES:
				if home.items[base]==null:continue
				for slot in range(Home.dims(base,0).x):
					var test=[base,slot,turn]
					var gap=pos(selected,test,home.items).distance_to(at)/scale_room
					if gap<dist:
						dist=gap
						best=test
			return best
		3:
			var best=[]
			var dist=26.0*scale_room
			for e in home.plan.segments():
				if not home.plan.hangable(e):continue
				for z in Home.HEIGHT.size():
					var row=Plan.anchor(e,z)
					var gap=pos(selected,row,home.items).distance_to(at)
					if gap<dist:
						best=row
						dist=gap
			return best
	var topleft=Vector2i((uv-Vector2(d)*.5).round())
	return [topleft.x,topleft.y,turn]

func bad_reason(row: Array) -> String:
	if row.is_empty():
		return "请移到桌面亮点上" if Home.type_of(selected)==2 else "请移到墙上的挂点"
	return home.placement_error(selected,row)

func room_view() -> void:
	top_hits.clear()
	var plan=home.plan if builder==null else builder.session.plan
	var state: Array=home.items if builder==null else builder.session.items
	house.cutaway=builder!=null and not builder.overview and builder.KEYS[builder.tool] not in ["paper","hang"]
	var row: Array=[]
	var valid=false
	var previewing=moving and on_stage(mouse)
	var kind=Home.type_of(selected)
	if previewing:
		row=candidate(mouse)
		valid=bad_reason(row)==""
		if valid:
			state=home.items.duplicate()
			state[selected]=row
	house.ground(self,plan,(grid or (previewing and kind<=1)) if builder==null else not builder.overview)
	var order=home.ordered(state,player.footprint() if strolling and not attached() and not floors.in_flight() else Rect2(),plan.stair_rect())
	for id in order:
		if id>=Home.ACTOR: continue
		if Home.type_of(id)==1:
			sprite_at(id,state[id],state,id==selected and previewing and valid,true,selected==id and not moving)
	for id in order:
		if id>=Home.ACTOR: continue
		if Home.type_of(id)==0:
			var footprint=Home.rect(id,state[id])
			var center=project(Vector2(footprint.position)+Vector2(footprint.size)*.5)
			house.glow(self,center+Vector2(5,5)*scale_room,Vector2(102,52)*maxf(1,footprint.size.length()*.53),Color("61341969"))
			diamond(footprint,Color("61391935"),Color.TRANSPARENT,-2)
	if plan.landing!=null and not plan.has_stairs():
		top_hits.append([Home.STAIR])
		diamond(Rect2i(plan.landing,Vector2i.ONE),Color("825639"),HONEY)
		var entrance=project(Vector2(plan.landing)+Vector2(.5,.5))
		txt("F",entrance.x-15,entrance.y+6,16,PAPER,true,30)
	if strolling:draw_route()
	if previewing and kind<=1:
		diamond(Home.rect(selected,row),Color("73e598a0") if valid else Color("fb68599f"),LEAF if valid else BRICK,1)
	elif selected!=-1 and not moving and kind<=1 and state[selected]!=null:
		diamond(Home.rect(selected,state[selected]),Color("ffed8f55"),Color("ffffb1"))
	house.paint(self,plan,state,order,valid)
	if builder!=null:
		builder.overlay(self)
		return
	if action.active in Activities.BOOKS:draw_book()
	if strolling and not journal.visible and not floors.in_flight() and on_stage(mouse):
		var pointed=pick(mouse)
		if pointed==Home.ENTRY:
			var cap=project(Plan.midpoint(home.plan.entrance),124)
			var tip=Vector2(clampf(cap.x-90,12,830),maxf(96,cap.y-47))
			panel(Rect2(tip,Vector2(180,37)),LEAF,12,PAPER,1,3)
			txt("入户门  ·  去溪桥镇",tip.x,tip.y+25,16,PAPER,true,180)
		elif pointed==Home.STAIR:
			var tip=Vector2(clampf(mouse.x-69,12,872),maxf(96,mouse.y-59))
			panel(Rect2(tip,Vector2(138,37)),LEAF,12,PAPER,1,3)
			txt("上下楼  ·  F",tip.x,tip.y+25,16,PAPER,true,138)
		elif Activities.ACTIONS.has(pointed):
			var label="结束互动" if pointed==action.active or pointed==action.pending else Activities.ACTIONS[pointed]
			var tip=Vector2(clampf(mouse.x-93,12,818),maxf(96,mouse.y-59))
			panel(Rect2(tip,Vector2(186,37)),LEAF,12,PAPER,1,3)
			txt(Home.NAMES[pointed]+" · "+label,tip.x,tip.y+25,16,PAPER,true,186)
	if moving and kind in [2,3]:
		var spots: Array=[]
		if kind==2:
			for base in Home.TABLES:
				if home.items[base]!=null:
					for j in range(Home.dims(base,0).x): spots.append([base,j,turn])
		else:
			for e in home.plan.segments():
				if home.plan.hangable(e):spots.append(Plan.anchor(e,1))
		for spot in spots:
			if home.reason(selected,spot)!="":continue
			var pt=pos(selected,spot,home.items)
			draw_circle(pt,8,LEAF);draw_circle(pt,5,HONEY)
	if previewing and not valid:
		if not row.is_empty(): sprite_at(selected,row,home.items,true,false,false)
		else: thumbnail(selected,Rect2(mouse-Vector2(27,56),Vector2(54,54)),Color(1,.65,.6,.9))
		var warning=bad_reason(row)
		var x=clampf(mouse.x-132,12,739)
		var y=clampf(mouse.y+30,96,760)
		panel(Rect2(x,y,264,39),BRICK,10)
		txt(warning,x,y+26,17,PAPER,true,264)

func thumbnail(id: int,r: Rect2,col:=Color.WHITE) -> void:
	var src=Rect2(crop[id*4])
	var s=minf(minf(r.size.x/src.size.x,r.size.y/src.size.y),2.1)
	var sz=(src.size*s).round()
	draw_texture_rect_region(SHEET,Rect2((r.get_center()-sz*0.5).round(),sz),src,col)

func filtered() -> Array:
	var out=[]
	for id in range(Home.COUNT):
		if not home.book.is_owned(id):continue
		var furn=id<=11 or id in [31,33,35]
		if tab==0 or (tab==1 and furn) or (tab==2 and not furn and Home.type_of(id)!=2) or (tab==3 and Home.type_of(id)==2):
			out.append(id)
	return out

func sidebar(title:String,badge:String) -> void:
	panel(Rect2(1030,26,384,848),Color("c69762"),25,INK,2,6)
	panel(Rect2(1030,22,384,848),PAPER,25,Color("845e44"),2)
	panel(Rect2(1031,23,382,73),LEAF,23)
	draw_rect(Rect2(1031,64,382,31),LEAF)
	draw_line(Vector2(1031,95),Vector2(1413,95),Color("dbab5a"),4)
	if title=="家具仓库":symbol("box",Vector2(1071,59),INK)
	else:draw_texture_rect(HOUSE,Rect2(1041,30,62,62),false)
	txt(title,1103,69,25,PAPER,true)
	panel(Rect2(1260,40,132,36),Color("234f47"),14,Color("548376"),1)
	txt(badge,1260,65,16,Color("ffe3a2"),true,132)
	for p in [Vector2(1042,82),Vector2(1401,82)]:
		draw_circle(p,3,Color("d2a05b"))
		draw_circle(p-Vector2(.5,.5),1.8,HONEY)

func warehouse() -> void:
	sidebar("家具仓库","%d / %d 已摆"%[Home.COUNT-home.items.count(null),home.book.total()])
	for i in range(4):
		btn("tab"+str(i),Rect2(1051+87*i,110,81,43),TABS[i],true,tab==i)
	var list=filtered()
	var pages=ceili(list.size()/float(STEP))
	for j in range(STEP):
		var idx=page*STEP+j
		if idx>=list.size(): break
		var id=list[idx]
		var key="item"+str(id)
		var r=Rect2(Vector2(1050+(j%3)*118,173+floori(j/3.0)*175),CARD)
		buttons[key]=r
		var placed=home.items[id]!=null
		var other=home.item_level(id)
		var active=selected==id
		var edge=LEAF if active else (Color("ba7e43") if key==hover else LINE)
		panel(r,Color("e3edcf") if active else (Color("ffebbf") if key==hover else Color("fff3d9")),15,edge,3 if active else 2)
		var at=r.position
		if placed:
			draw_circle(at+Vector2(90,18),10,LEAF)
			mark(at.x+90,at.y+18,PAPER)
		if not placed and other>=0:
			panel(Rect2(at+Vector2(40,3),Vector2(65,24)),Color("eac793"),9)
			txt(Home.LEVELS[other],at.x+40,at.y+20,13,INK,true,65)
		var mid=at+Vector2(54,105)
		draw_line(at+Vector2(12,118),at+Vector2(96,118),Color("a886553f"),1.2)
		draw_set_transform(mid,0,Vector2(1,.25))
		draw_circle(Vector2.ZERO,29,Color("98754624"))
		draw_set_transform(Vector2.ZERO)
		thumbnail(id,Rect2(at+Vector2(10,27),Vector2(88,87)))
		txt(Home.NAMES[id],at.x,at.y+141,16,INK,true,108)
	btn("prev",Rect2(1082,712,52,42),"",page>0,false,"prev")
	btn("next",Rect2(1310,712,52,42),"",page+1<pages,false,"next")
	txt("%d   /   %d"%[page+1,pages],1134,741,20,INK,true,176)
	draw_line(Vector2(1053,777),Vector2(1391,777),LINE,1.5)
	draw_circle(Vector2(1070,818),14,Color("b77b32"))
	draw_circle(Vector2(1070,817),12,HONEY)
	draw_circle(Vector2(1070,817),8,Color("df9533"))
	txt("金",1056,822,13,PAPER,true,28)
	txt(str(home.book.money),1093,825,20,INK,true)
	btn("journal",Rect2(1162,794,229,50),"手册  J    ·    今日 %d / 5"%home.book.completed.size(),true,true)

func hud() -> void:
	panel(Rect2(22,12,272,87),PAPER,18,LINE,2,3)
	draw_texture_rect(HOUSE,Rect2(25,17,75,75),false)
	txt("像素家园",105,51,24,INK,true)
	panel(Rect2(215,27,67,30),PALE,11)
	txt("%d 格"%home.plan.tiles.size(),215,48,14,LEAF,true,67)
	var status="%s  %02d:%02d  ·  已保存"%[house.phase,house.minute/60,house.minute%60]
	if home.locked:status="存档异常 · 只读保护"
	elif not home.saved:status="保存失败 · 请检查目录"
	draw_circle(Vector2(110,75),6,HONEY if home.saved else BRICK)
	if house.night>.6:draw_circle(Vector2(113,73),5,PAPER)
	txt(status,125,81,14,LEAF if home.saved else BRICK,true)
	btn("walk",Rect2(305,34,97,48),"漫步",true,strolling)
	btn("edit",Rect2(410,34,97,48),"布置",true,not strolling)
	btn("build",Rect2(515,34,112,48),"建造  B",not home.locked)
	btn("empty",Rect2(639,34,122,48),"收纳本层",home.items.count(null)<Home.COUNT)
	for j in range(4):
		var key=["undo","redo","grid","help"][j]
		var enabled=[not home.past.is_empty(),not home.future.is_empty(),true,true][j]
		btn(key,Rect2(775+j*58,34,49,48),"",enabled,key=="grid" and grid,key)
		if hover==key and not moving:
			panel(Rect2(756+j*58,88,88,29),INK,9)
			txt(["撤销","重做","网格","操作说明"][j],756+j*58,108,15,PAPER,false,88)
	panel(Rect2(30,805,971,68),PAPER,21,Color("aa835e"),2,4)
	btn("minus",Rect2(44,817,46,43),"",zoom>.11,false,"minus")
	btn("reset",Rect2(96,817,90,43),str(roundi(zoom*100))+"%")
	btn("plus",Rect2(192,817,46,43),"",zoom<1.89,false,"plus")
	draw_line(Vector2(258,819),Vector2(258,858),LINE,2)
	if strolling and (action.active>=0 or action.pending>=0):
		txt(action.status(),284,846,20,LEAF,true)
		txt("WASD 移动  ·  点击地面离开",504,845,16,HAZEL,false,302)
		btn("leave",Rect2(818,817,164,43),"结束互动  E" if action.active>=0 else "停止前往  E")
	elif strolling:
		for i in range(4):
			var letter="WASD"[i]
			var held=player.keys.has([KEY_W,KEY_A,KEY_S,KEY_D][i])
			panel(Rect2(280+i*37,822,32,33),LEAF if held else PALE,7,LEAF,1)
			txt(letter,280+i*37,845,17,PAPER if held else LEAF,true,32)
		txt("移动",436,846,18,INK,true)
		var hint="点地行走  ·  点家具或按 E 互动  ·  Tab 布置"
		if entrance.approaching:hint="前往溪桥镇  ·  按 Esc 或右键取消"
		elif entrance.nearby(self):hint="入户门  ·  按 E 出门去溪桥镇"
		txt(hint,487,846,17,HAZEL,false,499)
	elif selected<0:
		txt("拖动家具布置小屋",282,846,19,INK,true)
		txt("滚轮缩放   ·   右键拖动画面   ·   点击家具编辑",477,845,17,HAZEL,false,501)
	else:
		txt(Home.NAMES[selected],280,846,19,LEAF,true)
		var other=home.item_level(selected)
		txt(("从"+Home.LEVELS[other]+"搬入") if other>=0 and other!=home.level else ("点击落位" if moving else "已选中"),398,845,15,HAZEL)
		btn("spin",Rect2(526,817,111,43),"旋转  R",Home.type_of(selected)!=3)
		btn("store",Rect2(645,817,118,43),"收纳  Del",home.items[selected]!=null)
		btn("cancel",Rect2(773,817,141,43),"取消  Esc")
		btn("focus",Rect2(923,817,61,43),"定位",home.items[selected]!=null)
	if message!="":
		panel(Rect2(302,719,429,52),INK,18,INK,1,5)
		txt(message,302,752,18,PAPER,true,429)

func empty_dialog() -> void:
	draw_rect(Rect2(0,0,1440,900),Color("33201b87"))
	buttons.clear()
	panel(Rect2(466,307,508,278),PAPER,24,INK,3,8)
	txt("要收起本层家具吗？",466,372,27,INK,true,508)
	txt("本层家具将放回共享仓库，其他楼层保持原样。",466,424,18,HAZEL,false,508)
	btn("keep",Rect2(529,484,175,55),"保留布置")
	btn("accept",Rect2(736,484,175,55),"全部收纳",true,true)

func help_screen() -> void:
	draw_rect(Rect2(0,0,1440,900),Color("33201b87"))
	buttons.clear()
	panel(Rect2(384,166,672,568),PAPER,27,INK,3,8)
	txt("在小屋里走走",432,237,28,INK,true)
	btn("close",Rect2(975,196,47,46),"",true,false,"close")
	var lines=[
		["漫步","WASD 移动，或左键点地面、地毯自动绕路。"],
		["小镇","点一楼入户门或靠近按 E 出门，M 快速往返。"],
		["互动","点座椅、床、书柜或电视。E 使用附近家具或起身。"],
		["家园手册","按 J 查看日常、购买、手作和图鉴。"],
		["布置","按 Tab 切换模式。选仓库物品自动进入布置。"],
		["调整位置","R 旋转，Esc 或右键取消，Del 收纳。"],
		["楼层","点击台阶或按 F 选楼层，沿墙移梯可按 R 换向。"],
		["地毯与墙饰","地毯可铺在家具下，挂画要避开窗户。"],
		["调整视野","滚轮缩放，右键拖动画面，点击百分比复位。"],
		["修改布局","Ctrl + Z 撤销，Ctrl + Y 重做，G 切换网格。"],
		["建造","B 进入建造。拖动扩建或砌墙，确认后统一结算。"]]
	for i in range(lines.size()):
		var y=280+33*i
		txt(lines[i][0],432,y,18,LEAF,true)
		txt(lines[i][1],565,y,17,INK)
	draw_line(Vector2(430,633),Vector2(1010,633),LINE,1)
	txt("像素家园   v0.5.0     ·     离线版     ·     Godot 4.8",384,686,17,HAZEL,false,672)

func _draw() -> void:
	buttons.clear()
	if town.visible:
		town.render(self)
		if journal.visible:journal.render(self)
		return
	background()
	room_view()
	if builder!=null:
		builder.render(self)
		return
	hud()
	warehouse()
	floors.chip(self)
	seasons.chip(self)
	town.chip(self)
	if seasons.visible:
		seasons.render(self)
		return
	if floors.visible or floors.choosing:
		floors.render(self)
		return
	if help_open: help_screen()
	if confirm_empty: empty_dialog()
	if journal.visible: journal.render(self)

func key_at(at: Vector2) -> String:
	for k in buttons:
		if buttons[k].has_point(at): return k
	return ""

func on_stage(at: Vector2) -> bool:
	return Rect2(0,94,1020,707).has_point(at)

func reset_interaction() -> void:
	entrance.cancel()
	floors.stop()
	selected=-1
	pressed=-1
	moving=false
	panning=false
	message=""
	queue_redraw()

func choose(id: int,move: bool) -> void:
	if strolling: mode(false)
	selected=id
	turn=0 if home.items[id]==null else home.items[id][2]
	moving=move
	message=""
	queue_redraw()

func rotate_piece() -> void:
	if selected<0 or Home.type_of(selected)==3:return
	turn=(turn+1)%4
	if moving:
		queue_redraw()
		return
	var test=home.items[selected].duplicate()
	test[2]=turn
	var warning=home.placement_error(selected,test)
	if warning!="":
		turn=home.items[selected][2]
		notify(warning)
	else:
		home.place(selected,test)
	queue_redraw()

func drop(at: Vector2) -> void:
	if selected<0:return
	var row=candidate(at)
	var error=bad_reason(row)
	if error!="":
		notify(error)
		return
	home.place(selected,row)
	moving=false
	turn=row[2]
	queue_redraw()

func view_plan():
	return home.plan if builder==null else builder.session.plan

func fit_house() -> void:
	var plan=view_plan()
	var lo=Vector2(INF,INF)
	var hi=-lo
	for p in plan.tiles:
		var mid=Vector2((p.x-p.y)*32,(p.x+p.y+1)*16)
		lo=lo.min(mid-Vector2(37,152))
		hi=hi.max(mid+Vector2(37,34))
	var extent=hi-lo
	# Leave a visible pavement around the house. Keep the construction workspace.
	var frame=Vector2(963,674) if builder!=null else Vector2(818,580)
	zoom=clampf(minf(frame.x/extent.x,frame.y/extent.y)/1.41,.12,1.32 if home.level!=0 else .87)
	if builder!=null:zoom=minf(zoom,.98)*.74 if builder.tool==0 else zoom*.93
	pan=(Vector2(0,100)-(hi+lo)*.5)*scale_room
	queue_redraw()

func move_camera(amount:Vector2) -> void:
	var bounds=view_plan().bounds
	var mid=Vector2(bounds.position)+Vector2(bounds.size)*.5
	var center=Vector2(0,100)-Vector2((mid.x-mid.y)*32,(mid.x+mid.y)*16)
	var radius=(bounds.size.x+bounds.size.y)*.5
	var limit=Vector2(32*radius+190,16*radius+180)
	pan=(pan+amount).clamp((center-limit)*scale_room,(center+limit)*scale_room)
	queue_redraw()

func change_zoom(amount: float) -> void:
	var pivot=mouse if on_stage(mouse) else ROOM_CENTER
	var before=unproject(pivot)
	zoom=clampf(zoom+amount,.1,1.9)
	move_camera(pivot-project(before))

func trigger(k: String) -> void:
	if journal.visible:
		journal.event(self,k)
		if town.visible and not journal.visible:
			if k=="dismiss":
				buttons.clear()
				hover=""
			else:town.close(self)
		return
	if k.begins_with("item"):
		choose(k.substr(4).to_int(),true)
		pressed=selected
	elif k.begins_with("tab"):
		tab=k.substr(3).to_int()
		page=0
	else:
		match k:
			"town":town.open(self)
			"floors":floors.open(self)
			"season":
				mode(true)
				seasons.visible=true
			"build":
				if home.locked:
					notify("存档处于只读保护")
					return
				mode(false)
				builder=Builder.new(home)
				fit_house()
			"journal":journal.open(self)
			"leave":use_nearest()
			"walk": mode(true)
			"edit": mode(false)
			"prev": page=maxi(page-1,0)
			"next": page=mini(page+1,ceili(filtered().size()/float(STEP))-1)
			"grid": grid=not grid
			"empty":
				action.cancel()
				player.stop()
				reset_interaction()
				confirm_empty=true
			"keep": confirm_empty=false
			"accept":
				confirm_empty=false
				if home.store_all():notify("家具已全部收纳，可按 Ctrl + Z 撤销")
				elif home.locked:notify("存档处于只读保护")
			"help","close":
				action.cancel()
				player.stop()
				reset_interaction()
				help_open=not help_open
			"plus": change_zoom(.1)
			"minus": change_zoom(-.1)
			"reset":fit_house()
			"spin": rotate_piece()
			"cancel": reset_interaction()
			"focus":
				if selected>=0 and home.items[selected]!=null:
					pan=Vector2.ZERO
					pan=(ROOM_CENTER-pos(selected,home.items[selected],home.items))
					moving=false
			"store":
				if selected>=0 and home.items[selected]!=null:
					var n=home.children(selected).size()
					if home.store(selected):
						reset_interaction()
						notify("已收纳家具和 %d 件桌面物品"%n if n>0 else "已收回仓库")
					elif home.locked:notify("存档处于只读保护")
			"undo","redo":
				reset_interaction()
				if home.undo(k=="redo"):notify("已重做" if k=="redo" else "已撤销")
	queue_redraw()

func _input(e: InputEvent) -> void:
	if home==null: return
	if floors.in_flight():
		if (e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE) or (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT):
			floors.cancel_ascent()
		return
	if seasons.visible:
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:seasons.visible=false
		if e is InputEventMouse:
			mouse=e.position
			hover=key_at(mouse)
			if e is InputEventMouseButton and e.pressed:
				if e.button_index==MOUSE_BUTTON_RIGHT:seasons.visible=false
				elif e.button_index==MOUSE_BUTTON_LEFT:
					if hover=="close":seasons.visible=false
					elif hover=="auto":seasons.set_preview(-1,self)
					elif hover.begins_with("scene"):seasons.set_preview(hover.substr(5).to_int(),self)
		queue_redraw()
		return
	if floors.visible or floors.choosing:
		floors.input(self,e)
		return
	if builder!=null:
		builder.input(self,e)
		return
	if journal.visible:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_J]:
			trigger("dismiss")
		if e is InputEventMouse:
			mouse=e.position
			hover=key_at(mouse)
			mouse_default_cursor_shape=CURSOR_POINTING_HAND if hover!="" else CURSOR_ARROW
			if e is InputEventMouseButton and e.pressed:
				if e.button_index==MOUSE_BUTTON_LEFT and hover!="": trigger(hover)
				if e.button_index==MOUSE_BUTTON_RIGHT: trigger("dismiss")
			queue_redraw()
		return
	if town.visible:
		town.input(self,e)
		return
	if e is InputEventKey:
		var key=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if key in Resident.MOVE_KEYS:
			if not e.pressed:
				player.key(key,false)
			elif not e.echo and not help_open and not confirm_empty and pressed<0 and not e.ctrl_pressed and not e.alt_pressed:
				if not strolling:mode(true)
				entrance.cancel()
				floors.stop()
				action.cancel()
				player.key(key,true)
				message=""
			queue_redraw()
			return
	if e is InputEventKey and e.pressed and not e.echo:
		if confirm_empty:
			if e.keycode==KEY_ESCAPE:trigger("keep")
			return
		if e.keycode in [KEY_F1,KEY_ESCAPE] and help_open:
			trigger("close")
		elif help_open: return
		elif e.keycode==KEY_M:trigger("town")
		elif e.keycode==KEY_F:trigger("floors")
		elif e.keycode==KEY_B:trigger("build")
		elif e.keycode==KEY_J:trigger("journal")
		elif e.keycode==KEY_E and strolling:use_nearest()
		elif e.keycode==KEY_TAB: mode(not strolling)
		elif e.keycode==KEY_ESCAPE:
			action.cancel()
			player.stop()
			if selected<0 and not strolling:mode(true)
			else:reset_interaction()
		elif e.keycode==KEY_R: rotate_piece()
		elif e.keycode in [KEY_DELETE,KEY_BACKSPACE]: trigger("store")
		elif e.keycode==KEY_Z and e.ctrl_pressed: trigger("redo" if e.shift_pressed else "undo")
		elif e.keycode==KEY_Y and e.ctrl_pressed: trigger("redo")
		elif e.keycode==KEY_G: trigger("grid")
		elif e.keycode==KEY_F1: trigger("help")
		elif e.keycode==KEY_0: trigger("reset")
		return
	if not e is InputEventMouse:return
	mouse=e.position
	var hit=key_at(mouse)
	if hover!=hit:
		hover=hit
		queue_redraw()
	var pointing = pick(mouse) if on_stage(mouse) else -1
	if pointing!=under_mouse:
		under_mouse=pointing
		queue_redraw()
	var over_stairs=pointing==Home.STAIR
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if hit!="" or over_stairs or pointing==Home.ENTRY or (pointing>=0 and (not strolling or Activities.ACTIONS.has(pointing))) else CURSOR_ARROW
	if e is InputEventMouseMotion:
		if panning:
			move_camera(e.relative)
			queue_redraw()
		elif pressed>=0 and mouse.distance_to(down)>6:
			moving=true
		if moving or (strolling and Activities.ACTIONS.has(pointing)):queue_redraw()
		if strolling and (over_stairs or Stairs.hit(self,home.plan,mouse-e.relative)):queue_redraw()
		return
	if not e is InputEventMouseButton:return
	if confirm_empty:
		if e.pressed and e.button_index==MOUSE_BUTTON_LEFT and hit in ["keep","accept"]:trigger(hit)
		elif e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:trigger("keep")
		return
	if help_open:
		if e.pressed and (hit=="close" or e.button_index==MOUSE_BUTTON_RIGHT):trigger("close")
		return
	if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP] and e.pressed:
		var up=e.button_index==MOUSE_BUTTON_WHEEL_UP
		if mouse.x>1028: trigger("prev" if up else "next")
		else: change_zoom(.1 if up else -.1)
		return
	if e.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
		if e.pressed:
			down=mouse
			panning=on_stage(mouse)
		else:
			panning=false
			if mouse.distance_to(down)<6:
				action.cancel()
				player.stop()
				reset_interaction()
		return
	if e.button_index!=MOUSE_BUTTON_LEFT:return
	if not e.pressed:
		if pressed>=0 and moving and on_stage(mouse) and down.distance_to(mouse)>6:
			drop(mouse)
		pressed=-1
		queue_redraw()
		return
	down=mouse
	if hit!="":
		trigger(hit)
	elif on_stage(mouse):
		if strolling:
			if pointing==Home.ENTRY:entrance.leave(self)
			elif over_stairs:trigger("floors")
			elif Activities.ACTIONS.has(pointing):use_object(pointing)
			else:travel_to(mouse)
		elif moving:
			drop(mouse)
		else:
			var id=pick(mouse)
			if id>=0:
				choose(id,selected==id)
				pressed=id
			else: reset_interaction()
	queue_redraw()

func test_click(at: Vector2, push: bool) -> void:
	var ev = InputEventMouseButton.new()
	ev.position = at
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = push
	_input(ev)

func test_key(code: int, push: bool) -> void:
	var ev = InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = push
	_input(ev)

# Test mode uses a memory-only room. No player file is read or written.
func test_ui() -> void:
	manual_test=true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var output = OS.get_environment("PIXEL_TEST_DIR")
	if output!="" and DisplayServer.get_name()!="headless":
		get_viewport().get_texture().get_image().save_png(output+"/home.png")
	var failures := await test_street(output)
	failures+=await test_entrance(output)
	var first=home.items.duplicate(true)
	var start=player.at
	var goal=Vector2(5.25,8.15)
	test_click(project(goal),true)
	test_click(project(goal),false)
	if player.route.size()<2: failures+=1
	tick_player(.08)
	await RenderingServer.frame_post_draw
	if output!="" and DisplayServer.get_name()!="headless":
		get_viewport().get_texture().get_image().save_png(output+"/walk.png")
	var before=project(player.at)
	test_key(KEY_A,true)
	tick_player(.08)
	test_key(KEY_A,false)
	if not player.route.is_empty() or project(player.at).x>=before.x: failures+=1
	pan=Vector2(45,-55)
	zoom=1.1
	test_click(project(goal),true)
	test_click(project(goal),false)
	for j in range(120):tick_player(1.0/30)
	if not player.at.is_equal_approx(goal): failures+=1
	test_key(KEY_TAB,true)
	if strolling: failures+=1
	test_key(KEY_W,true)
	if not strolling: failures+=1
	var y=project(player.at).y
	tick_player(.1)
	test_key(KEY_W,false)
	if project(player.at).y>=y: failures+=1
	trigger("reset")
	player.at=start
	player.facing=0
	player.stop()
	if home.items!=first or not home.past.is_empty():failures+=1
	await RenderingServer.frame_post_draw
	test_click(buttons["empty"].get_center(),true)
	await RenderingServer.frame_post_draw
	test_click(buttons["accept"].get_center(),true)
	await RenderingServer.frame_post_draw
	if home.items.count(null)!=Home.COUNT: failures+=1
	test_click(buttons["item0"].get_center(),true)
	var destination = project(Vector2(4,5.5))
	var motion = InputEventMouseMotion.new()
	motion.position = destination
	_input(motion)
	await RenderingServer.frame_post_draw
	test_click(destination,false)
	await RenderingServer.frame_post_draw
	if home.items[0]!=[3,5,0]:failures+=1
	test_click(buttons["spin"].get_center(),true)
	if home.items[0]!=[3,5,1]:failures+=1
	for j in range(3):trigger("undo")
	if first!=home.items:failures+=1
	await RenderingServer.frame_post_draw
	for id in range(Home.COUNT):
		if home.items[id]!=null:
			var target=pos(id,home.items[id],home.items)
			choose(id,true)
			if candidate(target)!=home.items[id]:
				printerr("bad target ",id," ",candidate(target))
				failures+=1
		for r in range(4):
			if crop[id*4+r].size.x<2:failures+=1
	choose(2,false)
	var old=home.items.duplicate(true)
	trigger("store")
	if home.items[16]!=null or home.items[18]!=null:failures+=1
	trigger("undo")
	if home.items!=old:failures+=1
	choose(0,true)
	mouse=project(Vector2(4,8.5))
	queue_redraw()
	await RenderingServer.frame_post_draw
	if output!="" and DisplayServer.get_name()!="headless":
		get_viewport().get_texture().get_image().save_png(output+"/placing.png")
	reset_interaction()
	for t in range(4):
		trigger("tab"+str(t))
		for j in range(ceili(filtered().size()/float(STEP))):
			page=j
			queue_redraw()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if output!="" and DisplayServer.get_name()!="headless" and t==0:
				get_viewport().get_texture().get_image().save_png(output+"/page"+str(j)+".png")
	trigger("help")
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if output!="" and DisplayServer.get_name()!="headless":
		get_viewport().get_texture().get_image().save_png(output+"/help.png")
	trigger("close")
	failures+=await test_life(output)
	failures+=await test_construction(output)
	failures+=await test_floors(output)
	failures+=await test_town(output)
	print("UI TESTS: ",failures," failures")
	get_tree().quit(failures)

func test_street(output:String) -> int:
	var snapshot=home.snapshot().duplicate(true)
	var here=player.at
	var camera=[pan,zoom]
	var phase=seasons.phase
	var failures=0
	for i in 4:
		seasons.set_preview(i,self)
		seasons.phase=4.25*i
		await example_frame(output,"street-"+str(i))
		if town.visible or not buttons.has("town") or home.snapshot()!=snapshot:failures+=1
	seasons.set_preview(0,self)
	# Click outside the house. The street is scenery, never a second walking grid.
	var pavement=project(Vector2(-2,8))
	test_click(pavement,true)
	test_click(pavement,false)
	if town.visible or not player.route.is_empty() or player.at!=here:failures+=1
	message=""
	mouse=ROOM_CENTER
	change_zoom(-1.0)
	await example_frame(output,"street-overview")
	change_zoom(1.8)
	move_camera(Vector2(240,260))
	await example_frame(output,"street-window")
	fit_house()
	seasons.phase=phase
	seasons.set_preview(-1,self)
	if [pan,zoom]!=camera or home.snapshot()!=snapshot:failures+=1
	print("STREET VIEW UI TESTS: ",failures," failures")
	return failures

func test_entrance(output:String) -> int:
	var failures=0
	var saved=home.snapshot().duplicate(true)
	var here=player.at
	var facing=player.facing
	seasons.set_preview(0,self)
	var e=home.plan.entrance
	var point=project(Plan.midpoint(e),72)
	mouse=point
	await example_frame(output,"front-door")
	if pick(point)!=Home.ENTRY:return 1
	test_click(point,true)
	test_click(point,false)
	if town.visible or not entrance.approaching or player.route.is_empty():failures+=1
	tick_player(.08)
	test_key(KEY_A,true)
	test_key(KEY_A,false)
	if entrance.approaching or town.visible:failures+=1
	test_click(point,true)
	test_click(point,false)
	mouse=Vector2.ZERO
	for j in 180:
		tick_player(.05)
		if entrance.progress>.41:break
	if entrance.frame()!=7 or not entrance.nearby(self):failures+=1
	await example_frame(output,"opening-door")
	test_key(KEY_ESCAPE,true)
	if town.visible or entrance.approaching or entrance.progress>0:failures+=1
	test_key(KEY_E,true)
	for j in 25:
		tick_player(.05)
		if town.visible:break
	if not town.visible or town.nearby()!=0:return failures+1
	await example_frame(output,"door-outside")
	test_key(KEY_E,true)
	if town.visible or not entrance.returning:failures+=1
	for j in 18:tick_player(.05)
	if player.at!=entrance.step(e) or entrance.progress>0 or saved!=home.snapshot():failures+=1
	test_key(KEY_B,true)
	await RenderingServer.frame_post_draw
	test_click(buttons["tool3"].get_center(),true)
	await RenderingServer.frame_post_draw
	test_click(buttons["style7"].get_center(),true)
	await example_frame(output,"door-builder")
	var other=project(Vector2(0,7.5),62)
	test_click(other,true)
	test_click(other,false)
	if builder.session.plan.entrance!=Vector3i(0,7,1):failures+=1
	test_key(KEY_ENTER,true)
	if builder!=null or home.plan.entrance!=Vector3i(0,7,1) or home.book.money!=saved.collection.money:failures+=1
	await example_frame(output,"door-left")
	if pick(project(Vector2(0,7.5),79))!=Home.ENTRY:failures+=1
	player.at=here
	player.facing=facing
	home.resident_cell=Vector2i(here.floor())
	mouse=Vector2.ZERO
	message=""
	seasons.set_preview(-1,self)
	await RenderingServer.frame_post_draw
	print("ENTRANCE UI TESTS: ",failures," failures")
	return failures

func example_frame(output: String, label: String) -> void:
	queue_redraw()
	await RenderingServer.frame_post_draw
	if output!="" and DisplayServer.get_name()!="headless":
		get_viewport().get_texture().get_image().save_png(output+"/"+label+".png")

func test_life(output: String) -> int:
	var failures=0
	mode(true)
	tab=0
	page=0
	if not home.place(5,[6,0,0]):
		printerr("Unable to place TV in the cleared space beside the cabinet")
		return failures+1
	await example_frame(output,"layout")
	test_key(KEY_J,true)
	await example_frame(output,"todo")
	if buttons.has("visit0"):
		test_click(buttons["visit0"].get_center(),true)
		if action.pending!=0 or journal.visible:failures+=1
		test_key(KEY_ESCAPE,true)
		for j in range(12):tick_player(.05)
		if home.book.completed.size()!=1:failures+=1
	else:failures+=1
	await RenderingServer.frame_post_draw
	for id in [0,1,4,5,6]:
		var base=pos(id,home.items[id],home.items)
		var point=base-Vector2(0,scale_room*{0:18,1:25,4:25,5:37,6:18}[id])
		test_click(point,true)
		test_click(point,false)
		mouse=Vector2.ZERO
		for k in range(140):tick_player(.05)
		if action.active!=id:
			printerr("interaction failed ",id," picked ",pick(point))
			failures+=1
		await example_frame(output,"use"+str(id))
		test_key(KEY_E,true)
		if action.active!=-1:failures+=1
		await RenderingServer.frame_post_draw
	if home.book.completed.size()!=5:failures+=1
	test_key(KEY_J,true)
	await example_frame(output,"tasks")
	for i in range(1,4):
		test_click(buttons["chapter"+str(i)].get_center(),true)
		await example_frame(output,"journal"+str(i))
		if i<3:
			for id in range(30+(i-1)*3,33+(i-1)*3):
				var key="claim"+str(id)
				if not buttons.has(key):
					failures+=1
					continue
				test_click(buttons[key].get_center(),true)
				await RenderingServer.frame_post_draw
	if home.book.total()!=36:failures+=1
	test_click(buttons["view35"].get_center(),true)
	if selected!=35 or not moving or journal.visible:failures+=1
	drop(project(Vector2(8.5,8.5)))
	if home.items[35]==null:failures+=1
	return failures

func test_drag_uv(from:Vector2,to:Vector2) -> void:
	test_click(project(from),true)
	var event=InputEventMouseMotion.new()
	event.position=project(to)
	_input(event)
	test_click(event.position,false)

func test_construction(output:String) -> int:
	var failures=0
	home.plan=Plan.new()
	home.plan.landing=Home.DEFAULT_STAIRS
	home.plan.entrance=Plan.DEFAULT_ENTRY
	home.items=Home.new("").items
	home.book.money=200
	player.at=Vector2(5.98,4.47)
	player.rebuild(home.items,home.plan)
	mode(true)
	fit_house()
	house.time_of_day(720)
	test_key(KEY_B,true)
	await example_frame(output,"workshop")
	if builder==null:return 1
	test_drag_uv(Vector2(5.5,-.5),Vector2(9.5,-4.5))
	await example_frame(output,"expand")
	if builder.session.expense!=100:failures+=1
	test_click(buttons["tool1"].get_center(),true)
	test_drag_uv(Vector2(5.5,.03),Vector2(9.5,.03))
	test_click(buttons["commit"].get_center(),true)
	await example_frame(output,"sealed")
	if builder==null or builder.session.plan.invalid_cells.size()!=25:
		printerr("Construction test failed at sealed room check")
		return failures+1
	test_click(buttons["tool3"].get_center(),true)
	test_drag_uv(Vector2(6.5,0),Vector2(6.5,0))
	test_click(buttons["tool4"].get_center(),true)
	test_drag_uv(Vector2(8.5,-4.99),Vector2(8.5,-4.99))
	test_click(buttons["tool5"].get_center(),true)
	await example_frame(output,"floor")
	test_click(buttons["style3"].get_center(),true)
	test_drag_uv(Vector2(5.5,-.5),Vector2(9.5,-4.5))
	test_click(buttons["tool6"].get_center(),true)
	await example_frame(output,"options")
	test_click(buttons["style3"].get_center(),true)
	test_drag_uv(Vector2(5.5,-4.95),Vector2(9.5,-4.95))
	test_drag_uv(Vector2(5.04,-4.5),Vector2(5.04,-.5))
	await example_frame(output,"build")
	test_click(buttons["preview"].get_center(),true)
	await example_frame(output,"preview")
	if builder.session.balance!=0 or home.book.money!=200:
		printerr("budget ",builder.session.expense," ",builder.session.plan.walls)
		failures+=1
	test_click(buttons["commit"].get_center(),true)
	if builder!=null or home.book.money!=0 or home.plan.tiles.size()!=125:
		printerr("Construction test failed at checkout")
		return failures+1
	if player.go_to(Vector2(7.3,-3.5))!="":failures+=1
	for n in range(120):
		tick_player(.05)
		house.tick(self,.05)
	if player.at.y>0:failures+=1
	player.stop()
	house.time_of_day(780)
	home.place(1,[8,-4,0])
	home.place(10,[7,-4,0])
	home.place(35,[5,-4,3])
	home.place(30,[9,-1,0])
	home.place(34,[6,-3,0])
	home.place(33,[5,-1,0])
	home.place(32,[2,6,0])
	home.place(31,[7,2,3])
	home.place(5,[7,0,0])
	home.place(13,[6,2,0])
	home.place(8,[6,4,0])
	home.place(24,[2,0,0,1])
	player.at=Vector2(6.5,-1.5)
	home.resident_cell=Vector2i(player.at.floor())
	player.facing=0
	message=""
	await example_frame(output,"expanded")
	house.time_of_day(1270)
	await example_frame(output,"night")
	test_click(buttons["build"].get_center(),true)
	await example_frame(output,"again")
	test_click(buttons["tool8"].get_center(),true)
	test_drag_uv(Vector2(6.5,.02),Vector2(6.5,.02))
	if builder.session.refund!=20:failures+=1
	test_key(KEY_ESCAPE,true)
	await example_frame(output,"discard")
	test_click(buttons["abandon"].get_center(),true)
	if builder!=null or home.book.money!=0 or home.plan.kind(Vector3i(6,0,0))!=2:failures+=1
	print("CONSTRUCTION UI TESTS: ",failures," failures")
	return failures

func test_floors(output:String) -> int:
	var errors=0
	home.book.money=400
	seasons.set_preview(0,self)
	mode(true)
	tab=0
	page=0
	test_key(KEY_F,true)
	await example_frame(output,"floor-map")
	test_click(buttons["floor1"].get_center(),true)
	await example_frame(output,"floor-cost")
	test_click(buttons["go"].get_center(),true)
	if floors.walking_to!=1 or home.book.money!=400:errors+=1
	test_key(KEY_ESCAPE,true)
	if floors.walking_to!=-1 or home.level!=0 or home.book.money!=400:errors+=1
	await example_frame(output,"spring")
	test_click(buttons["floors"].get_center(),true)
	await RenderingServer.frame_post_draw
	test_click(buttons["floor1"].get_center(),true)
	await RenderingServer.frame_post_draw
	test_click(buttons["go"].get_center(),true)
	for n in 190:
		tick_player(.05)
		if floors.in_flight() and floors.progress>=.42:break
	if floors.direction!=1 or home.level!=0 or home.book.money!=400:errors+=1
	await example_frame(output,"stairs-up")
	test_key(KEY_ESCAPE,true)
	for n in 45:tick_player(.05)
	if floors.in_flight() or home.level!=0 or home.book.money!=400:errors+=1
	# Clicking a visible tread above the floor must open the map.
	test_click(Stairs.point(self,home.plan,4.5,0,5*Stairs.RISE),true)
	await RenderingServer.frame_post_draw
	if not floors.visible:
		printerr("No map on stair click")
		return errors+1
	test_click(buttons["floor1"].get_center(),true)
	await RenderingServer.frame_post_draw
	test_click(buttons["go"].get_center(),true)
	for n in 45:tick_player(.05)
	if home.level!=1 or home.book.money!=300:
		printerr("Stair trip failed ",floors.warning," ",home.level," ",player.at)
		return errors+1
	await example_frame(output,"upstairs")
	# Carry an item through the actual warehouse UI. Cancel without affecting 1F.
	test_click(buttons["item1"].get_center(),true)
	test_click(buttons["item1"].get_center(),false)
	test_key(KEY_ESCAPE,true)
	if home.item_level(1)!=0:errors+=1
	test_click(buttons["item1"].get_center(),true)
	test_click(buttons["item1"].get_center(),false)
	test_click(project(Vector2(3,2.5)),true)
	test_click(project(Vector2(3,2.5)),false)
	if home.item_level(1)!=1 or home.items[1]!=[2,1,0]:errors+=1
	trigger("undo")
	if home.item_level(1)!=0:errors+=1
	trigger("redo")
	if home.item_level(1)!=1:errors+=1
	mode(true)
	for row in [[10,1,1,0],[4,4,0,3],[7,1,2,0],[34,2,2,0],[30,1,0,0]]:
		if not home.place(row[0],[row[1],row[2],row[3]]):
			printerr("Unable to place ",row)
			errors+=1
	if not home.place(22,[3,0,0,1]):errors+=1
	if home.items[17]!=[10,0,0]:errors+=1
	test_click(buttons["season"].get_center(),true)
	await example_frame(output,"calendar")
	test_click(buttons["scene3"].get_center(),true)
	await example_frame(output,"winter-room")
	if seasons.preview!=3 or seasons.weather!=3:errors+=1
	test_key(KEY_F,true)
	await RenderingServer.frame_post_draw
	test_click(buttons["floor2"].get_center(),true)
	await RenderingServer.frame_post_draw
	test_click(buttons["go"].get_center(),true)
	for n in 17:tick_player(.05)
	await example_frame(output,"stairs-bedroom")
	for n in 28:tick_player(.05)
	if home.level!=2 or home.book.money!=200:errors+=1
	seasons.set_preview(2,self)
	home.place(2,[1,2,0])
	home.place(6,[1,3,2])
	home.place(26,[4,0,0])
	home.place(31,[0,4,0])
	home.place(23,[4,0,0,1])
	home.place(13,[1,2,0])
	mouse=Vector2.ZERO
	message=""
	await example_frame(output,"autumn-attic")
	test_click(project(Vector2(home.plan.landing)+Vector2(.5,.5)),true)
	await RenderingServer.frame_post_draw
	if not floors.visible:return errors+1
	test_click(buttons["floor3"].get_center(),true)
	await RenderingServer.frame_post_draw
	test_click(buttons["go"].get_center(),true)
	if floors.direction!=-1:errors+=1
	test_key(KEY_F,true)
	if floors.visible:errors+=1
	for n in 16:tick_player(.05)
	await example_frame(output,"stairs-down")
	for n in 29:tick_player(.05)
	if home.level!=3 or home.book.money!=100 or floors.in_flight():errors+=1
	seasons.set_preview(1,self)
	await example_frame(output,"basement")
	test_key(KEY_F,true)
	await example_frame(output,"all-levels")
	test_click(buttons["floor0"].get_center(),true)
	await RenderingServer.frame_post_draw
	test_click(buttons["go"].get_center(),true)
	for n in 45:tick_player(.05)
	if home.level!=0 or home.book.money!=100:errors+=1
	test_key(KEY_F,true)
	await RenderingServer.frame_post_draw
	test_click(buttons["relocate"].get_center(),true)
	test_click(project(Vector2(8.5,7.5)),true)
	if not floors.choosing:errors+=1
	message=""
	mouse=project(Vector2(9.5,8.5))
	await example_frame(output,"stairs-preview")
	test_click(mouse,true)
	if floors.choosing or home.plan.landing!=Vector2i(9,8):errors+=1
	mouse=Vector2.ZERO
	message=""
	await example_frame(output,"summer")
	# A corner offers two different flights. R must change the preview and
	# committing must preserve the chosen orientation.
	test_key(KEY_F,true)
	await RenderingServer.frame_post_draw
	test_click(buttons["relocate"].get_center(),true)
	mouse=project(Vector2(9.5,9.5))
	await RenderingServer.frame_post_draw
	if floors.options.size()<2:return errors+1
	var first_dir=floors.options[0].uphill
	test_key(KEY_R,true)
	test_click(mouse,true)
	if home.plan.uphill==first_dir or floors.choosing:errors+=1
	if home.move_stairs(Vector2i(2,9),0)!="":errors+=1
	mouse=Vector2.ZERO
	message=""
	await example_frame(output,"stairs-reverse")
	test_key(KEY_F,true)
	await RenderingServer.frame_post_draw
	test_click(buttons["corner"].get_center(),true)
	if floors.visible or home.plan.landing!=Home.DEFAULT_STAIRS or home.plan.uphill!=Vector2i.UP or home.plan.support!=Vector2i.LEFT:errors+=1
	var before=home.snapshot().duplicate(true)
	seasons.set_preview(-1,self)
	if seasons.preview>=0 or before!=home.snapshot():errors+=1
	print("FLOORS UI TESTS: ",errors," failures")
	return errors

func test_town(output:String) -> int:
	var errors=0
	var saved=home.snapshot().duplicate(true)
	var here=player.at
	var camera=[pan,zoom]
	seasons.set_preview(0,self)
	mouse=Vector2.ZERO
	await example_frame(output,"doorplate")
	test_click(buttons["town"].get_center(),true)
	if not town.visible:return 1
	await example_frame(output,"town")
	test_click(town.centres[4],true)
	for j in 12:town.tick(self,.05)
	if town.target!=4 or town.walker.route.is_empty():errors+=1
	test_key(KEY_A,true)
	town.tick(self,.05)
	test_key(KEY_A,false)
	if town.target!=-1 or not town.walker.route.is_empty():errors+=1
	var manual=town.project(Vector2(-4.5,.5))
	test_click(manual,true)
	for j in 90:town.tick(self,.05)
	if not town.walker.at.is_equal_approx(town.unproject(manual)):errors+=1
	for i in [4,1,3,2]:
		test_click(buttons["place"+str(i)].get_center(),true)
		for j in 360:
			town.tick(self,.05)
			if journal.visible:break
			if i==4 and j==20:await example_frame(output,"town-crossing")
		if not journal.visible or journal.page!=int(town.data.places[i].page):
			printerr("Town destination failed ",i," ",town.walker.at)
			return errors+1
		if i==1:await example_frame(output,"town-market")
		test_key(KEY_ESCAPE,true)
		if journal.visible or not town.visible or town.nearby()!=i:errors+=1
		await RenderingServer.frame_post_draw
		seasons.set_preview(i%4,self)
		mouse=Vector2.ZERO
		hover=""
		await example_frame(output,"town-season"+str(i%4))
	test_key(KEY_E,true)
	if not journal.visible or journal.page!=0:errors+=1
	test_key(KEY_ESCAPE,true)
	await RenderingServer.frame_post_draw
	test_click(town.centres[0],true)
	for j in 300:town.tick(self,.05)
	if town.visible or saved!=home.snapshot() or player.at!=here or camera!=[pan,zoom]:errors+=1
	test_key(KEY_M,true)
	await RenderingServer.frame_post_draw
	test_click(town.centres[1],true)
	for j in 300:town.tick(self,.05)
	await RenderingServer.frame_post_draw
	if not buttons.has("view30"):return errors+1
	test_click(buttons["view30"].get_center(),true)
	if journal.visible or town.visible or selected!=30 or not moving:errors+=1
	mode(true)
	test_key(KEY_M,true)
	test_key(KEY_ESCAPE,true)
	if town.visible or home.snapshot()!=saved:errors+=1
	# The same front door serves every level, including an upstairs room.
	if home.travel(1,Vector2(home.plan.landing)+Resident.HALF)!="":errors+=1
	var upstairs=home.snapshot().duplicate(true)
	test_key(KEY_M,true)
	test_key(KEY_E,true)
	if town.visible or home.level!=1 or home.snapshot()!=upstairs:errors+=1
	seasons.set_preview(-1,self)
	print("TOWN UI TESTS: ",errors," failures")
	return errors
