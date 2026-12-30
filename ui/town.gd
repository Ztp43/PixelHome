extends RefCounted

# The atlas and navigation both use art/town.json. Only the paved streets
# are walkable. The fountain and river banks are actual collision boundaries.
const Home=preload("res://home.gd")
const Plan=Home.Plan
const Resident=preload("res://resident.gd")
const ATLAS=preload("res://art/town.png")
const HALF=Vector2(.5,.5)
var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/town.json"))
var streets:Plan
var walker:Resident
var visible=false
var via_entrance=false
var target=-1
var hint=""
var hint_time=0.0
var doors:Array[Vector2]=[]
var centres:Array[Vector2]=[]
var unit:float
var origin:Vector2

func _init() -> void:
	unit=2.0*data.unit
	origin=Vector2(data.origin[0],data.origin[1])*2
	for place in data.places:
		doors.append(Vector2(place.door[0],place.door[1])+HALF)
		centres.append(project(Vector2(place.center[0],place.center[1])+HALF))

func build_streets() -> void:
	streets=Plan.new()
	streets.tiles.clear()
	streets.walls.clear()
	for road in data.roads:
		for x in range(road[0],road[2]+1):
			for y in range(road[1],road[3]+1):streets.tiles[Vector2i(x,y)]=0
	var island=data.fountain
	for x in range(island[0],island[2]+1):
		for y in range(island[1],island[3]+1):streets.tiles.erase(Vector2i(x,y))
	streets.outline()
	var empty=[]
	empty.resize(Home.COUNT)
	walker=Resident.new(empty,streets)

func project(p:Vector2) -> Vector2:
	p-=HALF
	return origin+Vector2(p.x-p.y,(p.x+p.y)*.5)*unit

func unproject(screen:Vector2) -> Vector2:
	var d=(screen-origin)/unit
	return Vector2(d.y+d.x*.5,d.y-d.x*.5)+HALF

func address(i:int) -> String:
	var place=data.places[i]
	return "%s %d 号"%[place.street,place.number]

func open(g,through_door:=false) -> void:
	if walker==null:build_streets()
	g.mode(true)
	via_entrance=through_door
	visible=true
	walker.at=doors[0]
	walker.facing=1
	stop()
	g.hover=""
	g.buttons.clear()
	g.queue_redraw()

func stop() -> void:
	if walker!=null:walker.stop()
	target=-1
	hint_time=0

func close(g) -> void:
	stop()
	visible=false
	if via_entrance and g.strolling and g.action.pending<0:g.entrance.arrive(g)
	via_entrance=false
	g.hover=""
	g.buttons.clear()
	g.mouse_default_cursor_shape=Control.CURSOR_ARROW
	g.queue_redraw()

func nearby() -> int:
	for i in doors.size():
		if walker.at.distance_to(doors[i])<1.35:return i
	return -1

func enter(g,index:int) -> void:
	stop()
	if index==0:
		close(g)
		return
	# The destinations are entrances to the existing journal, not separate
	# inventories. Dismissing it resumes the street at the same doorstep.
	g.journal.page=int(data.places[index].page)
	g.journal.open(g)
	g.hover=""
	g.buttons.clear()

func walk(g,destination:Vector2,index:=-1) -> void:
	stop()
	if walker.go_to(destination)!="":
		hint="沿浅色石路行走，或点击想去的建筑"
		hint_time=1.8
	else:
		target=index
	g.queue_redraw()

func tick(g,dt:float) -> void:
	if not visible or g.journal.visible:return
	var changed=walker.advance(minf(.1,dt*1.85))
	if hint_time>0:
		hint_time=maxf(0,hint_time-dt)
		if hint_time==0:changed=true
	if target>=0 and walker.route.is_empty():
		if walker.at.distance_to(doors[target])<.06:enter(g,target)
		else:stop()
		changed=true
	if changed:g.queue_redraw()

func at_mouse(g,p:Vector2) -> String:
	var key=g.key_at(p)
	if key!="":return key
	for i in doors.size():
		if project(doors[i]).distance_to(p)<19:return "place"+str(i)
	# Avoid selecting a building through the stone road at its base.
	if streets.tiles.has(Vector2i(unproject(p).floor())):return ""
	for i in centres.size():
		var d=(p-centres[i])/2.0
		if absf(d.x)<61 and d.y<33-absf(d.x)*.5 and d.y>12-data.places[i].label+absf(d.x)*.48:
			return "place"+str(i)
	return ""

