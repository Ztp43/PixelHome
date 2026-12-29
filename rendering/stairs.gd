extends RefCounted
const Plan=preload("res://building/floor_plan.gd")
const STEPS=10
const RISE=9.6
const HEIGHT=STEPS*RISE
const RAIL=28.0

# Along is measured in treads. Cross goes from the exposed edge to the wall.
static func uv(plan:Plan,along:float,cross:=0.0) -> Vector2:
	return Vector2(plan.landing)+Vector2(.5,.5)+Vector2(plan.uphill)*(.5+along*Plan.RUN/STEPS)+Vector2(plan.support)*cross

static func point(g,plan:Plan,along:float,cross:float,z:float) -> Vector2:
	return g.project(uv(plan,along,cross),z)

# Both directions follow the same tread centres, including the half-tile approach.
static func feet(g,plan:Plan,progress:float) -> Vector2:
	var beat=progress*(STEPS+1)
	var along=lerpf(-.5*STEPS/Plan.RUN,-.5,beat) if beat<1 else beat-1.5
	var step=maxf(0,beat-1)
	var rise=floorf(step)+smoothstep(.12,.65,fposmod(step,1))
	return point(g,plan,along,0,rise*RISE)

static func hit(g,plan:Plan,pos:Vector2) -> bool:
	if plan.landing==null:return false
	if Vector2i(g.unproject(pos).floor())==plan.landing:return true
	if not plan.has_stairs():return false
	var pts=PackedVector2Array()
	for cross in [-.5,.5]:
		pts.append(point(g,plan,0,cross,0))
		pts.append(point(g,plan,0,cross,RISE))
		pts.append(point(g,plan,STEPS,cross,0))
		pts.append(point(g,plan,STEPS,cross,HEIGHT))
	if Geometry2D.is_point_in_polygon(pos,Geometry2D.convex_hull(pts)):return true
	var a=point(g,plan,0,.37,RAIL)
	var b=point(g,plan,STEPS,.37,HEIGHT+RAIL)
	return Geometry2D.get_closest_point_to_segment(pos,a,b).distance_to(pos)<6*g.scale_room

static func face(g,points:Array,colour:Color,edge:Color) -> void:
	var poly=PackedVector2Array(points)
	g.draw_colored_polygon(poly,colour)
	poly.append(poly[0])
	g.draw_polyline(poly,edge,maxf(.8,g.scale_room))

static func handrail(g,plan:Plan,tint:Color) -> void:
	var f=g.scale_room
	var dark=Color("302526")*tint
	var iron=Color("423537")*tint
	for t in [.6,4.9,9.4]:
		var z=RAIL+t*RISE-9
		var mount=point(g,plan,t,.49,z)
		var arm=point(g,plan,t,.36,z)
		g.draw_circle(mount,3.6*f,dark)
		g.draw_circle(mount-Vector2(0,f),1.5*f,Color("8d7564")*tint)
		g.draw_polyline(PackedVector2Array([mount,arm,arm-Vector2(0,9*f)]),iron,f*2.6)
	var a=point(g,plan,.05,.36,RAIL)
	var b=point(g,plan,STEPS-.05,.36,HEIGHT+RAIL)
	g.draw_line(a+Vector2(0,3*f),b+Vector2(0,3*f),Color("513b3540")*tint,4*f)
	g.draw_line(a,b,dark,4.7*f)
	g.draw_line(a-Vector2(0,f),b-Vector2(0,f),Color("795d4c")*tint,1.45*f)
	for p in [a,b]:
		g.draw_circle(p,2.6*f,dark)
		g.draw_circle(p-Vector2(.5,1)*f,1.2*f,Color("a3866d")*tint)

