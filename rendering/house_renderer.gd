extends RefCounted
const Stairs=preload("res://rendering/stairs.gd")
const Plan=preload("res://building/floor_plan.gd")
const Home=preload("res://home.gd")
const BOARDS=preload("res://art/boards.png")
const WALLS=preload("res://art/walls.png")
const GLOW=preload("res://art/light.png")
var minute=-1
var tint=Color.WHITE
var night=0.0
var phase=""
var door_motion={}
var cutaway=false
var faces={}
var fading={}
var light_time=0.0

func time_of_day(value:int) -> void:
	minute=value
	var h=value/60.0
	night=1.0-smoothstep(5,8,h)+smoothstep(17,20,h)
	var warm=sin(night*PI)
	phase="晨曦" if h<8 else ("午后" if h>=12 else "上午")
	if h>=17:phase="黄昏"
	if h>=19:phase="夜晚"
	if h>=23 or h<5:phase="深夜"
	tint=Color.WHITE.lerp(Color("a3a0c4"),night*.88).lerp(Color("ffcca0"),warm*.5)

func tick(g,dt:float) -> void:
	light_time+=dt
	if minute<0 or light_time>=3:
		light_time=0
		var tm=Time.get_time_dict_from_system()
		var now=tm.hour*60+tm.minute
		if minute!=now and g.seasons.preview<0:
			time_of_day(now)
			g.queue_redraw()
	var plan=g.home.plan
	for e in fading.keys():
		var goal=fading[e][1]
		if fading[e][0]!=goal:
			fading[e][0]=move_toward(fading[e][0],goal,dt*6)
			g.queue_redraw()
		elif goal==1.0:fading.erase(e)
	for e in plan.walls:
		if plan.kind(e) not in Plan.DOORS:continue
		var close=g.player.at.distance_to(Plan.midpoint(e))<1.08
		var value=move_toward(door_motion.get(e,0.0),1.0 if close else 0.0,dt*6)
		if value!=door_motion.get(e,0.0):
			door_motion[e]=value
			g.queue_redraw()

func glow(g,p:Vector2,size:Vector2,c:Color) -> void:
	var s=size*g.scale_room
	g.draw_texture_rect(GLOW,Rect2(p-s*.5,s),false,c)

func ground(g,plan:Plan,grid:bool) -> void:
	var f=g.scale_room
	var screen=Rect2(-80,-90,1600,1100)
	for e in plan.border:
		if plan.border[e]>0:continue
		var a=g.project(Plan.base(e))
		if not screen.has_point(a):continue
		var b=g.project(Plan.base(e)+Plan.along(e))
		var height=Vector2(0,17*f)
		g.draw_colored_polygon(PackedVector2Array([a,b,b+height,a+height]),Color("854d40")*tint)
		for j in [3,9,15]:
			var off=Vector2(0,j*f)
			g.draw_line(a+off,b+off,[Color("f4bd80"),Color("bc7851"),Color("663d35")][(j-3)/6]*tint,4*f)
		g.draw_line(a+height+Vector2(0,4*f),b+height+Vector2(0,4*f),Color("52293527"),6*f)
	for p in plan.tiles:
		var center=g.project(Vector2(p)+Vector2(.5,.5))
		if not screen.has_point(center):continue
		var variant=posmod(p.x,2)+posmod(p.y,2)*2
		var src=Rect2(variant*132,68*plan.tiles[p],132,68)
		var finish=tint if plan.tiles[p]!=0 else (tint*[Color.WHITE,Color("f3ffee"),Color("ffdfc4"),Color("c8bfd4")][g.home.level])
		var size=Vector2(66.4,34.3)*f
		g.draw_texture_rect_region(BOARDS,Rect2(center-size*.5,size),src,finish)
	for e in plan.segments():
		if plan.border.get(e,1)<0:continue
		var a=g.project(Plan.base(e))
		var b=g.project(Plan.base(e)+Plan.along(e))
		for n in range(3):
			g.draw_line(a,b,Color("572c2210"),f*(28-n*9))
		if plan.kind(e) in Plan.WINDOWS:
			var mid=Vector2(Plan.base(e))
			var step=Vector2(Plan.along(e))
			var into=Vector2(Plan.normal(e))
			for j in range(1,4):
				var cell=Plan.base(e)+Plan.normal(e)*(j-1)
				if not plan.tiles.has(cell) or (j>1 and plan.present(Vector3i(cell.x,cell.y,e.z))):break
				var u=mid+into*(j-1)
				var c=Color("fff3bb").lerp(Color("b4cbff"),night)
				c.a=(1-j*.19)*(.36-night*.21)
				for k in range(2):
					var start=u+step*(.03+.5*k)+into*.035
					g.draw_colored_polygon(PackedVector2Array([g.project(start),g.project(start+step*.44),g.project(start+step*.44+into*.93),g.project(start+into*.93)]),c)
	if grid:
		for p in plan.tiles:
			if screen.has_point(g.project(p)):g.diamond(Rect2i(p,Vector2i.ONE),Color.TRANSPARENT,Color("714a393d"),.2)

