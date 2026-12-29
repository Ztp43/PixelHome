extends SceneTree
const Home=preload("res://home.gd")
const Session=preload("res://building/build_session.gd")
const Actor=preload("res://resident.gd")
const Seasons=preload("res://rendering/seasons.gd")
var failures=0

func check(ok:bool,condition:String) -> void:
	if ok:return
	failures+=1
	printerr("FAIL ",condition)

func go(h,index:int) -> String:
	return h.travel(index,Vector2(h.plan.landing)+Vector2(.5,.5))

func _initialize() -> void:
	var folder="user://floors-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var legacy=folder+"home_v3.json"
	var target=folder+"home_v5.json"
	var old=Home.new("")
	old.book.money=450
	for i in range(30,36):old.book.owned.append(i)
	old.book.completed=[1,2,3]
	old.book.fabric=14
	old.book.wood=12
	var session=Session.new(old)
	session.edit("land",[Rect2i(-2,0,2,10)])
	session.edit("wall",[Vector3i(5,4,1)])
	check(session.commit()=="","prepare irregular legacy home")
	old.items[32]=[9,8,0]
	var plan=old.plan.snapshot()
	plan.erase("landing")
	plan.erase("stair")
	var raw=JSON.stringify({"version":3,"plan":plan,"items":old.items,"collection":old.book.snapshot()})
	var f=FileAccess.open(legacy,FileAccess.WRITE)
	f.store_string(raw)
	f.close()
	var h=Home.new(target)
	check(not h.locked and h.items==old.items and h.plan.tiles.size()==120,"v3 migration")
	check(h.book.snapshot()==old.book.snapshot() and h.plan.landing!=Vector2i(9,8),"wallet, collection, move stairs from occupied square")
	var funds=h.book.money
	var start=h.plan.landing
	var first=h.items.duplicate(true)
	check(h.travel(1,Vector2(20,20))!="" and h.book.money==funds,"no remote travel")
	check(go(h,2)!="" and h.book.money==funds,"attic dependency")
	check(not h.place(8,[start.x,start.y,0]),"stair footprint reserved")
	check(h.move_stairs(Vector2i(-3,5))!="" and h.move_stairs(Vector2i(9,8))!="","no out-of-bounds or occupied stairs")
	check(go(h,1)=="" and h.level==1 and h.book.money==funds-100,"first arrival")
	check(h.plan.tiles.size()==25 and h.items.count(null)==36,"new level clean")
	check(h.plan.landing==Vector2i(0,3) and h.plan.uphill==Vector2i.UP and h.plan.support==Vector2i.LEFT,"place new stair along upper left wall")
	check(h.place(2,[1,1,0]),"carry a furnished table across floors")
	check(h.items[16]==[2,0,0] and h.items[18]==[2,1,0] and h.item_level(2)==1,"tabletop moves with host")
	check(h.floor_data(0).items[2]==null and h.floor_data(0).items[18]==null,"no duplicate")
	check(h.undo() and h.floor_data(0).items==first and h.items[2]==null,"undo restores both")
	check(h.undo(true) and h.items[16]!=null and h.floor_data(0).items[16]==null,"redo both")
	var coins=h.book.money
	var build=Session.new(h)
	check(build.edit("hang",[Vector3i(3,0,0)],22)!="","no duplicate art in builder")
	check(build.edit("land",[Rect2i(5,1,2,2)])=="" and build.commit()=="","build on second floor")
	check(h.book.money==coins-16 and h.plan.tiles.size()==29 and h.floor_data(0).plan.tiles.size()==120,"shared ledger and independent footprint")
	var block=Session.new(h)
	var surround=[]
	for d in Home.Plan.DIRS:
		surround.append(Home.Plan.edge(h.plan.landing,d))
	check(block.edit("wall",surround)!="","do not cut stairs off from entrance")
	surround.erase(Home.Plan.edge(h.plan.landing,h.plan.uphill))
	check(block.edit("wall",surround)=="" and block.commit(Vector2i(1,0))!="","reject inaccessible stairs")
	check(h.move_stairs(Vector2i(2,2))!="","reject free-standing stairs")
	check(h.move_stairs(Vector2i(3,4))=="","move stairs")
	var previous=h.book.money
	check(go(h,0)=="" and h.plan.landing==start and h.items[2]==null,"return to first")
	check(go(h,1)=="" and h.plan.landing==Vector2i(3,4) and h.book.money==previous,"travel free after unlock")
	h.book.money=400
	check(go(h,2)=="" and go(h,3)=="" and h.book.money==200,"unlock remaining levels")
	check(h.plan.walls.is_empty(),"basement starts without windows")
	check(h.place(1,[1,1,0]),"unique bed")
	var saved=Home.new(target)
	check(not saved.locked and saved.level==3 and saved.book.snapshot()==h.book.snapshot(),"reload all")
	for i in range(4):
		var a=h.floor_data(i)
		var b=saved.floor_data(i)
		check(b!=null and a.items==b.items and a.plan.snapshot()==b.plan.snapshot(),"saved floor "+str(i))
		var actor=Actor.new(a.items,a.plan)
		check(actor.go_to(Vector2(a.plan.landing)+Vector2(.5,.5))=="","reachable landing "+str(i))
	check(FileAccess.get_file_as_string(legacy)==raw,"keep V3 unchanged")
	var bad=h.snapshot().duplicate(true)
	bad.floors[0].items[1]=[7,1,0]
	check(not saved.decode(bad),"duplicate furniture rejected")
	bad=h.snapshot().duplicate(true)
	bad.floors[1].plan.landing=[1,1]
	check(not saved.decode(bad),"occupied landing rejected")
	var broken=Home.new("")
	broken.file=legacy+"/invalid.json"
	broken.book.money=200
	check(go(broken,1)!="" and broken.book.money==200 and broken.level==0 and broken.floor_data(1)==null,"failed unlock rollback")
	h.file=broken.file
	check(go(h,1)!="" and h.level==3 and h.floor_data(1)!=null,"failed travel rollback")
	check(not h.place(2,[2,4,0]) and h.item_level(2)==1 and h.item_level(16)==1,"failed transfer rollback")
	var trap=Home.new("")
	trap.store_all()
	trap.resident_cell=trap.plan.landing
	check(trap.place(6,[1,3,0]),"close side of stair landing")
	check(not trap.place(10,[0,4,0]),"cannot wall off stair landing with furniture")
	var legacy_corner=Home.new("")
	legacy_corner.store_all()
	legacy_corner.place(6,[0,1,0])
	legacy_corner.place(7,[1,0,0])
	var sample={"version":3,"collection":legacy_corner.book.snapshot(),"items":legacy_corner.items,"plan":legacy_corner.plan.snapshot()}
	sample.plan.erase("landing")
	sample.plan.erase("stair")
	check(legacy_corner.decode(sample) and legacy_corner.plan.landing!=Vector2i.ZERO,"migrate past an isolated corner")
	check(Home.new("").decode(legacy_corner.snapshot()),"migrated corner reloads")
	var poor=Home.new("")
	check(go(poor,1)!="" and poor.book.money==20,"insufficient funds")
	var scenery=Seasons.new()
	for month in range(1,13):
		var today={"year":2026,"month":month,"day":16,"hour":13,"minute":43}
		scenery.update_calendar(today)
		var actual=scenery.weather
		check(scenery.season==[3,3,0,0,0,1,1,1,2,2,2,3][month-1],"month "+str(month))
		scenery.update_calendar(today)
		check(scenery.weather==actual and (month in [1,2,12] or actual!=3),"deterministic weather")
	print("FLOOR & SEASON TESTS: ",failures," failures")
	quit(failures)
