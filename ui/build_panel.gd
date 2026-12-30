extends RefCounted
const Session=preload("res://building/build_session.gd")
const Plan=preload("res://building/floor_plan.gd")
const KEYS=["land","wall","room","door","window","floor","paper","hang","remove"]
const LABELS=["扩建","砌墙","框房","房门","窗户","地板","墙纸","挂饰","拆除"]
const HELP=[
	"框选与房屋相连的空地，按新增格数计价",
	"点击格边或沿格边拖动，连续砌墙",
	"拖动框选房间，四周自动砌墙，记得留门",
	"点击两格地板间的格边，替换已有墙段",
	"点击外墙或内墙的底边安装窗户",
	"拖动铺设地板，按住 Shift 点击铺满房间",
	"从房间内靠近墙脚，拖动或 Shift 点击整间",
	"选择已有挂饰，点击可见墙体的底边悬挂",
	"点击或拖过墙脚拆除，外墙保留基础结构"]
const FINISH=["原样","原木","浅灰","田园","复古","樱粉"]
const COLORS=["efc69a","e4b477","bfc5c1","a2bb85","96654b","e9adb1"]
var session:Session
var tool=0
var design=0
var dragging=false
var start=Vector2.ZERO
var overview=false
var whole=false
var face=1
var pending=[]
var confirming=false
var estimate=0

func _init(h) -> void:
	session=Session.new(h)

func variants() -> Array:
	match KEYS[tool]:
		"door":return [2,3,Plan.ENTRY_TOOL] if session.home.level==0 else [2,3]
		"window":return [4,5]
		"floor","paper":return [0,1,2,3,4,5]
		"hang":return [22,23,24,25]
	return [0]

func cost(v:int) -> int:
	match KEYS[tool]:
		"land":return Plan.LAND
		"wall","room":return Plan.COST[1]
		"door","window":return 0 if v==Plan.ENTRY_TOOL else Plan.COST[v]
		"floor":return Plan.TILE[v]
		"paper":return Plan.PAPER[v]
	return 0

func nearest_edge(uv:Vector2) -> Vector3i:
	if abs(uv.y-round(uv.y))<=abs(uv.x-round(uv.x)):
		face=1 if uv.y>=round(uv.y) else 2
		return Vector3i(floori(uv.x),roundi(uv.y),0)
	face=1 if uv.x>=round(uv.x) else 2
	return Vector3i(roundi(uv.x),floori(uv.y),1)

func targets_at(g,point:Vector2) -> Array:
	if KEYS[tool]=="door" and design==Plan.ENTRY_TOOL:
		# Match the sloping silhouette used in walking mode.
		var pick=null
		var depth=-INF
		for e in session.plan.border:
			if session.plan.border[e]!=1 or e.x+e.y<=depth:continue
			if g.entrance.hit(g,e,point):
				pick=e
				depth=e.x+e.y
		if pick!=null:return [pick]
	return targets(g.unproject(point))

func targets(uv:Vector2) -> Array:
	var p=Vector2i(uv.floor())
	var first=start if dragging else uv
	var begin=Vector2i(first.floor())
	var area=Rect2i(begin.min(p),(begin-p).abs()+Vector2i.ONE)
	var plan=session.plan
	var key=KEYS[tool]
	if area.get_area()>Plan.MAX_AREA:return []
	if key=="land":return [area]
	var result=[]
	if key=="floor" or key=="room":
		if key=="floor" and whole and plan.tiles.has(begin):return plan.flood(begin,{},true).keys()
		for x in range(area.position.x,area.end.x):
			if key=="room":
				for y in [area.position.y,area.end.y]:result.append(Vector3i(x,y,0))
			else:
				for y in range(area.position.y,area.end.y):result.append(Vector2i(x,y))
		if key=="room":
			for y in range(area.position.y,area.end.y):
				for x in [area.position.x,area.end.x]:result.append(Vector3i(x,y,1))
		return result
	var edge=nearest_edge(first)
	if key=="paper" and whole and plan.tiles.has(begin):
		for cell in plan.flood(begin,{},true):
			for d in Plan.DIRS:
				var e=Plan.edge(cell,d)
				if plan.present(e):result.append([e,1 if d.x+d.y<0 else 2])
		return result
	if key in ["door","window","hang"]:return [nearest_edge(uv)]
	var axis=Plan.along(edge)
	var amount=p[edge.z]-edge[edge.z]
	for i in range(absi(amount)+1):
		result.append(edge+Vector3i(axis.x,axis.y,0)*i*signi(amount))
	return result