static func draw(g,plan:Plan,preview:=false) -> void:
	var f=g.scale_room
	var tint=g.house.tint
	var riding=g.floors.in_flight() and not preview
	var front=plan.support.x+plan.support.y>0
	var rises_away=plan.uphill.x+plan.uphill.y<0
	var near=.5 if front else -.5
	var active=preview or g.floors.walking_to>=0 or (g.strolling and hit(g,plan,g.mouse))
	if preview:tint=Color("baffdaac")
	elif not riding and g.strolling:
		# Keep a resident passing behind a tall flight visible.
		if g.player.at.x+g.player.at.y<Vector2(plan.stair_rect().get_center()).dot(Vector2.ONE) and hit(g,plan,g.project(g.player.at,28)):
			tint.a=.46
	var ink=Color("65534c")*tint
	var light=Color("fff5db")*tint
	var seam=Color("95887c")*tint
	var lower=point(g,plan,0,near,0)
	var end=point(g,plan,STEPS,near,0)
	var high=point(g,plan,STEPS,near,HEIGHT)
	g.draw_line(lower+Vector2(0,2*f),end+Vector2(0,2*f),Color("4d2a2638")*tint,7*f)
	# Solid plaster carriage with a recessed trim and a timber skirting board.
	face(g,[lower,high,end],Color("c7b39b")*tint,ink)
	g.draw_line(lower.lerp(end,.16),high.lerp(end,.16),Color("e9d5ba")*tint,2.5*f)
	g.draw_line(lower,end,ink,4.3*f)
	g.draw_line(lower-Vector2(0,1.8*f),end-Vector2(0,1.8*f),Color("cc9461")*tint,2.6*f)
	if not front:handrail(g,plan,tint)
	for j in STEPS:
		var i=STEPS-j-1 if rises_away else j
		var z=(i+1)*RISE
		var a=point(g,plan,i,-near,z)
		var b=point(g,plan,i,near,z)
		var c=point(g,plan,i+1,near,z)
		var d=point(g,plan,i+1,-near,z)
		var drop=Vector2(0,RISE*f)
		face(g,[b+drop,b,c],Color("d2c1ac")*tint,seam)
		if rises_away:
			face(g,[a,b,b+drop,a+drop],Color("a4a09d" if i%2 else "b6b1ac")*tint,seam)
			g.draw_line(a+Vector2(0,2*f),b+Vector2(0,2*f),Color("897e7488")*tint,1.6*f)
			for k in 3:
				var pos=a.lerp(b,.14+.26*k+.035*((i*7+k)%5))+Vector2(0,5+(i+k)%3)*f
				g.draw_rect(Rect2(pos,Vector2(1.5,1)*f),Color("ded4c493")*tint)
		face(g,[a,b,c,d],Color("dedbd2" if i%2 else "ece4d7")*tint,ink)
		g.draw_line(a,b,light,2.1*f)
		g.draw_line(b,c,Color("fff1d7")*tint,1.3*f)
	if not rises_away:
		var back=point(g,plan,STEPS,-near,0)
		var top=point(g,plan,STEPS,-near,HEIGHT)
		face(g,[end,high,top,back],Color("cdbca8")*tint,ink)
		for k in [0,1,2]:
			var t=.1+k*.4
			var p=end.lerp(back,t)
			g.draw_line(p,p-Vector2(0,(HEIGHT-1)*f),Color("e3d1ba")*tint,1.6*f)
		g.draw_line(end,back,ink,4.3*f)
		g.draw_line(end-Vector2(0,1.8*f),back-Vector2(0,1.8*f),Color("cc9461")*tint,2.6*f)
		g.draw_line(high,top,light,2*f)
		# Looking towards the high end hides the tread surfaces. Keep the
		# stepped stone ends visible above the plaster on the near side.
		for i in STEPS:
			var z=(i+1)*RISE
			var a=point(g,plan,i,near,z)
			var b=point(g,plan,i+1,near,z)
			var thickness=Vector2(0,3.8*f)
			face(g,[a,b,b+thickness,a+thickness],Color("afa7a0")*tint,ink)
			g.draw_line(a,b,light,1.8*f)
	if active:
		g.draw_line(point(g,plan,0,-.5,1),point(g,plan,0,.5,1),Color("ffca64"),3*f)
	if riding:g.draw_player()
	if front:
		# The two camera-facing walls are normally cut away. Keep the sloped
		# section that carries the brackets so the rail has a visible support.
		var cap=Vector2(0,22*f)
		var base=Vector2(0,(6 if rises_away else -7)*f)
		var plaster=Color("f4e4c9")*tint
		var border=Color("b39578")*tint
		if rises_away:face(g,[lower,lower-base,high-base,high],plaster,ink)
		plaster.a*=.19 if riding or not rises_away else .51
		border.a*=.65
		face(g,[lower-base,lower-cap,high-cap,high-base],plaster,border)
		g.draw_line(lower-cap,high-cap,Color("f4e7d4")*tint,2*f)
		handrail(g,plan,tint)
