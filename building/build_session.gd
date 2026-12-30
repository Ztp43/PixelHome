extends RefCounted
const Plan=preload("res://building/floor_plan.gd")
var home
var plan:Plan
var items:Array
var past=[]
var future=[]
var expense=0
var refund=0
var finished=false
var start_plan:Plan
var start_items:Array
var start_bill:Dictionary
var balance:int:
	get:return home.book.money-expense+refund

func _init(owner) -> void:
	home=owner
	start_plan=home.plan
	start_items=home.items.duplicate(true)
	start_bill=start_plan.bill()
	plan=start_plan.copy()
	items=start_items.duplicate(true)

func calculate() -> void:
	expense=(plan.tiles.size()-start_plan.tiles.size())*Plan.LAND
	refund=0
	var current=plan.bill()
	var keys=start_bill.duplicate()
	keys.merge(current)
	for id in keys:
		var diff=(current.get(id,0)-start_bill.get(id,0))*Plan.price(id)
		if diff>0:expense+=diff
		else:refund-=diff

func undo(redo:=false) -> void:
	var src=future if redo else past
	if finished or src.is_empty():return
	var dst=past if redo else future
	dst.push_back([plan,items])
	var frame=src.pop_back()
	plan=frame[0]
	items=frame[1]
	calculate()

func expand(area:Rect2i) -> String:
	if not area.has_area() or area.get_area()>Plan.MAX_AREA:return "请缩小框选范围"
	var old=plan.border.duplicate()
	var linked=false
	for x in range(area.position.x,area.end.x):
		for y in range(area.position.y,area.end.y):
			var p=Vector2i(x,y)
			if plan.tiles.has(p):linked=true
			for d in Plan.DIRS:
				if old.has(Plan.edge(p,d)):linked=true
			if not plan.tiles.has(p):plan.tiles[p]=0
	if not linked:return "请紧贴原房屋扩建，角与角相接不通行"
	plan.outline()
	if plan.tiles.size()>Plan.MAX_AREA or plan.bounds.get_area()>65536:return "房屋已达本版地图容量上限"
	# A complete flight follows its supporting wall as one unit, never in pieces.
	if plan.has_stairs():
		var start=plan.landing+plan.uphill
		if old.has(Plan.edge(start,plan.support)):
			while plan.tiles.has(start+plan.support):
				start+=plan.support
				plan.landing+=plan.support
			if plan.stair_error()!="":return "请沿整座楼梯扩建，或先按 F 移动楼梯"
	# Carry each fitting along the normal of its previous exterior wall.
	var dests={}
	for e in old:
		if plan.border.has(e):continue
		var attached=plan.walls.has(e) or hanger(e)>=0 or e==plan.entrance
		if not attached:continue
		var dir=Plan.normal(e)*(-old[e])
		var step=Vector3i(dir.x,dir.y,0)
		var dest=e+step
		while plan.is_inside(dest):dest+=step
		if plan.border.get(dest,0)!=old[e] or dests.has(dest) or plan.walls.has(dest) or hanger(dest)>=0:
			return "外墙挂件迁移冲突，请调整范围或先取下挂件"
		dests[dest]=e
	for dest in dests:
		var e=dests[dest]
		if plan.entrance==e:plan.entrance=dest
		var id=hanger(e)
		if id>=0:items[id]=Plan.anchor(dest,items[id][-1])
		if plan.walls.has(e):
			plan.walls[dest]=plan.walls[e]
			plan.walls.erase(e)
	return ""

func hanger(e:Vector3i) -> int:
	for i in range(22,26):
		if items[i]!=null and Plan.hanging(items[i])==e:return i
	return -1

func entrance_cells() -> Dictionary:
	var solid=plan.with_stairs(home.occupied(items))
	return plan.flood(plan.landing,solid,false)

