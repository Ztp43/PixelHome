extends RefCounted
const Home = preload("res://home.gd")
const Resident = preload("res://resident.gd")
const SEATS = [0,6,7,8,31,33]
const BOOKS = [4,35]
const ACTIONS = {0:"坐下",1:"睡一觉",4:"读书",5:"看电视",6:"坐下",7:"坐下",8:"坐下",31:"坐下",33:"坐下",35:"读书"}
const LABELS = {1:"正在午睡",4:"正在读书",5:"正在看电视",35:"正在读书"}
const FRONTS = [Vector2.DOWN,Vector2.LEFT,Vector2.UP,Vector2.RIGHT]
const FACING = [1,3,5,7]
var pending := -1
var active := -1
var elapsed := 0.0
var anchor := Vector2.ZERO
var turn := 0
var side := 0
var actor: Resident

func _init(person: Resident) -> void:
	actor=person

func cancel() -> void:
	if pending>=0 or active>=0: actor.stop()
	pending=-1
	active=-1
	elapsed=0.0

func nearest(items: Array) -> int:
	var dist=1.6
	var result=-1
	for i in ACTIONS:
		if items[i]==null: continue
		var r=Rect2(Home.rect(i,items[i]))
		var d=actor.at.distance_to(actor.at.clamp(r.position,r.end))
		if d<dist:
			dist=d
			result=i
	return result

func approaches(id: int,row: Array) -> Array[Vector2]:
	var area=Rect2(Home.rect(id,row))
	var center=area.get_center()
	var front: Vector2=FRONTS[row[2]]
	var across=Vector2(front.y,-front.x)
	var size=Home.dims(id,0)
	var spots: Array[Vector2]=[]
	for n in range(size.x):
		var pos=center+across*(n-(size.x-1)*.5)
		var edge=pos+front*(size.y*.5+.5)
		# Check the whole viewing lane: don't watch through a wardrobe.
		if id==5 and actor.walkable(edge) and actor.clear_segment(edge,edge+front):
			spots.append(edge+front)
		else:spots.append(edge)
	if id in SEATS or id==1:
		for sign_side in [-1,1]:
			for n in range(size.y):
				spots.append(center+sign_side*across*(size.x*.5+.5)+front*(n-(size.y-1)*.5))
	if id in [8,33]:spots.append(center-front)
	return spots

func start(id: int,items: Array) -> String:
	if not ACTIONS.has(id) or items[id]==null:return "请先把家具摆进房间"
	var same=active==id or pending==id
	cancel()
	if same:return ""
	actor.stop()
	var row=items[id]
	var best=INF
	var target=Vector2.ZERO
	var best_path=PackedVector2Array()
	for entrance in approaches(id,row):
		if not actor.walkable(entrance) or actor.go_to(entrance)!="":continue
		# A valid approach must touch the furniture from the same side of a wall.
		var area=Home.rect(id,row)
		var near=Vector2i(entrance.floor()).clamp(area.position,area.end-Vector2i.ONE)
		var side_cell=Vector2i(entrance.floor())
		var dir=(side_cell-near).sign()
		if actor.plan.blocks(Home.Plan.edge(near,dir)):continue
		var length=0.0
		var prev=actor.at
		for p in actor.route:
			length+=prev.distance_to(p)
			prev=p
		if length<best:
			best_path=actor.route.duplicate()
			best=length
			target=entrance
	actor.route=best_path
	if best==INF:
		return "家具旁没有通路，请留出一格空地"
	turn=row[2]
	var center=Rect2(Home.rect(id,row)).get_center()
	var front: Vector2=FRONTS[turn]
	var across=Vector2(front.y,-front.x)
	side=1 if (target-center).dot(across)>0 else -1
	anchor=center
	if id==0:anchor+=across*side*.43
	pending=id
	return ""

# Called after movement. Return the completed activity only on arrival.
func tick(dt: float) -> int:
	if active>=0:
		elapsed+=dt
		return -1
	if pending<0 or not actor.route.is_empty():return -1
	active=pending
	pending=-1
	elapsed=0
	actor.stop()
	actor.facing=FACING[turn] if active in SEATS else FACING[(turn+2)%4]
	return active

func status() -> String:
	if pending>=0:return "前往"+Home.NAMES[pending]
	if active>=0:return LABELS.get(active,"坐在"+Home.NAMES[active]+"上")
	return ""
