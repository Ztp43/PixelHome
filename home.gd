extends RefCounted
const Plan = preload("res://building/floor_plan.gd")
var plan = Plan.new()
var resident_cell = null
const Collection = preload("res://collection.gd")
# Furniture index is the stable instance ID for this first, one-of-each collection.
# Floor [x,y,turn], tabletop [host,local slot,turn], wall [edgeX,edgeY,side,height].
const NAMES = ["杏桃沙发","薄荷单人床","橡木长桌","双门衣柜","藏书架","复古电视柜","软垫木椅","青梨扶手椅","小圆凳","原木茶几","床头柜","藤木矮柜","赤陶方毯","苔绿长毯","蜂蜜圆毯","湖蓝门垫","野花瓶","奶油台灯","热茶杯","旧书一摞","草莓闹钟","小盆栽","山间晴日","胡桃挂钟","留言板","落日挂旗","暖光落地灯","龟背竹","衣帽架","编织收纳篮","向日葵","蜜桃绒椅","小熊玩偶","云朵软凳","花格地垫","森林书柜"]
const TABLES = {2:25,9:16,10:16,11:24}
const BAYS = [1,3,5,7,9]
const HEIGHT = [62,83,104]
const SAVE_VERSION = 5
const LEVELS = ["一楼","二楼","阁楼","地下室"]
const OPEN_COST = Plan.LAND*Plan.WING_SIZE*Plan.WING_SIZE
const DEFAULT_STAIRS = Plan.CORNER_ENTRY
const PLANT_BESIDE_STAIRS = [1,1,0]
const ELEVATION = [0,1,2,-1]
var level:=0
var other_floors:Dictionary={}
const COUNT = 36
var book := Collection.new()
signal rewarded(note: String)
const ACTOR = COUNT
const STAIR = COUNT+1
const ENTRY = COUNT+2
signal layout_changed(state: Array)
const SIZE_FLOOR = Plan.SIZE
const LIMIT = 64
var items: Array = []
var past: Array = []
var future: Array = []
var file: String
var recovered := false
var locked := false
var saved := true

func _init(target: String = "user://saves/home_v5.json",legacy: String = "user://saves/home.json") -> void:
	file = target
	plan.landing=DEFAULT_STAIRS
	plan.entrance=Plan.DEFAULT_ENTRY
	items.resize(COUNT)
	var layout := {
		0:[0,4,3], 1:[7,1,0], 2:[5,6,0], 3:[2,0,0], 4:[0,8,3], 6:[6,7,2],
		7:[3,2,0], 9:[2,4,3], 10:[9,1,0], 11:[4,0,0], 12:[1,3,3],
		14:[4,5,0], 16:[2,0,0], 17:[10,0,0], 18:[2,1,0], 19:[9,0,3],
		21:[11,1,0], 22:[7,0,0,1], 23:[5,0,0,2], 26:[0,6,0], 27:PLANT_BESIDE_STAIRS.duplicate(), 29:[7,4,0]
	}
	for id in layout:
		items[id] = layout[id]
	if file == "":
		return
	var source=file
	if source.ends_with("/home_v5.json") and not exists_save(source):
		source=file.get_base_dir().path_join("home_v4.json")
	if source.ends_with("/home_v4.json") and not exists_save(source):
		source=file.get_base_dir().path_join("home_v3.json")
	if source.ends_with("/home_v3.json") and not exists_save(source):
		source=file.get_base_dir().path_join("home_v2.json")
	if source.ends_with("/home_v2.json") and not exists_save(source):
		source=legacy
	for path in [source,source+".bak",source+".tmp"]:
		if not FileAccess.file_exists(path):
			continue
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(path)) != OK:
			continue
		var data = parser.data
		if data is Dictionary and data.get("version") is float and data.version > SAVE_VERSION:
			locked = true
			saved = false
			return
		if decode(data):
			recovered = path != source
			return
	if FileAccess.file_exists(source) or FileAccess.file_exists(source+".bak") or FileAccess.file_exists(source+".tmp"):
		locked = true
		saved = false