func stroke(g,e:Vector3i,c:Color,width:float,z=0.0) -> void:
	var a=g.project(Plan.base(e),z)
	var b=g.project(Plan.base(e)+Plan.along(e),z)
	g.draw_line(a,b,c,width,true)
	g.draw_circle(a,width*.69,c)
	g.draw_circle(b,width*.69,c)

func overlay(g) -> void:
	var plan=session.plan
	if overview:return
	for cell in plan.invalid_cells:g.diamond(Rect2i(cell,Vector2i.ONE),Color("ef554ea6"),Color("a33c26"))
	var key=KEYS[tool]
	var slots={}
	if key=="door" and design==Plan.ENTRY_TOOL:
		var reachable=session.entrance_cells()
		for edge in plan.border:
			if reachable.has(Plan.base(edge)) and plan.entry_error(edge)=="" and session.hanger(edge)<0:
				slots[edge]=true
				stroke(g,edge,Color("61cd8e"),5)
	if key=="land":
		var grid={}
		for p in plan.border:
			var d=Plan.normal(p)*(-plan.border[p])
			var root=Plan.base(p)-(Plan.normal(p) if plan.border[p]>0 else Vector2i.ZERO)
			for i in range(3):
				var q=root+d*i
				if not plan.tiles.has(q):grid[q]=true
		for q in grid:g.diamond(Rect2i(q,Vector2i.ONE),Color("fffcdd26"),Color("67895a40"))
	if not g.on_stage(g.mouse):return
	pending=targets_at(g,g.mouse)
	if pending.is_empty():return
	var green=Color("378965")
	var red=Color("c34d3b")
	estimate=0
	for v in pending:
		if key=="land":
			for x in range(v.position.x,v.end.x):
				for y in range(v.position.y,v.end.y):
					if plan.tiles.has(Vector2i(x,y)):continue
					estimate+=Plan.LAND
					g.diamond(Rect2i(x,y,1,1),Color("8acb8399"),green)
		elif key=="floor":
			g.diamond(Rect2i(v,Vector2i.ONE),Color("c2e593a0"),green if plan.tiles.has(v) else red)
		else:
			var e=v[0] if v is Array else v
			if key=="door" and design==Plan.ENTRY_TOOL:
				var ok=slots.has(e)
				if ok and plan.entrance!=e:
					var at=g.project(Plan.midpoint(e))
					var r=Rect2(at-Vector2(24,141)*g.scale_room,Vector2(48,150)*g.scale_room)
					g.draw_texture_rect_region(g.house.WALLS,r,Rect2(e.z*96,600,96,300),Color(1,1,1,.83))
				stroke(g,e,green if ok else red,6)
				continue
			stroke(g,e,Color("fffbcd"),10)
			stroke(g,e,red if key=="remove" else green,5)
			if key=="paper":
				var n=Plan.normal(e)
				var positive=(v[1] if v is Array else face)==1
				var inside=Plan.base(e) if positive else Plan.base(e)-n
				g.diamond(Rect2i(inside,Vector2i.ONE),Color("ffcc795c"),Color.TRANSPARENT)
	if key=="land" and estimate>0:
		var x=clampf(g.mouse.x+14,22,809)
		var y=clampf(g.mouse.y-52,103,732)
		g.panel(Rect2(x,y,180,40),g.LEAF,12)
		g.txt("+%d 格   ·   %d 金币"%[estimate/Plan.LAND,estimate],x,y+26,16,g.PAPER,true,180)

