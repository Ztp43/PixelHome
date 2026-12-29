extends RefCounted
const Home=preload("res://home.gd")
const Plan=Home.Plan
const Stairs=preload("res://rendering/stairs.gd")
const DURATION=1.75
var direction=0
var progress=0.0
var returning=false
var choice=0
var preview_cell=null
var options=[]
const NOTES=["原来的家园","采光明亮的房间","屋顶下的小天地","安静的地下空间"]
const THEMES=["e9bb7c","aac99d","da9170","9daebd"]
var visible=false
var choosing=false
var target=-1
var walking_to=-1
var warning=""

func open(g) -> void:
	g.mode(true)
	visible=true
	warning=""
	target=g.home.level
	g.queue_redraw()

func stop() -> void:
	choosing=false
	walking_to=-1
	direction=0
	progress=0.0
	returning=false

func in_flight() -> bool:
	return direction!=0

func cancel_ascent() -> void:
	if direction>0:
		direction=-1
		returning=true

func arrive(g) -> void:
	g.player.stop()
	g.player.facing=0
	g.notify("已取消上楼" if returning else "已到达"+Home.LEVELS[g.home.level])
	stop()

func change_floor(g) -> void:
	var descending=Home.ELEVATION[walking_to]<Home.ELEVATION[g.home.level]
	var issue=g.home.travel(walking_to,g.player.at)
	if issue!="":
		stop()
		g.player.stop()
		g.notify(issue)
		return
	g.player.at=Vector2(g.home.plan.landing)+Vector2(.5,.5)
	g.home.resident_cell=g.home.plan.landing
	g.house.door_motion.clear()
	g.house.fading.clear()
	g.house.faces.clear()
	g.fit_house()
	if descending and g.home.plan.has_stairs():
		direction=-1
		progress=1.0
	else:arrive(g)

func tick(g,delta:float) -> void:
	if walking_to<0 or not g.player.route.is_empty():return
	if not in_flight():
		if g.player.at.distance_to(Vector2(g.home.plan.landing)+Vector2(.5,.5))>.06:
			stop()
			return
		g.player.stop()
		if Home.ELEVATION[walking_to]>Home.ELEVATION[g.home.level] and g.home.plan.has_stairs():
			direction=1
		else:change_floor(g)
		if not in_flight():return
	progress=clampf(progress+direction*minf(delta,.1)/DURATION,0,1)
	var dir=g.home.plan.uphill*direction
	var screen=Vector2(2*(dir.x-dir.y),dir.x+dir.y)
	g.player.facing=posmod(roundi(Vector2.DOWN.angle_to(screen)*4.0/PI),8)
	g.player.frame=3+floori((progress if direction>0 else 1-progress)*(Stairs.STEPS+1)*4)%8
	if direction>0 and progress>=1:change_floor(g)
	elif direction<0 and progress<=0:arrive(g)
	g.queue_redraw()

func event(g,key:String) -> void:
	warning=""
	if key in ["close","closeBottom"]:
		visible=false
	elif key=="corner":
		warning=g.home.align_stairs()
		if warning=="":
			visible=false
			g.fit_house()
			g.notify("楼梯已贴齐左上墙角")
	elif key=="relocate":
		g.fit_house()
		visible=false
		choosing=true
		choice=0
		preview_cell=null
	elif key.begins_with("floor"):
		target=key.substr(5).to_int()
	elif key=="go" and target!=g.home.level:
		warning=g.home.travel_error(target)
		if warning!="":return
		var entrance=Vector2(g.home.plan.landing)+Vector2(.5,.5)
		if g.player.at.distance_to(entrance)<=.06:g.player.stop()
		else:warning=g.player.go_to(entrance)
		if warning!="":return
		visible=false
		walking_to=target
		tick(g,0)

