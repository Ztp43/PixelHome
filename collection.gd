extends RefCounted
# One permanent copy of each design. The first 30 are the player's original collection.
const ORIGINAL = 30
const SHOP = {30:40,31:60,32:75}
const RECIPES = {33:[1,2],34:[0,2],35:[3,0]}
const TASKS = [
	["换个位置","摆放一件家具或改变它的位置",1,1],
	["歇歇脚","在沙发、椅子或小凳上坐一下",2,0],
	["午后小憩","在床上睡一觉",0,2],
	["书页之间","走到书架旁读一本书",1,1],
	["水族频道","摆出复古电视柜，看看小鱼",1,1]
]
const COINS = 40
var money := 20
var wood := 0
var fabric := 0
var owned := []
var completed := []
var day := ""

func _init() -> void:
	day=Time.get_date_string_from_system()

func is_owned(id: int) -> bool:
	return (id>=0 and id<ORIGINAL) or id in owned

func total() -> int:
	return ORIGINAL+owned.size()

func refresh(today: String) -> bool:
	if day>=today:return false
	day=today
	completed.clear()
	return true

func award(task: int) -> String:
	refresh(Time.get_date_string_from_system())
	if task<0 or task>=TASKS.size() or task in completed:return ""
	money+=COINS
	wood+=TASKS[task][2]
	fabric+=TASKS[task][3]
	completed.append(task)
	var reward="金币 +40"
	if TASKS[task][2]>0:reward+="    木材 +%d"%TASKS[task][2]
	if TASKS[task][3]>0:reward+="    布料 +%d"%TASKS[task][3]
	return reward

func acquire(id: int) -> String:
	if not SHOP.has(id) and not RECIPES.has(id):return "没有这个款式"
	if is_owned(id):return "已经收集过了"
	if SHOP.has(id):
		if money<SHOP[id]:return "金币不足，完成日常可以获得金币"
		money-=SHOP[id]
	else:
		var recipe=RECIPES[id]
		if wood<recipe[0] or fabric<recipe[1]:return "材料不足，可在日常中查看来源"
		wood-=recipe[0]
		fabric-=recipe[1]
	owned.append(id)
	return ""

func snapshot() -> Dictionary:
	return {"day":day,"completed":completed.duplicate(),"owned":owned.duplicate(),"money":money,"wood":wood,"fabric":fabric}

static func valid_int(v: Variant) -> bool:
	return typeof(v) in [TYPE_FLOAT,TYPE_INT] and v>=0 and v<1000000000 and v==int(v)

func restore(data: Variant) -> bool:
	if not data is Dictionary:return false
	for k in ["money","wood","fabric"]:
		if not valid_int(data.get(k)):return false
	if not data.get("day") is String or data.day.length()!=10:return false
	for k in ["owned","completed"]:
		if not data.get(k) is Array:return false
		var seen={}
		for v in data[k]:
			if not valid_int(v) or seen.has(int(v)):return false
			if k=="owned" and not (SHOP.has(int(v)) or RECIPES.has(int(v))):return false
			if k=="completed" and v>=TASKS.size():return false
			seen[int(v)]=true
	owned=data.owned.map(func(v):return int(v))
	completed=data.completed.map(func(v):return int(v))
	day=data.day
	money=int(data.money)
	wood=int(data.wood)
	fabric=int(data.fabric)
	return true
