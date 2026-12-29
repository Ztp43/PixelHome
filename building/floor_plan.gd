extends RefCounted
# A segment starts at (x,y). Axis 0 extends along x, axis 1 along y.
# Walls store [structure, finish facing +axis normal, finish facing -normal].
const SIZE = 10
const DIRS = [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const WALL = 1
const DOORS = [2,3]
const WINDOWS = [4,5,6]
# V3 tariff IDs are immutable. Added designs/prices get new IDs, never reprice an old one.
const COST = [0,5,20,35,15,30,0]
const TILE = [0,1,1,1,3,3]
const PAPER = [0,2,2,2,4,4]
const LAND = 4
const MAX_AREA = 4096
var tiles := {}
var walls := {}
var border := {}
var bounds := Rect2i()
var invalid_cells := {}
var safe_cells := {}

func _init() -> void:
	for x in SIZE:
		for y in SIZE:tiles[Vector2i(x,y)]=0
	for i in range(3,7): walls[Vector3i(0,i,1)]=[6,0,0]
	outline()

static func base(e: Vector3i) -> Vector2i:
	return Vector2i(e.x,e.y)

static func along(e: Vector3i) -> Vector2i:
	return Vector2i.RIGHT if e.z==0 else Vector2i.DOWN

static func normal(e: Vector3i) -> Vector2i:
	return Vector2i.DOWN if e.z==0 else Vector2i.RIGHT

static func midpoint(e: Vector3i) -> Vector2:
	return Vector2(base(e))+Vector2(along(e))*.5

static func edge(p: Vector2i,dir: Vector2i) -> Vector3i:
	return Vector3i(p.x+maxi(0,dir.x),p.y+maxi(0,dir.y),absi(dir.x))

static func hanging(row: Array) -> Vector3i:
	if row.size()==3:
		var b=row[0]*2+1
		return Vector3i(b,0,0) if row[2]==0 else Vector3i(0,b,1)
	return Vector3i(row[0],row[1],int(row[2]==3))

static func anchor(e: Vector3i,height:int) -> Array:
	return [e.x,e.y,0 if e.z==0 else 3,height]

func outline() -> void:
	border.clear()
	bounds=Rect2i(0,0,SIZE,SIZE)
	for p in tiles:
		bounds=bounds.merge(Rect2i(p,Vector2i.ONE))
		for d in DIRS:
			if not tiles.has(p+d):border[edge(p,d)]=-d.x-d.y

func is_inside(e:Vector3i) -> bool:
	return tiles.has(base(e)) and tiles.has(base(e)-normal(e))

func kind(e:Vector3i) -> int:
	return walls[e][0] if walls.has(e) else 0

func present(e:Vector3i) -> bool:
	return border.has(e) or walls.has(e)

func hangable(e:Vector3i) -> bool:
	return present(e) and kind(e)<=1 and border.get(e,1)>0

func segments() -> Array:
	var result=border.keys()
	for e in walls:
		if not border.has(e):result.append(e)
	return result

func blocks(e:Vector3i) -> bool:
	return present(e) and kind(e) not in DOORS

func step_ok(cell:Vector2i,d:Vector2i,occupied:Dictionary) -> bool:
	return tiles.has(cell+d) and not occupied.has(cell+d) and not blocks(edge(cell,d))

func footprint(r:Rect2i) -> String:
	for x in range(r.position.x,r.end.x):
		for y in range(r.position.y,r.end.y):
			if not tiles.has(Vector2i(x,y)):return "超出已购地板范围"
			if (x>r.position.x and present(Vector3i(x,y,1))) or (y>r.position.y and present(Vector3i(x,y,0))):
				return "家具不能跨越墙体或门窗"
	return ""

# Rooms are structural regions, separated even by doors. Actual passage includes
# doors and excludes occupied cells. Isolated corners need not all be reachable.
func flood(start:Vector2i,occupied:Dictionary,structural:bool) -> Dictionary:
	var queue=[start]
	var seen={start:true}
	var head=0
	while head<queue.size():
		var p=queue[head]
		head+=1
		for d in DIRS:
			var q=p+d
			if seen.has(q) or not step_ok(p,d,occupied):continue
			if structural and present(edge(p,d)):continue
			seen[q]=true
			queue.append(q)
	return seen

func passage(occupied:Dictionary,from=null) -> String:
	invalid_cells.clear()
	safe_cells.clear()
	var regions={}
	var count=0
	for p in tiles:
		if regions.has(p):continue
		for q in flood(p,{},true):regions[q]=count
		count+=1
	var visited={}
	var best={}
	var preferred=from!=null and tiles.has(from) and not occupied.has(from)
	for p in ([from] if preferred else tiles.keys()):
		if visited.has(p) or occupied.has(p):continue
		var group=flood(p,occupied,false)
		var covered={}
		for q in group:
			visited[q]=true
			covered[regions[q]]=true
		if covered.size()==count:
			safe_cells=group
			return ""
		if covered.size()>best.size():best=covered
	for p in tiles:
		if not best.has(regions[p]):invalid_cells[p]=true
	return "红色房间无法进入，请开门或移开堵路的家具"

func snapshot() -> Dictionary:
	var data={"tiles":[],"walls":[]}
	for p in tiles:data.tiles.append([p.x,p.y,tiles[p]])
	for e in walls:data.walls.append([e.x,e.y,e.z]+walls[e])
	return data

static func valid_row(row,n:int) -> bool:
	if not row is Array or row.size()!=n:return false
	for v in row:
		if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or abs(v)>MAX_AREA or int(v)!=v:return false
	return true

func restore(data) -> bool:
	if not data is Dictionary or not data.get("tiles") is Array or not data.get("walls") is Array:return false
	if data.tiles.size()>MAX_AREA or data.walls.size()>4*MAX_AREA:return false
	tiles.clear()
	walls.clear()
	for row in data.tiles:
		if not valid_row(row,3) or row[2]<0 or row[2]>=TILE.size():return false
		var p=Vector2i(row[0],row[1])
		if tiles.has(p):return false
		tiles[p]=int(row[2])
	for x in SIZE:
		for y in SIZE:
			if not tiles.has(Vector2i(x,y)):return false
	outline()
	if flood(Vector2i.ZERO,{},true).size()!=tiles.size():return false
	if bounds.get_area()>65536:return false
	for row in data.walls:
		if not valid_row(row,6) or int(row[2]) not in [0,1]:return false
		var e=Vector3i(row[0],row[1],row[2])
		if walls.has(e) or row[3]<0 or row[3]>=COST.size():return false
		if row[4]<0 or row[4]>=PAPER.size() or row[5]<0 or row[5]>=PAPER.size():return false
		var k=int(row[3])
		if border.has(e):
			if k!=0 and k not in WINDOWS:return false
			if (row[5] if border[e]==1 else row[4])!=0:return false
		elif not is_inside(e) or k==0:return false
		walls[e]=[k,int(row[4]),int(row[5])]
	return true

func copy():
	var p=get_script().new()
	p.tiles=tiles.duplicate()
	p.walls=walls.duplicate(true)
	p.border=border.duplicate()
	p.bounds=bounds
	return p

func bill() -> Dictionary:
	var tally={}
	for v in tiles.values():
		if v:tally[v+10]=tally.get(v+10,0)+1
	for row in walls.values():
		if row[0]:tally[row[0]]=tally.get(row[0],0)+1
		for i in [1,2]:
			if row[i]:tally[20+row[i]]=tally.get(20+row[i],0)+1
	return tally

static func price(id:int) -> int:
	if id>=20:return PAPER[id-20]
	if id>=10:return TILE[id-10]
	return COST[id]