func input(g,e:InputEvent) -> void:
	g.queue_redraw()
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_F:
				visible=false
				choosing=false
			KEY_R:
				if choosing:choice+=1
			KEY_ENTER,KEY_KP_ENTER:
				if visible:event(g,"go")
			KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT:
				if visible:target=posmod(target+(1 if e.keycode in [KEY_RIGHT,KEY_DOWN] else -1),4)
		return
	if not e is InputEventMouse:return
	g.mouse=e.position
	g.hover=g.key_at(g.mouse)
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_RIGHT:
			visible=false
			choosing=false
		elif e.button_index==MOUSE_BUTTON_LEFT:
			if visible:event(g,g.hover)
			elif g.on_stage(g.mouse):
				var msg=g.home.move_stairs(Vector2i(g.unproject(g.mouse).floor()),choice)
				if msg=="":
					choosing=false
					g.notify("楼梯已沿墙安放")
				else:g.notify(msg)

func chip(g) -> void:
	var r=Rect2(30,111,156,48)
	g.btn("floors",r,"",true,true)
	for i in 4:
		g.draw_rect(Rect2(45+i*6,141-i*5,6,5+i*5),Color("ffdf99"))
	g.txt(Home.LEVELS[g.home.level],76,142,17,g.PAPER,true,62)
	g.panel(Rect2(143,121,28,28),Color("265246"),6)
	g.txt("F",143,141,15,g.PAPER,true,28)
	if walking_to>=0:
		g.panel(Rect2(334,731,360,44),g.INK,14)
		var status="前往"+Home.LEVELS[walking_to]+"   ·   Esc 停止"
		if direction>0:status="上楼至"+Home.LEVELS[walking_to]+"   ·   Esc 返回"
		if direction<0:status="正在回到楼梯口" if returning else "下楼至"+Home.LEVELS[walking_to]
		g.txt(status,334,760,17,g.PAPER,true,360)

func floor_map(g,index:int,origin:Vector2) -> void:
	var f=g.home.floor_data(index)
	var plan=f.plan if f!=null else Plan.new(Plan.WING_SIZE)
	var size=plan.bounds.size
	var center=Vector2(plan.bounds.position)+Vector2(size)*.5
	var scale=124.0/(size.x+size.y)
	var color=Color(THEMES[index])
	var s=Vector2(scale,scale*.5)
	for p in plan.tiles:
		var d=Vector2(p)+Vector2(.5,.5)-center
		var mid=origin+Vector2(d.x-d.y,(d.x+d.y)*.5)*scale
		var pts=PackedVector2Array([mid-Vector2(0,s.y),mid+Vector2(s.x,0),mid+Vector2(0,s.y),mid-Vector2(s.x,0)])
		g.draw_colored_polygon(pts,color.lightened(.18 if (p.x+p.y)%2 else .05))
		for dir in [Vector2i.LEFT,Vector2i.UP]:
			var edge=Plan.edge(p,dir)
			if not plan.present(edge):continue
			var a=pts[0]
			var b=pts[1 if dir==Vector2i.UP else 3]
			var h=Vector2(0,14 if plan.border.has(edge) else 7)
			g.draw_colored_polygon(PackedVector2Array([a,b,b-h,a-h]),color.darkened(.16 if dir.x else .04))
			g.draw_line(a-h,b-h,g.INK,1.6)
		if plan.has_stairs() and plan.stair_rect().has_point(p):g.draw_colored_polygon(pts,Color("93857b"))
		if f!=null and p==plan.landing:g.draw_circle(mid,3.8,Color("50594c"))
	if f!=null:
		for id in Home.COUNT:
			if f.items[id]==null or Home.type_of(id)!=0:continue
			var b=Home.rect(id,f.items[id])
			var offset=Vector2(b.position)+Vector2(b.size)*.5-center
			var loc=origin+Vector2(offset.x-offset.y,(offset.x+offset.y)*.5)*scale
			g.draw_circle(loc,clampf(scale*.45,1.6,5.0),g.LEAF)

