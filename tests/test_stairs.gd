extends SceneTree
const Home=preload("res://home.gd")
const Actor=preload("res://resident.gd")
const Session=preload("res://building/build_session.gd")
const Plan=Home.Plan
const Stairs=preload("res://rendering/stairs.gd")
var failures=0

func check(ok:bool,label:String) -> void:
	if ok:return
	failures+=1
	printerr("FAIL ",label)

func _initialize() -> void:
	test_obstacles()
	test_construction()
	test_migration()
	test_corner()
	print("STAIR TESTS: ",failures," failures")
	quit(failures)

func test_corner() -> void:
	var h=Home.new("")
	var old=h.items.slice(0,30,true)
	old[3]=[1,0,0]
	old[27]=[0,2,0]
	var expected=old.duplicate(true)
	expected[27]=[1,1,0]
	check(h.decode({"version":1,"items":old}),"load starter room before stairs")
	check(h.plan.stair_rect()==Rect2i(0,0,1,3) and h.plan.support==Vector2i.LEFT,"top corner along left wall")
	check(h.items.slice(0,30)==expected and old[27]==[0,2,0],"only shift original plant")
	var imported=h.snapshot().duplicate(true)
	imported.erase("stair_revision")
	imported.floors[0].items[27]=[0,2,0]
	imported.floors[0].plan.landing=[1,9]
	imported.floors[0].plan.stair=[1,0,0,1]
	check(h.decode(imported) and h.plan.landing==Home.DEFAULT_STAIRS and h.items[27]==[1,1,0],"correct old automatic front placement")
	imported.stair_revision=2
	check(h.decode(imported) and h.plan.landing==Vector2i(1,9) and h.items[27]==[0,2,0],"respect subsequent manual move to same position")
	check(h.move_stairs(Vector2i(9,8))=="","manual placement")
	var saved=h.snapshot()
	saved.erase("stair_revision")
	check(h.decode(saved) and h.plan.landing==Vector2i(9,8),"keep explicit stair overrides")
	check(h.items[27]==[0,2,0] and h.place(8,[1,1,0]),"obstruct alternative plant location")
	var prior=h.snapshot().duplicate(true)
	check(h.align_stairs()!="" and h.snapshot()==prior,"do not overwrite another item")
	h.store(8)
	check(h.align_stairs()=="" and h.plan.landing==Vector2i(0,3) and h.items[27]==[1,1,0],"snap existing stair")
	h=Home.new("")
	h.store_all()
	h.book.money=500
	var b=Session.new(h)
	check(b.edit("land",[Rect2i(4,-6,5,6)])=="" and b.commit()=="","expand above the initial corner")
	check(h.align_stairs()=="" and h.plan.stair_rect()==Rect2i(4,-6,1,3),"use actual highest corner of L-shaped rooms")

func test_obstacles() -> void:
	var h=Home.new("")
	var plan=h.plan
	var actor=Actor.new(h.items,plan)
	var entry=Vector2(plan.landing)+Actor.HALF
	check(plan.stair_rect()==Rect2i(0,0,1,3),"full run along left wall")
	check(actor.go_to(entry)=="","landing reachable from spawn")
	for n in 200:actor.advance(.05)
	check(actor.at.is_equal_approx(entry),"arrive at landing")
	for i in range(1,Plan.RUN+1):
		var cell=plan.landing+plan.uphill*i
		var point=Vector2(cell)+Actor.HALF
		check(not actor.walkable(point) and actor.go_to(point)!="","no click path through step "+str(i))
		check(not h.place(8,[cell.x,cell.y,0]),"no furniture on stairs")
	actor.slide(Vector2(plan.uphill)*4)
	check(actor.at.y>=3+Actor.RADIUS and actor.at.y<3.3,"no manual tunneling into staircase")
	check(not h.place(13,[0,0,3]) and not h.place(22,[0,1,3,2]),"no rug or wall art inside staircase")
	var sorted=h.ordered(h.items,Rect2(),plan.stair_rect())
	check(sorted.count(Home.STAIR)==1 and sorted.find(Home.STAIR)<sorted.find(27),"stair depth")
	var before=plan.snapshot()
	check(h.move_stairs(Vector2i(5,5))!="" and plan.snapshot()==before,"no free-standing flight")
	h.store_all()
	check(h.stair_options(plan,h.items,Vector2i(4,0)).size()==1,"do not run steps through street entrance")
	var relocate=Session.new(h)
	check(relocate.edit("door",[Vector3i(9,0,0)],Plan.ENTRY_TOOL)=="" and relocate.commit()=="","move front door before rotating stairs")
	plan=h.plan
	for entry_cell in [Vector2i(9,9),Vector2i(4,0)]:
		var options=h.stair_options(plan,h.items,entry_cell)
		check(options.size()==2,"two orientations available at "+str(entry_cell))
		for i in options.size():
			var option=options[i]
			check(h.move_stairs(entry_cell,i)=="" and h.plan.uphill==option.uphill,"rotate flight")
			check(option.copy().snapshot()==option.snapshot(),"draft keeps orientation")
			for step in Stairs.STEPS:
				var tile=Vector2i(Stairs.uv(option,step+.5).floor())
				check(option.stair_rect().has_point(tile),"tread remains on footprint")
			var restored=Home.new("")
			check(restored.decode(h.snapshot()) and restored.plan.snapshot()==h.plan.snapshot(),"reload orientation")
	h.file="res://project.godot/invalid.json"
	before=h.plan.snapshot()
	check(h.move_stairs(Vector2i(9,9))!="" and h.plan.snapshot()==before,"restore saved flight on write failure")

