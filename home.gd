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
const SAVE_VERSION = 3
const COUNT = 36
var book := Collection.new()
signal rewarded(note: String)
const ACTOR = COUNT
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

func _init(target: String = "user://saves/home_v3.json",legacy: String = "user://saves/home.json") -> void:
	file = target
	items.resize(COUNT)
	var layout := {
		0:[0,4,3], 1:[7,1,0], 2:[5,6,0], 3:[1,0,0], 4:[0,8,3], 6:[6,7,2],
		7:[3,2,0], 9:[2,4,3], 10:[9,1,0], 11:[4,0,0], 12:[1,3,3],
		14:[4,5,0], 16:[2,0,0], 17:[10,0,0], 18:[2,1,0], 19:[9,0,3],
		21:[11,1,0], 22:[7,0,0,1], 23:[5,0,0,2], 26:[0,6,0], 27:[0,2,0], 29:[7,4,0]
	}
	for id in layout:
		items[id] = layout[id]
	if file == "":
		return
	var source=file
	if file.ends_with("/home_v3.json") and not exists_save(file):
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

func decode(data: Variant) -> bool:
	if not data is Dictionary or (data.get("version")!=1 and data.get("version")!=2 and data.get("version")!=SAVE_VERSION):
		return false
	var next_plan=Plan.new()
	if data.version==3 and not next_plan.restore(data.get("plan")):return false
	var prior=data.version==1
	var decoded_book=Collection.new()
	if not prior and not decoded_book.restore(data.get("collection")):return false
	var rows = data.get("items")
	if not rows is Array or rows.size() != (Collection.ORIGINAL if prior else COUNT):
		return false
	var decoded: Array = []
	for row in rows:
		if row != null:
			var wall=type_of(decoded.size())==3
			if not Plan.valid_row(row,4 if wall and (data.version==3 or (row is Array and row.size()==4)) else 3):return false
			row=row.map(func(n):return int(n))
			if wall and row.size()==3:
				if row[0]<0 or row[0]>=BAYS.size() or row[2] not in [0,3]:return false
				row=Plan.anchor(Plan.hanging(row),row[1])
		decoded.append(row)
	decoded.resize(COUNT)
	for id in range(COUNT):
		if decoded[id] != null and (not decoded_book.is_owned(id) or reason(id,decoded[id],decoded,next_plan) != ""):
			return false
	if next_plan.passage(occupied(decoded))!="":return false
	plan=next_plan
	items = decoded
	book=decoded_book
	book.refresh(Time.get_date_string_from_system())
	return true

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
	var js := JSON.stringify({"version":SAVE_VERSION,"plan":plan.snapshot(),"items":items,"collection":book.snapshot()})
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

func save_change(before: Array,decorate:=false) -> bool:
	if items == before or locked:
		items=before
		return false
	var previous=book.snapshot()
	var event=book.award(0) if decorate else ""
	saved = persist()
	if not saved:
		items=before
		book.restore(previous)
		rewarded.emit("保存失败，已恢复原来的布置")
		return false
	past.push_back(before)
	if past.size() > LIMIT:
		past.pop_front()
	future.clear()
	layout_changed.emit(items)
	if event!="":rewarded.emit(event)
	return true

func undo(redo := false) -> bool:
	var src := future if redo else past
	var dest := past if redo else future
	if locked or src.is_empty() or plan.passage(occupied(src.back()),resident_cell)!="":
		return false
	var previous=items
	items = src.back()
	saved = persist()
	if not saved:
		items=previous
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
		var height=row[1] if row.size()==3 else row[3]
		if r not in [0,3] or height<0 or height>=HEIGHT.size() or not layout.hangable(e):return "请挂在无门窗的墙面上"
		for j in range(22,26):
			if j!=id and state[j]!=null and Plan.hanging(state[j])==e:return "这段墙面已有挂饰"
		return ""
	var bounds := rect(id,row)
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
	items[id] = row.duplicate()
	return save_change(before,true)

# Sort separated floor rectangles back-to-front. Diagonally separated pairs
# do not occlude each other, so only one-axis separations impose an order.
func ordered(state: Array, actor := Rect2()) -> Array:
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