static func exists_save(path:String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak") or FileAccess.file_exists(path+".tmp")

# Only the active floor is edited. Others keep their plan and item array,
# never a second collection or wallet. Index 0 is always the original house.
func floor_data(index:int):
	if index==level:return {"plan":plan,"items":items}
	return other_floors.get(index)

func item_level(id:int) -> int:
	if items[id]!=null:return level
	for i in other_floors:
		if other_floors[i].items[id]!=null:return i
	return -1

func travel_error(index:int) -> String:
	if locked:return "存档处于只读保护"
	if index<0 or index>=LEVELS.size() or index==level:return "请选择其他楼层"
	if index==2 and floor_data(1)==null:return "请先开通二楼"
	if floor_data(index)==null and book.money<OPEN_COST:return "还差 %d 金币，可完成日常委托获得"%(OPEN_COST-book.money)
	return ""

func travel(index:int,feet:Vector2) -> String:
	var issue=travel_error(index)
	if issue!="":return issue
	if plan.landing==null or feet.distance_to(Vector2(plan.landing)+Vector2(.5,.5))>.06:return "请先走到楼梯口"
	var target=other_floors.get(index)
	var funds=book.money
	if target==null:
		var empty=[]
		empty.resize(COUNT)
		var wing=Plan.new(Plan.WING_SIZE)
		if index==3:wing.walls.clear()
		target={"plan":wing,"items":empty}
		book.money-=OPEN_COST
	var previous=level
	other_floors[previous]={"plan":plan,"items":items}
	other_floors.erase(index)
	plan=target.plan
	items=target.items
	level=index
	if not persist():
		if funds==book.money:other_floors[index]=target
		book.money=funds
		level=previous
		plan=other_floors[level].plan
		items=other_floors[level].items
		other_floors.erase(level)
		return "换层保存失败，原布局与金币已恢复"
	past.clear()
	future.clear()
	saved=true
	resident_cell=plan.landing
	layout_changed.emit(items)
	return ""

# Relocation, previews and legacy saves use the same placement rules.
func stair_options(layout:Plan,state:Array,cell:Vector2i,from=null,first_only:=false) -> Array:
	var options=[]
	if not layout.tiles.has(cell):return options
	var solid=occupied(state)
	if solid.has(cell):return options
	# Most cells on a large legacy plan have no wall. Only copy the layout
	# once a plausible first step is found.
	var candidate=null
	for dir in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		if not layout.tiles.has(cell+dir) or solid.has(cell+dir):continue
		var normal=Vector2i.ONE-dir.abs()
		for side in [-normal,normal]:
			if not layout.present(Plan.edge(cell+dir,side)):continue
			if candidate==null:
				candidate=layout.copy()
				candidate.landing=cell
			candidate.uphill=dir
			candidate.support=side
			if candidate.stair_error()!="":continue
			var clear=true
			for id in COUNT:
				if state[id]==null:continue
				if type_of(id)==1 and candidate.stair_rect().intersects(rect(id,state[id])):clear=false
				if type_of(id)==3 and candidate.stair_wall(Plan.hanging(state[id])):clear=false
			if not clear or candidate.passage(solid,from)!="":continue
			options.append(candidate)
			if first_only:return options
			candidate=null
	return options

static func plant_on_steps(entry:Vector2i,state:Array) -> bool:
	return entry==DEFAULT_STAIRS and state[27]==[0,2,0]

func corner_layout(layout:Plan,state:Array,from=null):
	var entry=layout.corner_entry()
	var next=state
	# The starter plant in the original 10x10 layout occupies the bottom step.
	# Stage its move with the flight so a failed placement cannot move it alone.
	var shift_plant=plant_on_steps(entry,state)
	if shift_plant:
		next=state.duplicate()
		next[27]=PLANT_BESIDE_STAIRS.duplicate()
	for candidate in stair_options(layout,next,entry,from):
		if candidate.uphill!=Vector2i.UP or candidate.support!=Vector2i.LEFT:continue
		if shift_plant and reason(27,next[27],next,candidate)!="":return null
		return {"plan":candidate,"items":next}
	return null

func migrate_stairs(layout:Plan,state:Array) -> Plan:
	var origin=layout.landing if layout.landing!=null else DEFAULT_STAIRS
	var cells=layout.safe_cells.keys()
	cells.sort_custom(func(a,b):return a.distance_squared_to(origin)<b.distance_squared_to(origin))
	for cell in cells:
		var options=stair_options(layout,state,cell,null,true)
		if not options.is_empty():return options[0]
	# Very dense old rooms keep their original accessible hatch until relocation.
	if layout.landing==null:layout.landing=cells[0]
	return layout

# 0.4.1 could automatically put the flight along an invisible front wall
# when the original plant blocked the corner. Replay that placement to
# distinguish it from other saved positions, once per imported layout.
func used_front_fallback(layout:Plan,state:Array) -> bool:
	if layout.tiles.size()!=Plan.SIZE*Plan.SIZE or layout.support not in [Vector2i.DOWN,Vector2i.RIGHT]:return false
	if not plant_on_steps(layout.corner_entry(),state):return false
	var original=layout.copy()
	original.landing=null
	if original.passage(occupied(state))!="":return false
	var generated=migrate_stairs(original,state)
	return generated.landing==layout.landing and generated.uphill==layout.uphill and generated.support==layout.support

func move_stairs(cell:Vector2i,choice:=0) -> String:
	if locked:return "存档处于只读保护"
	var options=stair_options(plan,items,cell,resident_cell)
	if options.is_empty():return "入口旁需要三格靠实墙的空地，并保持通路畅通"
	return install_stairs(options[posmod(choice,options.size())],items)

func align_stairs() -> String:
	if locked:return "存档处于只读保护"
	var aligned=corner_layout(plan,items,resident_cell)
	if aligned==null:return "请在最上方墙角沿左墙留出三格实墙和一格入口"
	return install_stairs(aligned.plan,aligned.items)

func install_stairs(candidate:Plan,state:Array) -> String:
	if plan.landing==candidate.landing and plan.uphill==candidate.uphill and plan.support==candidate.support:return ""
	var original=plan
	var previous=items
	plan=candidate
	items=state
	if not persist():
		plan=original
		items=previous
		return "保存失败，楼梯位置没有改变"
	past.clear()
	future.clear()
	saved=true
	layout_changed.emit(items)
	return ""

func snapshot() -> Dictionary:
	var floors=[]
	for i in LEVELS.size():
		var f=floor_data(i)
		floors.append(null if f==null else {"plan":f.plan.snapshot(),"items":f.items})
	return {"version":SAVE_VERSION,"stair_revision":2,"level":level,"floors":floors,"collection":book.snapshot()}

func decode(data: Variant) -> bool:
	if not data is Dictionary or not Collection.valid_int(data.get("version")):return false
	var version=int(data.version)
	if version<1 or version>SAVE_VERSION:return false
	var decoded_book=Collection.new()
	if version>1 and not decoded_book.restore(data.get("collection")):return false
	var floors=[data]
	var current=0
	if version>=4:
		if not Collection.valid_int(data.get("level")) or data.level>=LEVELS.size():return false
		current=int(data.level)
		if not data.get("floors") is Array or data.floors.size()!=LEVELS.size():return false
		floors=data.floors
		if floors[0]==null or floors[current]==null or (floors[2]!=null and floors[1]==null):return false
	var seen={}
	var decoded={}
	for i in floors.size():
		if floors[i]==null:continue
		var f=decode_floor(floors[i],version,i,decoded_book,seen)
		if f==null:return false
		decoded[i]=f
	if version==5 and not data.has("stair_revision") and used_front_fallback(decoded[0].plan,decoded[0].items):
		var aligned=corner_layout(decoded[0].plan,decoded[0].items)
		if aligned!=null:decoded[0]=aligned
	if decoded[0].plan.entrance==null:fit_entrance(decoded[0].plan,decoded[0].items)
	level=current
	plan=decoded[current].plan
	items=decoded[current].items
	decoded.erase(current)
	other_floors=decoded
	book=decoded_book
	book.refresh(Time.get_date_string_from_system())
	return true

func fit_entrance(layout:Plan,state:Array) -> void:
	# Old saves keep every fitting. Prefer the starter wall, then the nearest
	# reachable free exterior segment. M remains usable on fully packed plans.
	if layout.passage(occupied(state))!="":return
	var taken={}
	for id in range(22,26):
		if state[id]!=null:taken[Plan.hanging(state[id])]=true
	var score=INF
	for e in layout.border:
		if taken.has(e) or not layout.safe_cells.has(Plan.base(e)):continue
		if layout.entry_error(e)!="":continue
		var dist=Plan.midpoint(e).distance_squared_to(Plan.midpoint(Plan.DEFAULT_ENTRY))
		if dist<score:
			layout.entrance=e
			score=dist

func decode_floor(data,version:int,index:int,decoded_book,seen:Dictionary):
	if not data is Dictionary:return null
	var next_plan=Plan.new(Plan.SIZE if index==0 else Plan.WING_SIZE)
	if version>=3 and not next_plan.restore(data.get("plan")):return null
	if index!=0 and next_plan.entrance!=null:return null
	if version>=4 and next_plan.landing==null:return null
	if version==5 and not data.plan.has("stair"):return null
	if version<5:
		next_plan.uphill=Vector2i.ZERO
		next_plan.support=Vector2i.ZERO
		if version<4:next_plan.landing=null
	var rows=data.get("items")
	if not rows is Array or rows.size()!=(Collection.ORIGINAL if version==1 else COUNT):return null
	var decoded=[]
	for row in rows:
		var id=decoded.size()
		if row!=null:
			if seen.has(id) or not decoded_book.is_owned(id):return null
			seen[id]=true
			var wall=type_of(id)==3
			if not Plan.valid_row(row,4 if wall and (version>=3 or (row is Array and row.size()==4)) else 3):return null
			row=row.map(func(n):return int(n))
			if wall and row.size()==3:
				if row[0]<0 or row[0]>=BAYS.size() or row[2] not in [0,3]:return null
				row=Plan.anchor(Plan.hanging(row),row[1])
		decoded.append(row)
	decoded.resize(COUNT)
	for id in COUNT:
		if decoded[id]!=null and reason(id,decoded[id],decoded,next_plan)!="":return null
	if next_plan.passage(occupied(decoded))!="":return null
	if version<4:
		var aligned=corner_layout(next_plan,decoded)
		if aligned!=null:return aligned
	if version<5:next_plan=migrate_stairs(next_plan,decoded)
	return {"plan":next_plan,"items":decoded}

func persist() -> bool:
	if file == "":
		return true
	if locked:
		return false
	var root := ProjectSettings.globalize_path(file)
	if DirAccess.make_dir_recursive_absolute(root.get_base_dir()) != OK:
		return false
	var temp := root+".pending"
	var stream := FileAccess.open(temp,FileAccess.WRITE)
	if stream == null:
		return false
	var js := JSON.stringify(snapshot())
	stream.store_string(js)
	stream.close()
	if FileAccess.get_file_as_string(temp) != js:
		return false
	if FileAccess.file_exists(root) and not recovered:
		if DirAccess.copy_absolute(root,root+".bak") != OK:
			return false
	if DirAccess.rename_absolute(temp,root) != OK:
		return false
	recovered = false
	return true

func award(task: int) -> void:
	if locked:return
	var previous=book.snapshot()
	var event=book.award(task)
	if event!="":
		saved=persist()
		if saved:rewarded.emit(event)
		else:
			book.restore(previous)
			rewarded.emit("进度未保存，奖励未领取，请检查存档目录")

func acquire(id: int) -> String:
	if locked:return "存档处于只读保护"
	var before=book.snapshot()
	var problem=book.acquire(id)
	if problem!="":return problem
	saved=persist()
	if not saved:
		book.restore(before)
		return "保存失败，已退回本次花费"
	return ""

func furniture_state(local:Array) -> Dictionary:
	var frame={level:local}
	for i in other_floors:frame[i]=other_floors[i].items.duplicate(true)
	return frame

func restore_furniture(frame:Dictionary) -> void:
	items=frame[level]
	for i in other_floors:other_floors[i].items=frame[i]

func save_change(before: Array,decorate:=false,history=null) -> bool:
	if history==null:history=furniture_state(before)
	if items == before or locked:
		restore_furniture(history)
		return false
	var previous=book.snapshot()
	var event=book.award(0) if decorate else ""
	saved = persist()
	if not saved:
		restore_furniture(history)
		book.restore(previous)
		rewarded.emit("保存失败，已恢复原来的布置")
		return false
	past.push_back(history)
	if past.size() > LIMIT:
		past.pop_front()
	future.clear()
	layout_changed.emit(items)
	if event!="":rewarded.emit(event)
	return true

func undo(redo := false) -> bool:
	var src := future if redo else past
	var dest := past if redo else future
	if locked or src.is_empty() or plan.passage(occupied(src.back()[level]),resident_cell)!="":
		return false
	var previous=furniture_state(items.duplicate(true))
	restore_furniture(src.back())
	saved = persist()
	if not saved:
		restore_furniture(previous)
		rewarded.emit("保存失败，撤销记录未改变")
		return false
	dest.push_back(previous)
	src.pop_back()
	layout_changed.emit(items)
	return true

func store(id: int) -> bool:
	if items[id] == null:
		return false
	var before = items.duplicate(true)
	items[id] = null
	for child in children(id):
		items[child] = null
	return save_change(before)

func store_all() -> bool:
	var before = items.duplicate(true)
	items.fill(null)
	return save_change(before)

func children(id: int) -> Array:
	var result := []
	for child in range(16,22):
		if items[child] != null and items[child][0] == id:
			result.push_back(child)
	return result

static func type_of(id: int) -> int:
	if (id >= 12 and id <= 15) or id==34: return 1 # rug
	if id >= 16 and id <= 21: return 2 # tabletop
	if id >= 22 and id <= 25: return 3 # wall
	return 0

static func dims(id: int, r: int) -> Vector2i:
	var wh := Vector2i.ONE
	match id:
		0,2,3,4,5,9,11,15,34: wh = Vector2i(2,1)
		1: wh = Vector2i(2,3)
		12: wh = Vector2i(3,2)
		13: wh = Vector2i(3,1)
		14: wh = Vector2i(2,2)
	return wh if r%2==0 else Vector2i(wh.y,wh.x)

static func rect(id: int, row: Array) -> Rect2i:
	return Rect2i(Vector2i(row[0],row[1]),dims(id,row[2]))

static func occupied(state:Array) -> Dictionary:
	var blocked={}
	for i in state.size():
		if state[i]==null or type_of(i)!=0:continue
		var r=rect(i,state[i])
		for x in range(r.position.x,r.end.x):
			for y in range(r.position.y,r.end.y):blocked[Vector2i(x,y)]=true
	return blocked

func reason(id: int, row: Array, state: Array = items, layout=plan) -> String:
	if row.is_empty(): return "请选择合适的位置"
	var x: int = row[0]
	var y: int = row[1]
	var r: int = row[2]
	if r<0 or r>3: return "朝向无效"
	var kind := type_of(id)
	if kind == 2:
		if not TABLES.has(x) or state[x] == null: return "请放在桌子、茶几或矮柜上"
		if y < 0 or y >= dims(x,0).x: return "桌面空间不足"
		for j in range(16,22):
			if j!=id and state[j]!=null and state[j][0]==x and state[j][1]==y: return "这个桌面位置已有物品"
		return ""
	if kind == 3:
		var e=Plan.hanging(row)
		if layout.stair_wall(e):return "这段墙面要安装楼梯扶手"
		var height=row[1] if row.size()==3 else row[3]
		if r not in [0,3] or height<0 or height>=HEIGHT.size() or not layout.hangable(e):return "请挂在无门窗的墙面上"
		for j in range(22,26):
			if j!=id and state[j]!=null and Plan.hanging(state[j])==e:return "这段墙面已有挂饰"
		return ""
	var bounds := rect(id,row)
	if kind==0 and layout.entrance!=null and bounds.has_point(Plan.base(layout.entrance)):
		return "请给入户门留出一格空地"
	if layout.has_stairs() and layout.stair_rect().intersects(bounds):return "请避开实体楼梯"
	var trouble=layout.footprint(bounds)
	if trouble!="":return trouble
	for other in range(COUNT):
		if other!=id and state[other]!=null and type_of(other)==kind and rect(other,state[other]).intersects(bounds):
			return "与%s重叠" % NAMES[other]
	return ""

func placement_error(id:int,row:Array) -> String:
	if locked:return "存档处于只读保护"
	var problem=reason(id,row)
	if problem!="" or type_of(id)!=0:return problem
	var next=items.duplicate()
	next[id]=row
	return plan.passage(occupied(next),resident_cell)

func place(id: int,row: Array) -> bool:
	if not book.is_owned(id) or placement_error(id,row) != "": return false
	if type_of(id)==3 and row.size()==3:row=Plan.anchor(Plan.hanging(row),row[1])
	var before := items.duplicate(true)
	var history=furniture_state(before)
	var origin=item_level(id)
	if origin>=0 and origin!=level:
		var source=other_floors[origin].items
		for child in range(16,22):
			if source[child]!=null and source[child][0]==id:
				items[child]=source[child]
				source[child]=null
		source[id]=null
	items[id] = row.duplicate()
	return save_change(before,true,history)

# Sort separated floor rectangles back-to-front. Diagonally separated pairs
# do not occlude each other, so only one-axis separations impose an order.
func ordered(state: Array, actor := Rect2(), stairs := Rect2i()) -> Array:
	var order := []
	var floor_items := []
	var areas := {}
	for k in [3,1,0]:
		for i in range(COUNT):
			if state[i]!=null and type_of(i)==k:
				if k==0:
					floor_items.append(i)
					areas[i] = Rect2(rect(i,state[i]))
				else: order.append(i)
	if stairs.has_area():
		floor_items.append(STAIR)
		areas[STAIR]=Rect2(stairs)
	if actor.has_area():
		floor_items.append(ACTOR)
		areas[ACTOR] = actor
	while not floor_items.is_empty():
		var pick: int = floor_items[0]
		for i in floor_items:
			var a: Rect2 = areas[i]
			var behind := false
			for j in floor_items:
				if i==j: continue
				var b: Rect2 = areas[j]
				if (b.end.x<=a.position.x or b.end.y<=a.position.y) and a.end.x>b.position.x and a.end.y>b.position.y:
					behind = true
					break
			if not behind:
				pick = i
				break
		order.append(pick)
		for c in range(16,22):
			if state[c]!=null and state[c][0]==pick:
				order.append(c)
		floor_items.erase(pick)
	return order