func test_construction() -> void:
	var h=Home.new("")
	h.store_all()
	h.book.money=1000
	var b=Session.new(h)
	check(b.edit("window",[Vector3i(0,1,1)],4)!="","handrail needs solid wall")
	check(b.edit("door",[Vector3i(0,1,0)],2)!="","no door through flight")
	check(b.edit("wall",[Vector3i(0,3,0)])!="","unobstructed first step")
	check(b.edit("land",[Rect2i(-1,0,1,2)])!="","no partial wall removal")
	check(b.past.is_empty() and b.expense==0,"unsuccessful edits are free and atomic")
	check(b.edit("land",[Rect2i(-2,0,2,4)])=="" and b.plan.landing==Vector2i(-2,3),"moves with wall expansion")
	b.undo()
	check(b.plan.snapshot()==h.plan.snapshot(),"undo expansion restores stair")
	b.undo(true)
	check(b.commit()=="" and h.book.money==968,"only charge land")
	b=Session.new(h)
	var backing=[Vector3i(3,2,1),Vector3i(3,3,1),Vector3i(3,4,1)]
	check(b.edit("wall",backing)=="" and b.commit()=="","create partition")
	check(h.move_stairs(Vector2i(3,5))=="" and h.plan.support==Vector2i.LEFT,"move along partition")
	b=Session.new(h)
	check(b.edit("remove",[backing[1]])!="" and b.edit("paper",backing,1)=="","keep support but allow wallpaper")
	var bad=h.snapshot().duplicate(true)
	bad.floors[0].plan.stair=[0,-1,0,1]
	check(not Home.new("").decode(bad),"reject parallel wall and flight")
	bad=h.snapshot().duplicate(true)
	bad.floors[0].plan.walls.clear()
	check(not Home.new("").decode(bad),"reject missing backing in save")

func test_migration() -> void:
	var dir="user://stairs-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var legacy=dir+"home_v4.json"
	var next=dir+"home_v5.json"
	var h=Home.new("")
	h.book.money=430
	var old=h.snapshot().duplicate(true)
	old.version=4
	var floor_data=old.floors[0]
	floor_data.plan.erase("stair")
	floor_data.plan.landing=[9,8]
	floor_data.items[3]=[1,0,0]
	floor_data.items[27]=[0,2,0]
	var raw=JSON.stringify(old)
	var file=FileAccess.open(legacy,FileAccess.WRITE)
	file.store_string(raw)
	file.close()
	h=Home.new(next)
	check(not h.locked and h.plan.has_stairs() and h.plan.landing==Vector2i(9,8),"restore V4 at matching wall")
	check(h.items==floor_data.items and h.book.money==430,"preserve furniture and balance")
	check(h.persist() and FileAccess.get_file_as_string(legacy)==raw,"keep V4 file intact")
	var saved=Home.new(next)
	check(saved.plan.snapshot()==h.plan.snapshot() and saved.items==h.items,"reload migrated room")
	floor_data.items[6]=[9,7,0]
	check(h.decode(old) and h.plan.has_stairs() and h.plan.landing!=Vector2i(9,8) and h.items==floor_data.items,"find another wall around furniture")
	h=Home.new("")
	h.store_all()
	h.plan.walls.clear()
	for edge in h.plan.border:h.plan.walls[edge]=[4,0,0]
	old=h.snapshot()
	old.version=4
	old.floors[0].plan.erase("entrance")
	old.floors[0].plan.erase("stair")
	check(h.decode(old) and not h.plan.has_stairs() and h.plan.landing!=null,"no available backing keeps legacy entrance")
	check(Home.new("").decode(h.snapshot()),"can still load crowded floor")
	var b=Session.new(h)
	check(b.edit("remove",[Vector3i(0,0,1),Vector3i(0,1,1),Vector3i(0,2,1)])=="" and b.commit()=="","make space")
	check(h.move_stairs(Home.DEFAULT_STAIRS)=="" and h.plan.has_stairs(),"install when wall is clear")