func render(g) -> void:
	g.buttons.clear()
	if choosing:
		if g.on_stage(g.mouse):
			var cell=Vector2i(g.unproject(g.mouse).floor())
			if cell!=preview_cell:
				preview_cell=cell
				options=g.home.stair_options(g.home.plan,g.home.items,cell,g.home.resident_cell)
			var valid=not options.is_empty()
			g.diamond(Rect2i(cell,Vector2i.ONE),Color("8bca8399") if valid else Color("ff998599"),g.LEAF if valid else g.BRICK)
			if valid:
				var plan=options[choice%options.size()]
				g.diamond(plan.stair_rect(),Color("8bca8399"),g.LEAF)
				Stairs.draw(g,plan,true)
		g.panel(Rect2(211,106,620,45),g.LEAF,14)
		g.txt("点击绿色入口放置  ·  旁边需三格实墙  ·  R 换方向  ·  Esc 取消",211,135,17,g.PAPER,true,620)
		return
	g.draw_rect(Rect2(0,0,1440,900),Color("2b2729a1"))
	g.panel(Rect2(266,133,908,635),g.PAPER,29,g.INK,2,10)
	g.draw_texture_rect(g.HOUSE,Rect2(302,153,72,72),false)
	g.txt("家园楼层",384,202,30,g.INK,true)
	g.txt("持有金币  %d"%g.home.book.money,762,200,18,g.LEAF,true,260)
	g.btn("close",Rect2(1090,161,49,46),"",true,false,"close")
	for i in 4:
		var loc=Vector2(305+423*(i%2),245+157*(i/2))
		var r=Rect2(loc,Vector2(406,140))
		var f=g.home.floor_data(i)
		var k="floor"+str(i)
		g.buttons[k]=r
		var selected=target==i
		g.panel(r,g.PALE if selected else (Color("fff1cf") if g.hover==k else Color("fff5dd")),16,g.LEAF if selected else g.LINE,3 if selected else 1,2)
		floor_map(g,i,loc+Vector2(83,76))
		g.txt(Home.LEVELS[i],loc.x+165,loc.y+40,23,g.INK,true)
		if i==g.home.level:
			g.panel(Rect2(loc+Vector2(288,14),Vector2(100,30)),g.LEAF,12)
			g.txt("所在楼层",loc.x+288,loc.y+35,14,g.PAPER,true,100)
		var details="%d 格  ·  已摆 %d 件"%[f.plan.tiles.size(),Home.COUNT-f.items.count(null)] if f!=null else "新建 5 × 5 格"
		g.txt(details,loc.x+166,loc.y+78,17,g.HAZEL)
		var caption=NOTES[i] if f!=null else ("需先开通二楼" if i==2 and g.home.floor_data(1)==null else "%d 金币 · 永久开通"%Home.OPEN_COST)
		g.txt(caption,loc.x+166,loc.y+113,16,g.LEAF,true)
	var own=g.home.floor_data(target)!=null
	var issue=g.home.travel_error(target) if target!=g.home.level else ""
	var tip="选好楼层后，小人会沿墙边的台阶上下楼。各层共用仓库。"
	if target!=g.home.level and not own:tip="换层时支付 %d 金币，换层前可按 Esc 取消。"%Home.OPEN_COST
	if not g.home.plan.has_stairs():tip="旧布局空间不足，暂留入口。腾出三格墙边空地后可移动楼梯。"
	if g.hover=="corner":
		tip="把本层楼梯移到最上方的墙角，沿左上墙向下延伸。"
		if Home.plant_on_steps(g.home.plan.corner_entry(),g.home.items):
			tip="贴齐左上墙时，原本挡住台阶的龟背竹会一起移到梯旁。"
	if warning!="":issue=warning
	g.txt(issue if issue!="" else tip,307,604,18,g.BRICK if issue!="" else g.HAZEL,true,826)
	g.draw_line(Vector2(305,629),Vector2(1135,629),g.LINE,1.5)
	g.btn("relocate",Rect2(306,662,182,60),"移动本层楼梯",not g.home.locked)
	g.btn("corner",Rect2(503,662,153,60),"贴左上墙",not g.home.locked)
	g.btn("closeBottom",Rect2(671,662,153,60),"返回")
	var verb="当前楼层" if target==g.home.level else (("前往"+Home.LEVELS[target]) if own else ("支付 %d 金币并前往"%Home.OPEN_COST))
	g.btn("go",Rect2(844,662,290,60),verb,issue=="" and target!=g.home.level,issue=="" and target!=g.home.level)