func input(g,e:InputEvent) -> void:
	if e is InputEventKey:
		var code=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if e.echo:return
		if code in Resident.MOVE_KEYS:
			if e.pressed:
				target=-1
				hint_time=0
			walker.key(code,e.pressed)
		elif e.pressed:
			match code:
				KEY_M,KEY_ESCAPE:close(g)
				KEY_E,KEY_ENTER,KEY_KP_ENTER:
					var id=nearby()
					if id>=0:enter(g,id)
					else:
						hint="走到门口按 E，或直接点击建筑"
						hint_time=1.8
		g.queue_redraw()
		return
	if not e is InputEventMouse:return
	g.mouse=e.position
	var k=at_mouse(g,g.mouse)
	if g.hover!=k:
		g.hover=k
		g.queue_redraw()
	g.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if k!="" else Control.CURSOR_ARROW
	if not e is InputEventMouseButton or not e.pressed:return
	if e.button_index==MOUSE_BUTTON_RIGHT:
		stop()
		g.queue_redraw()
	elif e.button_index==MOUSE_BUTTON_LEFT:
		if k=="back":close(g)
		elif k.begins_with("place"):
			var i=k.substr(5).to_int()
			walk(g,doors[i],i)
		elif k=="":walk(g,unproject(g.mouse))

func pin(g,p:Vector2,c:Color,r:float) -> void:
	g.draw_colored_polygon(PackedVector2Array([p+Vector2(-.88,-.42)*r,p+Vector2(.88,-.42)*r,p+Vector2(0,1.23)*r]),c)
	g.draw_circle(p-Vector2(0,.63*r),r,c)
	g.draw_circle(p-Vector2(0,.63*r),r*.39,g.PAPER)

func chip(g) -> void:
	var y=253 if g.seasons.preview>=0 else 220
	var r=Rect2(30,y,156,62)
	g.btn("town",r)
	pin(g,Vector2(52,y+32),g.BRICK,9)
	g.txt(data.town,69,y+26,17,g.LEAF,true)
	g.txt(address(0),68,y+48,15,g.INK)
	g.panel(Rect2(145,y+9,28,24),g.PALE,6)
	g.txt("M",145,y+27,15,g.LEAF,true,28)

func street_sign(g,i:int,x:float,y:float,tint:Color) -> void:
	var frame=Color("7b4b32")*tint
	g.draw_rect(Rect2(x-4,y-35,8,35),frame)
	g.draw_rect(Rect2(x-2,y-34,3,33),Color("d29252")*tint)
	g.panel(Rect2(x-37,y-43,74,26),Color("ffd892")*tint,4,frame,2)
	g.draw_line(Vector2(x-34,y-40),Vector2(x+34,y-40),Color("fff0bc")*tint,2)
	for dx in [-30,30]:g.draw_circle(Vector2(x+dx,y-30),1.6,frame)
	g.txt(data.places[i].street,x-37,y-24,15,g.INK,true,74)

func scenery(g) -> void:
	var season=g.seasons.season
	var night=g.house.night
	var t=g.seasons.phase
	var colour=g.seasons.blend(Color.WHITE,Color("9796c0"),night)
	var src=Rect2((season%2)*720,(season/2)*450,720,450)
	g.draw_texture_rect_region(ATLAS,Rect2(0,0,1440,900),src,colour)
	for sign in data.signs:street_sign(g,int(sign[0]),sign[1],sign[2],colour)
	var plate=centres[0]+Vector2(-64,-32)
	g.panel(Rect2(plate-Vector2(13,10),Vector2(26,20)),g.LEAF,4,g.HONEY,2)
	g.txt(str(int(data.places[0].number)),plate.x-13,plate.y+5,14,g.PAPER,true,26)
	var clock=centres[2]+Vector2(6,-136)
	for period in [720,60]:
		var hand=Vector2.UP.rotated(TAU*g.house.minute/period)
		g.draw_line(clock,clock+hand*(11 if period==720 else 16),g.INK,3)
	g.draw_circle(clock,3,g.BRICK)
	# Windmill vanes turn about the hub on the workshop roof.
	var hub=centres[3]-Vector2(20,94)
	for k in 4:
		var a=Vector2.from_angle(t*.48+k*PI/2+.35)
		var b=a.orthogonal()
		var pts=PackedVector2Array([hub+a*15,hub+a*66,hub+a*66+b*15,hub+a*22+b*10])
		g.draw_colored_polygon(pts,Color("ffebbe")*colour)
		pts.append(pts[0])
		g.draw_polyline(pts,Color("965634")*colour,2.4)
		for n in range(28,66,10):g.draw_line(hub+a*n,hub+a*n+b*12,Color("cb8751")*colour,2)
		g.draw_line(hub,hub+a*70,Color("78442d")*colour,4)
	g.draw_circle(hub,10,g.INK)
	g.draw_circle(hub,6,g.HONEY)
	# Fountain drops, current and lights are drawn separately from the atlas.
	for j in 12:
		var u=fposmod(t*1.12+j*.23,1)
		var p=origin+Vector2((-1 if j%2 else 1)*(6+u*26),-44+32*u-85*u*(1-u))
		g.draw_rect(Rect2(p.round(),Vector2(4,4)),Color("edffffde"))
	for i in 22:
		var p=project(Vector2(data.river[0]+1.7+(i%5)*.58,fposmod(3*i+t*.44,51)-19))
		if absf(p.x-948)>91:g.draw_rect(Rect2(p.round(),Vector2(10+4*sin(i+t*2),2)),Color("e2fffa94")*colour)
	if night>.02:
		for light in data.lamps:
			var p=project(Vector2(light[0],light[1])+HALF)-Vector2(0,44)
			g.house.glow(g,p,Vector2(144,144)/g.scale_room,Color(1,.71,.26,.82*night))
			g.draw_rect(Rect2(p-Vector2(4,5),Vector2(9,10)),Color(1,.89,.54,night))
		for i in centres.size():
			g.house.glow(g,project(doors[i])-Vector2(0,46),Vector2(142,118)/g.scale_room,Color(1,.71,.33,.56*night))
	g.seasons.particles(g,1440)