func render(g) -> void:
	var h=session.home
	var plan=session.plan
	var key=KEYS[tool]
	var opts=variants()
	g.sidebar("建造工坊","%d 格"%plan.tiles.size())
	for i in KEYS.size():
		g.btn("tool"+str(i),Rect2(1050+i%3*117,119+i/3*61,107,50),LABELS[i],true,i==tool)
	g.draw_line(Vector2(1052,309),Vector2(1390,309),g.LINE,2)
	g.txt("款式" if opts.size()>1 else "施工说明",1055,347,19,g.INK,true)
	var price=cost(design)
	g.txt("%d 金币 / %s"%[price,["格","段","段","扇","扇","格","面","件","段"][tool]] if price else ("原价返还" if key=="remove" else "免费"),1218,347,17,g.LEAF,true,177)
	if opts.size()>1:
		for j in opts.size():
			var v=opts[j]
			var r=Rect2(1051+j%3*116,365+j/3*84,106,74)
			g.btn("style"+str(v),r,"",true,v==design)
			var caption=""
			if key=="hang":
				g.thumbnail(v,Rect2(r.position+Vector2(32,5),Vector2(42,37)))
				caption=h.NAMES[v]
			elif key=="door" and v==Plan.ENTRY_TOOL:
				g.draw_texture_rect(g.HOUSE,Rect2(r.position+Vector2(11,5),Vector2(35,35)),false)
				g.txt("免费",r.position.x+49,r.position.y+28,15,g.PAPER if v==design else g.LEAF,true)
				caption="入户门"
			elif key in ["floor","paper"]:
				if key=="floor":
					g.draw_texture_rect_region(g.house.BOARDS,Rect2(r.position+Vector2(21,5),Vector2(64,32)),Rect2(0,68*v,132,68))
				else:
					g.panel(Rect2(r.position+Vector2(19,9),Vector2(68,28)),Color(COLORS[v]),6,g.PAPER,1)
					for a in range(3):
						g.draw_texture_rect_region(g.house.WALLS,Rect2(r.position+Vector2(23+a*20,11),Vector2(20,24)),Rect2(192*v+22,52,52,63))
				caption=FINISH[v]
			else:
				g.draw_texture_rect_region(g.house.WALLS,Rect2(r.position+Vector2(12,4),Vector2(16,39)),Rect2(4,300*(v-1)+2,88,294))
				g.txt("%d 金"%cost(v),r.position.x+15,r.position.y+29,16,g.PAPER if v==design else g.HAZEL,true,r.size.x-12)
				caption=["木门","玻璃门","木格窗","落地窗"][v-2]
			g.txt(caption,r.position.x,r.position.y+60,16,g.PAPER if v==design else g.INK,true,r.size.x)
		if key=="door" and h.level==0:
			g.txt("入户门只设一扇，选中后点击绿线",1054,479,16,g.LEAF,true)
			g.txt("或上方墙面移位。门前需留一格空地。",1054,506,16,g.HAZEL)
	else:
		var notes={
			"land":["新增土地自动铺好地板和外墙。","确认后永久保留，无法退地。","重复框选已购地块不会扣费。"],
			"wall":["沿地面网格边缘绘制直线。","已建墙段不重复收费。","用房门工具替换一段墙即可通行。"],
			"room":["按住鼠标左键拖出房间。","先规划房间，再安装门窗。","确认前每个房间都要留出通道。"],
			"remove":["拆墙会收纳挂饰并返还装修费用。","外墙仅移除装饰和窗户。","地板选「原样」可退回基础地板。"]}
		g.panel(Rect2(1050,369,342,142),Color("f5ecd7"),15)
		for i in range(3):g.txt(notes[key][i],1063,407+i*36,16,g.HAZEL)
	g.panel(Rect2(1050,543,343,189),Color("f4eddc"),16,g.LINE,1)
	for j in range(4):
		var vals=[str(h.book.money),"− "+str(session.expense),"+ "+str(session.refund),str(session.balance)]
		var ink=[g.INK,g.BRICK,g.LEAF,g.LEAF if session.balance>=0 else g.BRICK][j]
		var y=578+j*40+int(j==3)*8
		g.txt(["持有金币","预计花费","拆除返还","结算后余额"][j],1070,y,18,ink,j==3)
		g.txt(vals[j],1235,y,20,ink,true,142)
	g.draw_line(Vector2(1068,677),Vector2(1374,677),g.LINE,1)
	g.txt("草稿不扣款，确认后自动保存",1050,769,16,g.HAZEL,false,342)
	g.btn("discard",Rect2(1050,793,124,54),"取消")
	g.btn("commit",Rect2(1184,793,207,54),"确认建造",true,true)
	g.panel(Rect2(28,24,972,69),g.PAPER,20,g.LINE,2,3)
	g.txt("筑梦家园",51,69,26,g.INK,true)
	g.txt("建造草稿",189,68,18,g.LEAF,true)
	g.btn("preview",Rect2(365,36,159,45),"返回编辑" if overview else "查看完整房屋",true,overview)
	g.btn("undo",Rect2(540,36,54,45),"",not session.past.is_empty(),false,"undo")
	g.btn("redo",Rect2(604,36,54,45),"",not session.future.is_empty(),false,"redo")
	g.btn("minus",Rect2(763,36,48,45),"",true,false,"minus")
	g.btn("reset",Rect2(820,36,101,45),str(roundi(g.zoom*100))+"%")
	g.btn("plus",Rect2(930,36,48,45),"",true,false,"plus")
	g.panel(Rect2(29,805,972,66),g.PAPER,19,g.LINE,2,4)
	g.txt("完整预览" if overview else LABELS[tool],47,846,20,g.LEAF,true,106)
	var help="点击绿线或上方的墙面，移动一楼入户门" if key=="door" and design==Plan.ENTRY_TOOL else HELP[tool]
	g.txt("点击上方「返回编辑」继续施工" if overview else help,170,846,17,g.INK)
	g.txt("滚轮缩放   ·   右键拖动",736,846,16,g.HAZEL)
	if g.message!="":
		g.panel(Rect2(218,724,591,52),g.INK,14)
		g.txt(g.message,218,758,17,g.PAPER,true,591)
	if confirming:
		g.draw_rect(Rect2(0,0,1440,900),Color("30252385"))
		g.buttons.clear()
		g.panel(Rect2(461,323,518,244),g.PAPER,24,g.INK,2,8)
		g.txt("放弃本次建造？",462,389,27,g.INK,true,516)
		g.txt("草稿会被清除，原房屋和金币保持不变。",462,436,18,g.HAZEL,false,516)
		g.btn("back",Rect2(521,479,185,52),"继续编辑",true,true)
		g.btn("abandon",Rect2(729,479,185,52),"放弃草稿")

