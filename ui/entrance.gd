extends RefCounted

# The approach is a real, reachable indoor cell. Only the last half-step is
# drawn across the threshold, so WASD and floor clicks never leave the plan.
const Plan=preload("res://building/floor_plan.gd")
const DURATION=.65
var approaching=false
var progress=0.0
var returning=false

func cancel() -> void:
	approaching=false
	progress=0.0
	returning=false

func step(e:Vector3i) -> Vector2:
	return Vector2(Plan.base(e))+Vector2(.5,.5)

func nearby(g) -> bool:
	var e=g.home.plan.entrance
	return e!=null and g.player.at.distance_to(step(e))<.86 and g.player.clear_segment(g.player.at,step(e))

func hit(g,e:Vector3i,point:Vector2) -> bool:
	var d=(point-g.project(Plan.midpoint(e)))/g.scale_room
	var z=d.x*(.5 if e.z==0 else -.5)-d.y
	return absf(d.x)<=16 and z>=0 and z<=120

func leave(g) -> void:
	var e=g.home.plan.entrance
	if e==null:return
	g.mode(true)
	if g.player.go_to(step(e))!="":
		g.notify("走不到入户门，请检查门前的通路")
		return
	approaching=true
	g.queue_redraw()

func arrive(g) -> void:
	var e=g.home.plan.entrance
	if e==null:return
	g.player.at=step(e)
	g.player.facing=1 if e.z==0 else 7
	returning=true
	progress=1.0
	g.queue_redraw()

func tick(g,dt:float) -> bool:
	if not approaching and not returning:return false
	var e=g.home.plan.entrance
	if e==null:
		cancel()
		return false
	if not g.player.route.is_empty():return false
	if g.player.at.distance_to(step(e))>.02:
		cancel()
		return true
	if returning:
		progress=maxf(0,progress-dt/DURATION)
		if progress==0:cancel()
	else:
		g.player.facing=5 if e.z==0 else 3
		progress=minf(1,progress+dt/DURATION)
		if progress==1:
			g.town.open(g,true)
			return true
	if progress>.36:g.player.frame=3+int(progress*12)%8
	else:g.player.frame=0
	return true

func feet(g) -> Vector2:
	var e=g.home.plan.entrance
	return g.project(g.player.at.lerp(Plan.midpoint(e),smoothstep(.36,1.0,progress)))

func frame() -> int:
	# Glass-panel door, ajar and open poses from the existing wall atlas.
	if progress>=.35:return 7
	return 12 if progress>=.12 else 2

func opening(g,e:Vector3i,at:Vector2) -> void:
	if progress<.12:return
	var f=g.scale_room
	var horizontal=Vector2(1 if e.z==0 else -1,.5)
	g.draw_set_transform_matrix(Transform2D(horizontal*f,Vector2.DOWN*f,at))
	var colour=g.seasons.blend(Color.WHITE,Color("747aa2"),g.house.night)
	g.draw_rect(Rect2(-14,-96,28,96),Color("b3e5ec")*colour)
	var season=g.seasons.season
	var x=1024*(season%2)+640+48*(e.z+1)+(192 if g.house.night>.54 else 0)
	var y=560*(season/2)+478
	g.draw_texture_rect_region(g.street.ART,Rect2(-14,-87,28,64),Rect2(x,y,48,80),colour)
	g.draw_texture_rect_region(g.street.ART,Rect2(-14,-23,28,24),Rect2(1024*(season%2),560*(season/2)+48,39,29),colour)
	g.draw_set_transform(Vector2.ZERO)

func plaque(g,e:Vector3i,at:Vector2) -> void:
	var f=g.scale_room
	var centre=at-Vector2(0,111)*f
	g.draw_set_transform(centre,0,Vector2.ONE*f)
	g.panel(Rect2(-11,-8,22,16),Color("28574a")*g.house.tint,4,Color("f4bd6a"),1.5)
	g.txt(str(int(g.town.data.places[0].number)),-11,4,12,g.PAPER,true,22)
	g.draw_set_transform(Vector2.ZERO)
	g.house.glow(g,centre,Vector2(60,55),Color(1,.78,.37,.45*g.house.night))
	if g.strolling:g.top_hits.append([g.Home.ENTRY,e])