func route(g) -> void:
	var p=project(walker.at)
	for next in walker.route:
		var end=project(next)
		var n=maxi(1,ceili(p.distance_to(end)/17))
		for i in n:
			var point=p.lerp(end,float(i+1)/n)
			g.draw_circle(point,4.4,Color("286252bd"))
			g.draw_circle(point,2.2,g.PAPER)
		p=end
	if not walker.route.is_empty():g.draw_arc(p,11,0,TAU,24,g.LEAF,3,true)

func label(g,i:int) -> void:
	var place=data.places[i]
	var key="place"+str(i)
	var lit=g.hover==key or target==i
	var own=i==0
	var p=centres[i]-Vector2(0,place.label*2)
	var size=Vector2(152 if own else 118,42 if own else 37)
	var r=Rect2((p-size*.5).round(),size)
	g.buttons[key]=r
	var col=g.HONEY if lit else (g.LEAF if own else g.PAPER)
	var fg=g.PAPER if own and not lit else g.INK
	g.panel(r,col,12,g.INK if lit else (Color("245344") if own else g.LINE),2,4)
	g.draw_colored_polygon(PackedVector2Array([p+Vector2(-9,size.y*.5-3),p+Vector2(9,size.y*.5-3),p+Vector2(0,size.y*.5+8)]),col)
	if own:
		g.draw_texture_rect(g.HOUSE,Rect2(r.position+Vector2(7,2),Vector2(38,38)),false)
		g.txt("我家",r.position.x+46,p.y+6,18,fg,true)
		g.panel(Rect2(r.position.x+92,p.y-13,49,26),g.PAPER,7)
		g.txt("%d 号"%place.number,r.position.x+92,p.y+6,15,g.LEAF,true,49)
	else:g.txt(place.name,r.position.x,p.y+6,17,fg,true,size.x)

func render(g) -> void:
	g.buttons.clear()
	scenery(g)
	route(g)
	g.draw_resident(walker,project(walker.at),.90)
	for i in centres.size():label(g,i)
	g.panel(Rect2(24,22,291,87),g.PAPER,18,g.LINE,2,5)
	pin(g,Vector2(60,67),g.BRICK,15)
	g.txt(data.town,91,58,25,g.INK,true)
	g.panel(Rect2(197,34,91,31),g.PALE,12)
	g.txt(data.district,197,56,16,g.LEAF,true,91)
	g.txt("我家  ·  "+address(0),91,89,17,g.HAZEL,true)
	g.panel(Rect2(938,27,279,56),g.PAPER,14,g.LINE,2,4)
	var clock="%02d:%02d"%[g.house.minute/60,g.house.minute%60]
	g.txt(g.seasons.NAMES[g.seasons.season]+"  ·  "+g.seasons.WEATHER[g.seasons.weather]+"     "+clock,938,62,18,g.LEAF,true,279)
	g.btn("back",Rect2(1230,27,183,56),"回家   Esc",true,true)
	var selected=target
	if g.hover.begins_with("place"):selected=g.hover.substr(5).to_int()
	var text="WASD 沿街走    ·    点击建筑前往    ·    到门口按 E 进入    ·    右键停下"
	if selected>=0:
		var p=data.places[selected]
		text=p.name+"    ·    "+address(selected)+"    ·    "+("正在前往，右键停下" if target==selected else "点击"+p.action)
	elif hint_time>0:text=hint
	elif nearby()>=0 and walker.route.is_empty():
		var p=data.places[nearby()]
		text="WASD 沿街走    ·    点击建筑前往    ·    E "+p.action
	g.panel(Rect2(358,818,724,56),Color("294f46f5"),17,Color("fcf4da"),2,5)
	g.txt(text,358,853,18,g.PAPER,true,724)