func finish(g,apply:bool) -> void:
	if apply:
		var message=session.commit(Vector2i(g.player.at.floor()))
		if message!="":
			g.notify(message)
			if not session.plan.invalid_cells.is_empty():
				g.fit_house()
				overview=false
			return
	g.builder=null
	g.house.faces.clear()
	g.mode(true)
	g.fit_house()
	g.notify("建造已保存" if apply else "已取消建造，金币未变动")

func event(g,k:String) -> void:
	dragging=false
	if confirming:
		if k=="abandon":finish(g,false)
		elif k in ["back","discard"]:confirming=false
		return
	g.message=""
	if k.begins_with("tool"):
		tool=k.substr(4).to_int()
		design=variants()[0]
		overview=false
	elif k.begins_with("style"):
		design=k.substr(5).to_int()
		overview=false
	else:
		match k:
			"undo","redo":
				session.undo(k=="redo")
				g.house.faces.clear()
			"preview":overview=not overview
			"discard":
				if session.past.is_empty():finish(g,false)
				else:confirming=true
			"commit":finish(g,true)
			"plus","minus","reset":g.trigger(k)

func input(g,e:InputEvent) -> void:
	g.queue_redraw()
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if dragging:dragging=false
				else:event(g,"discard")
			KEY_Z:
				if e.ctrl_pressed:event(g,"redo" if e.shift_pressed else "undo")
			KEY_Y:
				if e.ctrl_pressed:event(g,"redo")
			KEY_ENTER,KEY_KP_ENTER:event(g,"commit")
			KEY_0:event(g,"reset")
			KEY_B:event(g,"preview")
	if not e is InputEventMouse:return
	g.mouse=e.position
	g.hover=g.key_at(e.position)
	g.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if g.hover!="" else Control.CURSOR_ARROW
	whole=e.shift_pressed
	if e is InputEventMouseMotion:
		if g.panning:g.move_camera(e.relative)
		return
	if not e is InputEventMouseButton:return
	if e.button_index==MOUSE_BUTTON_LEFT and e.pressed and g.hover!="":
		event(g,g.hover)
		return
	if confirming:return
	if e.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
		g.panning=e.pressed
		dragging=false
	elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
		g.change_zoom(.1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -.1)
	elif e.button_index==MOUSE_BUTTON_LEFT and not overview:
		if e.pressed:
			dragging=g.on_stage(e.position)
			start=g.unproject(e.position)
			g.message=""
		elif dragging:
			if g.on_stage(e.position):
				var edges=targets_at(g,e.position)
				var err=session.edit(KEYS[tool],edges,design,face)
				if err!="":g.notify(err)
				elif KEYS[tool]=="paper":
					for v in edges:g.house.faces[v[0] if v is Array else v]=v[1] if v is Array else face
				elif KEYS[tool]=="land":g.fit_house()
			dragging=false