func change_edge(e:Vector3i,tool:String,design:int,face:int) -> String:
	var ext=plan.border.has(e)
	if not ext and not plan.is_inside(e):return "请选择已购地面上的格边"
	var row=plan.walls.get(e,[0,0,0]).duplicate()
	var id=hanger(e)
	if tool=="door" and design==Plan.ENTRY_TOOL:
		if home.level!=0:return "入户门只设在一楼"
		var issue=plan.entry_error(e)
		if issue!="":return issue
		if id>=0:return "请先取下墙上的挂饰"
		if not entrance_cells().has(Plan.base(e)):return "请先移开家具，留出到门口的通路"
		plan.entrance=e
		return ""
	if e==plan.entrance and tool in ["door","window","remove","hang"]:
		return "请选择「房门」中的入户门，将它移到另一段外墙"
	match tool:
		"wall","room":
			if ext or row[0]!=0:return ""
			row[0]=1
		"door","window":
			if ext and tool=="door":return "门的两边都需要有已购地板"
			if id>=0:return "这里已有挂饰，请先移动或收纳"
			if design not in (Plan.DOORS if tool=="door" else [4,5]):return "款式无效"
			row[0]=design
		"paper":
			if not plan.present(e):return "请先建墙"
			if design<0 or design>=Plan.PAPER.size():return "款式无效"
			row[face if not ext else (1 if plan.border[e]==1 else 2)]=design
		"remove":
			if id>=0:items[id]=null
			if ext:row=[0,0,0]
			else:
				plan.walls.erase(e)
				return ""
		"hang":
			if design<22 or design>25 or not home.book.is_owned(design):return "挂饰不可用"
			if home.item_level(design) not in [-1,home.level]:return "请先通过仓库将挂饰搬到本层"
			if not plan.hangable(e) or (id>=0 and id!=design):return "请选择无门窗和挂饰的可见墙面"
			items[design]=Plan.anchor(e,1)
			return ""
		_:return "工具无效"
	if row==[0,0,0]:plan.walls.erase(e)
	else:plan.walls[e]=row
	return ""

# Entire drag, including moved decor, succeeds or rolls back as one operation.
func edit(tool:String,targets:Array,design:=0,face:=1) -> String:
	if finished or targets.is_empty():return "请先选择目标"
	var prior=[plan,items]
	plan=plan.copy()
	items=items.duplicate(true)
	var problem=""
	for v in targets:
		match tool:
			"land":problem=expand(v)
			"floor":
				if not plan.tiles.has(v):problem="请在已购地面铺设"
				elif design<0 or design>=Plan.TILE.size():problem="款式无效"
				else:plan.tiles[v]=design
			_:
				if v is Array:problem=change_edge(v[0],tool,design,v[1])
				else:problem=change_edge(v,tool,design,face)
		if problem!="":break
	if problem=="":problem=plan.stair_error()
	if problem=="" and plan.entrance!=null:problem=plan.entry_error(plan.entrance)
	if problem=="":
		for id in items.size():
			if items[id]!=null:
				problem=home.reason(id,items[id],items,plan)
				if problem!="":
					problem=home.NAMES[id]+" · "+problem
					break
	if problem!="" or (plan.entrance==prior[0].entrance and plan.tiles==prior[0].tiles and plan.walls==prior[0].walls and items==prior[1]):
		plan=prior[0]
		items=prior[1]
		return problem
	past.append(prior)
	if past.size()>home.LIMIT:past.pop_front()
	future.clear()
	calculate()
	return ""

func commit(from=null) -> String:
	if finished or start_plan!=home.plan or start_items!=home.items:return "布局已改变，请重新进入建造"
	if home.locked:return "存档处于只读保护"
	calculate()
	if balance<0:return "还差 %d 金币，请调整方案"%(-balance)
	var issue=plan.passage(home.occupied(items),from)
	if issue!="":return issue
	if past.is_empty():
		finished=true
		return ""
	var wallet=home.book.money
	home.book.money=balance
	home.plan=plan
	home.items=items
	if not home.persist():
		home.book.money=wallet
		home.plan=start_plan
		home.items=start_items.duplicate(true)
		return "保存失败，未扣款，草稿已保留"
	home.saved=true
	home.past.clear()
	home.future.clear()
	home.layout_changed.emit(items)
	finished=true
	return ""