func wall(g,plan:Plan,e:Vector3i,decor:int,state:Array) -> void:
	var f=g.scale_room
	var ext=plan.border.get(e,0)
	var k=plan.kind(e)
	var mid=Plan.midpoint(e)
	var at=g.project(mid)
	if not Rect2(-90,-20,1660,1180).has_point(at):return
	var face=faces.get(e,1) if ext==0 else (1 if ext>0 else 2)
	var design=plan.walls.get(e,[0,0,0])[face]
	var a=g.project(Plan.base(e))
	var b=g.project(Plan.base(e)+Plan.along(e))
	if ext<0 or (cutaway and ext==0):
		var col=Color("935e43") if k<=1 else (Color("63b6c6") if k in Plan.WINDOWS else Color("4c805a"))
		if ext==0 or k>1 or design!=0:
			g.draw_line(a,b,col,6*f)
			g.draw_line(a-Vector2(0,3*f),b-Vector2(0,3*f),Color("ffd18c"),2*f)
		return
	var frame=[0,0,1,2,3,4,5][k]
	if e==plan.entrance:
		frame=g.entrance.frame()
		g.entrance.opening(g,e,at)
	elif k in Plan.DOORS:
		var openness=door_motion.get(e,0.0)
		if openness>.7:frame+=5
		elif openness>.15:frame+=10
	elif k in Plan.WINDOWS and night>.59:frame+=5
	if k==6 and e.y!=4:frame=14 if night>.59 else 13
	var mult=tint
	if design==0:mult*=[Color.WHITE,Color("e5fffb"),Color("ffe0c2"),Color("cec5db")][g.home.level]
	var feet=g.project(g.action.anchor) if g.attached() else g.player_feet()
	var delta=(at-feet)/f
	var faded=ext==0 and g.strolling and abs(delta.x)<38 and delta.y>0 and delta.y<145
	if ext==0:
		var desired=.22 if faded else 1.0
		if faded or fading.has(e):
			if not fading.has(e):fading[e]=[1.0,desired]
			fading[e][1]=desired
			mult.a=desired if g.manual_test else fading[e][0]
	if ext==0 and not g.strolling and g.builder==null:mult.a=.55
	if ext==0 and plan.support.x+plan.support.y>0 and plan.stair_wall(e) and g.builder==null:
		mult.a=.14
	var dest=Rect2(at-Vector2(24,141)*f,Vector2(48,150)*f)
	g.draw_texture_rect_region(WALLS,dest,Rect2((design*2+e.z)*96,frame*300,96,300),mult)
	if e==plan.entrance:g.entrance.plaque(g,e,at)
	if ext>0 and g.home.level in [2,3]:
		var beam=Color("88543b") if g.home.level==2 else Color("736174")
		var cap=Vector2(0,118*f)
		g.draw_line(a-cap,b-cap,beam*tint,7*f)
		if posmod(e.x+e.y,3)==0 and not k in Plan.WINDOWS:
			g.draw_line(a,a-cap,beam*tint,6*f)
			g.draw_line(a+Vector2(f,0),a-cap+Vector2(f,0),beam.lightened(.24)*tint,1.4*f)
	# Vertical end grain caps at exposed wall corners.
	var next=e+Vector3i(Plan.along(e).x,Plan.along(e).y,0)
	if not plan.present(next) or plan.border.get(next,1)<0:
		var cap=Vector2(0,130*f)
		g.draw_line(b,b-cap,Color("714439")*mult,5.8*f)
		g.draw_line(b-Vector2(0,2*f),b-cap,Color("e4a763")*mult,3.7*f)
		g.draw_line(b-Vector2(f,4*f),b-cap-Vector2(f,0),Color("ffcf90")*mult,1.3*f)
	if decor>=0 and (not cutaway or ext==1):
		g.sprite_at(decor,state[decor],state,g.moving and g.selected==decor,true,g.selected==decor,mult.a)
	if k in Plan.WINDOWS:
		if ext==1:g.seasons.window(g,e,at,k)
		glow(g,at-Vector2(0,72*f),Vector2(86,144),Color(1,.91,.69,.13*(1-night)))

func paint(g,plan:Plan,state:Array,order:Array,valid:bool) -> void:
	# Keep furniture and its children together. Insert walls just before the
	# nearest footprint on the camera side, in back-to-front segment order.
	var in_front=false
	var pending=[]
	var art={}
	for id in range(22,26):
		if state[id]!=null:art[Plan.hanging(state[id])]=id
	for e in plan.segments():
		if plan.border.get(e,0)==1:wall(g,plan,e,art.get(e,-1),state)
		else:pending.append(e)
	pending.sort_custom(func(a,b):return a.x+a.y<b.x+b.y)
	for id in order:
		if id!=Home.ACTOR and Home.type_of(id) in [1,3]:continue
		if id==Home.ACTOR or Home.type_of(id)==0:
			var box:Rect2
			if id==Home.ACTOR:box=g.player.footprint()
			elif id==Home.STAIR:box=Rect2(plan.stair_rect())
			else:box=Rect2(Home.rect(id,state[id]))
			for e in pending.duplicate():
				var start=Vector2(Plan.base(e))
				if (e.z==0 and box.position.y>=start.y and box.end.x>start.x) or (e.z==1 and box.position.x>=start.x and box.end.y>start.y):
					wall(g,plan,e,art.get(e,-1),state)
					pending.erase(e)
		if id==Home.STAIR:
			Stairs.draw(g,plan)
			g.top_hits.append([Home.STAIR])
			if g.floors.in_flight():in_front=true
			continue
		if id==Home.ACTOR:
			g.draw_player()
			in_front=true
			continue
		g.sprite_at(id,state[id],state,g.moving and id==g.selected and valid,true,g.selected==id and not g.moving,1.0,in_front)
		if id==g.action.active:g.draw_activity(id)
		if id in [17,26]:
			var p=g.pos(id,state[id],state)-Vector2(0,60 if id==26 else 23)*g.scale_room
			glow(g,p,Vector2(186,162),Color(1,.73,.31,.16+.52*night))
			glow(g,p,Vector2(51,55),Color(1,.94,.64,.35+.57*night))
	for e in pending:wall(g,plan,e,art.get(e,-1),state)
