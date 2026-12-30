extends SceneTree
const Home=preload("res://home.gd")
const Plan=Home.Plan
const Session=preload("res://building/build_session.gd")
const Resident=preload("res://resident.gd")
var failures=0

func check(ok:bool,label:String) -> void:
	if ok:return
	failures+=1
	printerr("FAIL ",label)

func _initialize() -> void:
	var h=Home.new("")
	var first=Plan.DEFAULT_ENTRY
	var left=Vector3i(0,7,1)
	var original=h.snapshot().duplicate(true)
	var actor=Resident.new(h.items,h.plan)
	check(h.plan.entrance==first and h.plan.border[first]==1,"visible initial wall")
	check(actor.go_to(Plan.midpoint(first)+Vector2.DOWN*.5)=="","initial path")
	actor.at=Vector2(6.5,.5)
	actor.slide(Vector2.UP*2)
	check(actor.at.y>0 and actor.walkable(actor.at),"walking never escapes past the entrance")
	check(not h.place(8,[6,0,0]) and not h.place(24,Plan.anchor(first,1)),"reserve door and approach")
	var b=Session.new(h)
	for invalid in [Vector3i(10,1,1),Vector3i(7,10,0),Vector3i(5,4,0),Vector3i(0,2,1),Vector3i(0,4,1),Vector3i(5,0,0),Vector3i(1,0,0)]:
		check(b.edit("door",[invalid],Plan.ENTRY_TOOL)!="","reject hidden, occupied or unreachable wall "+str(invalid))
	check(b.edit("window",[first],4)!="" and b.edit("remove",[first])!="","cannot erase entrance")
	check(b.past.is_empty() and h.snapshot()==original,"failed edits are atomic")
	check(b.edit("door",[left],Plan.ENTRY_TOOL)=="" and b.plan.entrance==left,"relocate to left wall")
	b.undo()
	check(b.plan.entrance==first,"undo door")
	b.undo(true)
	check(b.plan.entrance==left and b.expense==0 and b.refund==0,"redo free move")
	check(b.commit()=="" and h.book.money==20,"free move persists")
	var loaded=Home.new("")
	check(loaded.decode(h.snapshot()) and loaded.plan.entrance==left,"retain moved entry on reload")
	h.book.money=500
	b=Session.new(h)
	check(b.edit("land",[Rect2i(-2,7,2,1)])=="" and b.plan.entrance==Vector3i(-2,7,1),"door follows extended facade")
	check(b.expense==2*Plan.LAND and b.commit()=="","pay for new tiles only")
	check(loaded.decode(h.snapshot()) and loaded.plan.entrance==Vector3i(-2,7,1),"reload expanded house")
	check(h.travel(1,Vector2(h.plan.landing)+Vector2(.5,.5))=="" and h.plan.entrance==null,"only ground level has street door")
	check(Session.new(h).edit("door",[Vector3i(2,0,0)],Plan.ENTRY_TOOL)!="","cannot add street door upstairs")
	var legacy=original.duplicate(true)
	legacy.floors[0].plan.erase("entrance")
	legacy.floors[0].items[5]=[6,0,0]
	check(loaded.decode(legacy),"read an old save with a television by the default door")
	check(loaded.plan.entrance!=null and loaded.plan.entrance!=first and loaded.items==legacy.floors[0].items,"no furniture displaced")
	var corrupt=original.duplicate(true)
	corrupt.floors[0].plan.entrance=[3,10,0]
	check(not loaded.decode(corrupt),"reject hidden stored entrance")
	var blocked=Home.new("")
	blocked.file="res://project.godot/not-a-directory.json"
	b=Session.new(blocked)
	check(b.edit("door",[left],Plan.ENTRY_TOOL)=="" and b.commit()!="" and blocked.plan.entrance==first,"failed write rolls back")
	print("ENTRANCE TESTS: ",failures," failures")
	quit(failures)
