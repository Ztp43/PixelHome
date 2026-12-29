extends RefCounted

const Home = preload("res://home.gd")
const Plan=preload("res://building/floor_plan.gd")
var plan:Plan
const RADIUS := 0.19
const CLEARANCE := RADIUS + 0.01
const SPEED := 3.15
const HALF := Vector2(0.5,0.5)
const CELL := Vector2.ONE
const STEP_LENGTH := 1.55
const MOVE_KEYS = [KEY_W,KEY_A,KEY_S,KEY_D]

# Keep physics in floor coordinates; screen directions are only used for input and art.
var at := Vector2(5.98,4.47)
var facing := 0
var frame := 0
var idle := 0.0
var stride := 0.0
var route := PackedVector2Array()
var obstacles: Array[Rect2] = []
var grid := AStarGrid2D.new()
var keys := {}

func _init(state: Array,layout=null) -> void:
	plan=layout if layout!=null else Plan.new()
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	rebuild(state)

func stop() -> void:
	keys.clear()
	route.clear()
	stride = 0.0
	frame = 0
	idle = 0.0

func footprint() -> Rect2:
	return Rect2(at-CELL*RADIUS,CELL*RADIUS*2)

func rebuild(state: Array,layout=null) -> void:
	if layout!=null:plan=layout
	stop()
	obstacles.clear()
	# Doubled lattice: even positions are tile centers, the odd connectors
	# represent shared edges. Diagonals are introduced only by clear_segment.
	grid.region=Rect2i(plan.bounds.position*2,plan.bounds.size*2)
	grid.update()
	grid.fill_solid_region(grid.region,true)
	var furniture=Home.occupied(state)
	var occupied=plan.with_stairs(furniture)
	if plan.has_stairs():obstacles.append(Rect2(plan.stair_rect()).grow(RADIUS))
	for p in plan.tiles:
		if occupied.has(p):continue
		grid.set_point_solid(p*2,false)
		for d in [Vector2i.DOWN,Vector2i.RIGHT]:
			if plan.step_ok(p,d,occupied):grid.set_point_solid(p*2+d,false)
	for e in plan.segments():
		if plan.blocks(e):
			obstacles.append(Rect2(Vector2(Plan.base(e)),Vector2(Plan.along(e))).grow(RADIUS))
	for id in range(Home.COUNT):
		if state[id]!=null and Home.type_of(id)==0:
			obstacles.append(Rect2(Home.rect(id,state[id])).grow(RADIUS))
	var cell=Vector2i(at.floor())
	if plan.passage(furniture,cell)!="":plan.passage(furniture)
	if not walkable(at) or not plan.safe_cells.has(cell):
		var best := INF
		for p in plan.safe_cells:
			var center=Vector2(p)+HALF
			var dist = center.distance_squared_to(at)
			if dist<best:
				best=dist
				at=center

func walkable(point: Vector2) -> bool:
	if not plan.tiles.has(Vector2i(point.floor())):return false
	for obstacle in obstacles:
		if obstacle.has_point(point): return false
	return true

# Slab intersection against obstacles expanded by the width of the feet.
# Samples alone can miss a corner when cutting across the end of a table.
func clear_segment(a: Vector2, b: Vector2) -> bool:
	if not walkable(b): return false
	var motion := b-a
	for obstacle in obstacles:
		var low := 0.0
		var high := 1.0
		for k in range(2):
			if absf(motion[k]) < 0.000001:
				if a[k]<obstacle.position[k] or a[k]>=obstacle.end[k]:
					high = -1.0
					break
			else:
				var l: float = (obstacle.position[k]-a[k])/motion[k]
				var h: float = (obstacle.end[k]-a[k])/motion[k]
				low = maxf(low,minf(l,h))
				high = minf(high,maxf(l,h))
		if low<=high and high>0: return false
	return true

func go_to(point: Vector2) -> String:
	route.clear()
	if not plan.tiles.has(Vector2i(point.floor())): return "请点击屋内的地面"
	var target := Vector2i(point.floor())
	if plan.has_stairs() and plan.stair_rect().has_point(target):return "点击楼梯或按 F 选楼层"
	if grid.is_point_solid(target*2): return "这里有家具，换个落脚点吧"
	# Retain sub-tile accuracy, except for clicks too close to a wall or a leg.
	if not walkable(point):
		point = point.clamp(Vector2(target)+CELL*CLEARANCE,Vector2(target)+CELL*(1.0-CLEARANCE))
	if clear_segment(at,point):
		route.append(point)
		return ""
	var cells := grid.get_id_path(Vector2i(at.floor())*2,target*2)
	if cells.is_empty(): return "这条路被挡住了"
	var waypoints := PackedVector2Array()
	for cell in cells:
		if cell.x%2==0 and cell.y%2==0:waypoints.append(Vector2(cell)*.5+HALF)
	waypoints.append(point)
	# Use the furthest visible waypoint instead of zigzagging at tile centres.
	var cursor := at
	var first := 0
	while first<waypoints.size():
		var i := waypoints.size()-1
		while i>=first and not clear_segment(cursor,waypoints[i]):
			i -= 1
		if i<first:
			route.clear()
			return "这条路被挡住了"
		cursor = waypoints[i]
		route.append(cursor)
		first = i+1
	return ""

func key(code: int, pressed: bool) -> void:
	if pressed:
		route.clear()
		keys[code] = true
	else:
		keys.erase(code)

func slide(delta_pos: Vector2) -> void:
	# Small substeps plus sliding avoid both tunnelling and wall sticking.
	var steps := maxi(1,ceili(delta_pos.length()/0.055))
	var portion := delta_pos/steps
	for i in range(steps):
		if clear_segment(at,at+portion):
			at += portion
		else:
			for k in range(2):
				var dest := at
				dest[k] += portion[k]
				if clear_segment(at,dest): at=dest

func advance(dt: float) -> bool:
	var old := at
	var old_frame := frame
	var remaining := SPEED*minf(dt,0.1)
	var sx := int(keys.has(KEY_D))-int(keys.has(KEY_A))
	var sy := int(keys.has(KEY_S))-int(keys.has(KEY_W))
	if not keys.is_empty():
		route.clear()
		slide(Vector2(sx+2*sy,2*sy-sx).normalized()*remaining)
	else:
		while not route.is_empty() and remaining>0:
			var dest := route[0]
			var dist := at.distance_to(dest)
			if dist<=remaining:
				at=dest
				remaining-=dist
				route.remove_at(0)
			else:
				at=at.move_toward(dest,remaining)
				break
	var travel := at-old
	if travel.length_squared()>0.00000001:
		var screen := Vector2(2*(travel.x-travel.y),travel.x+travel.y)
		facing = posmod(roundi(Vector2.DOWN.angle_to(screen)*4.0/PI),8)
		idle=0
		stride=fposmod(stride+travel.length()/STEP_LENGTH,1.0)
		frame=3+floori(stride*8)
		return true
	stride=0
	idle=fposmod(idle+dt,4.4)
	frame = 2 if idle>3.75 and idle<3.89 else int(fmod(idle,2.2)>1.1)
	return old_frame!=frame
