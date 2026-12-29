extends SceneTree
const Home = preload("res://home.gd")
const Resident = preload("res://resident.gd")
const Activities = preload("res://activities.gd")
var errors := 0
func check(ok: bool,msg: String) -> void:
	if not ok:
		errors+=1
		printerr("FAIL "+msg)

func _initialize() -> void:
	var a=Home.new("")
	for i in range(Home.COUNT):
		if a.items[i]!=null: check(a.reason(i,a.items[i])=="","layout "+str(i)+" "+a.reason(i,a.items[i]))
	check(a.ordered(a.items).size()==Home.COUNT-a.items.count(null),"draw count")
	a.items.fill(null)
	check(a.place(2,[4,4,0]),"table")
	check(a.place(12,[3,4,0]),"rug")
	check(a.place(16,[2,0,1]),"vase")
	check(not a.place(6,[4,4,0]),"collision")
	check(not a.place(17,[2,0,2]),"occupied slot")
	for x in [3,4,5,6]:
		for y in [3,4,5]:
			if y==4 and x in [4,5]: continue
			check(a.place(6,[x,y,1]),"chair movement")
			var layer=a.ordered(a.items)
			if x in [4,5]: check((layer.find(6)<layer.find(2))==(y<4),"depth y")
			if y==4: check((layer.find(6)<layer.find(2))==(x<4),"depth x")
	check(a.place(2,[3,1,3]) and a.items[16][0]==2,"table rotation")
	check(a.store(2) and a.items[16]==null,"return child")
	check(a.undo() and a.items[16]!=null,"undo")
	check(a.undo(true) and a.items[16]==null,"redo")
	check(not a.place(0,[9,1,0]) and a.place(0,[9,1,1]),"bounds")
	check(not a.place(22,[2,0,3]) and a.place(22,[2,1,0]),"window")
	check(not a.place(25,[2,2,0]),"wall clash")
	var path = "user://test-"+str(Time.get_ticks_usec())+"/home.json"
	var b=Home.new(path)
	check(b.persist(),"initial save")
	var first=b.items.duplicate(true)
	check(b.store(2) and b.saved,"replace save")
	var c=Home.new(path)
	check(c.items==b.items and not c.locked,"read back")
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	c=Home.new(path)
	check(c.recovered and first==c.items,"backup")
	check(c.store(0) and c.saved,"recover save")
	c=Home.new(path)
	check(c.items[0]==null and not c.locked,"read recovered")
	var bad=first.duplicate(true)
	bad[0]=[-99,2,0]
	check(not c.decode({"version":1,"items":bad}),"invalid location")
	f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string('{"version":99}')
	f.close()
	check(Home.new(path).locked,"future save protection")
	test_resident()
	test_progress()
	test_activities()
	print("MODEL TESTS: ",errors," failures")
	quit(errors)

func test_resident() -> void:
	var room=Home.new("")
	var walker=Resident.new(room.items)
	room.layout_changed.connect(walker.rebuild)
	var start: Vector2=walker.at
	check(walker.walkable(start),"default spawn")
	for x in range(10):
		for y in range(10):
			walker.at=start
			var dest=Vector2(x+.35,y+.53)
			var result=walker.go_to(dest)
			if not walker.walkable(dest):
				check(result!="","reject occupied cell")
				continue
			if result!="":
				check(walker.grid.get_id_path(Vector2i(start),Vector2i(dest)).is_empty(),"reach every connected tile")
				continue
			var n=0
			while not walker.route.is_empty() and n<900:
				var origin=walker.at
				walker.advance(1.0/60)
				check(walker.clear_segment(origin,walker.at) and walker.walkable(walker.at),"walk without clipping")
				n+=1
			check(walker.at.is_equal_approx(dest),"arrive at exact clicked point")
	room.store_all()
	for k in [KEY_W,KEY_A,KEY_S,KEY_D]:
		walker.at=Vector2(5,5)
		walker.key(k,true)
		walker.advance(.1)
		var d=walker.at-Vector2(5,5)
		var v=Vector2((d.x-d.y)*32,(d.x+d.y)*16).normalized()
		check(v.is_equal_approx({KEY_W:Vector2.UP,KEY_A:Vector2.LEFT,KEY_S:Vector2.DOWN,KEY_D:Vector2.RIGHT}[k]),"keyboard screen direction")
		for i in range(50):walker.advance(.1)
		check(walker.walkable(walker.at),"boundary")
		walker.key(k,false)
		var where=walker.at
		walker.advance(.1)
		check(walker.at==where,"release stops")
	walker.at=Vector2(2.5,4.5)
	room.place(2,[4,4,0])
	room.place(12,[2,4,0])
	check(walker.walkable(Vector2(3.5,4.5)),"walk over rug")
	check(walker.go_to(Vector2(7.5,4.5))=="" and walker.route.size()>1,"route around table")
	walker.key(KEY_D,true)
	check(walker.route.is_empty(),"manual takeover")
	walker.key(KEY_D,false)
	walker.key(KEY_S,true)
	walker.key(KEY_D,true)
	walker.advance(.1)
	check(walker.facing==7,"diagonal facing")
	walker.stop()
	for xy in [Vector2(4.5,3.5),Vector2(4.5,5.5)]:
		walker.at=xy
		var order=room.ordered(room.items,walker.footprint())
		check((order.find(Home.ACTOR)<order.find(2))==(xy.y<4),"actor depth")
	walker.at=Vector2(5.5,4.5)
	walker.rebuild(room.items)
	check(walker.walkable(walker.at),"relocate after edit")
	room.store_all()
	walker.at=Vector2(3.5,3.5)
	room.place(6,[3,2,0])
	room.place(7,[3,4,0])
	room.place(8,[2,3,0])
	room.place(10,[4,3,0])
	check(walker.go_to(Vector2(2.5,2.5))!="" and walker.route.is_empty(),"no diagonal squeeze")
	room.store(10)
	check(walker.go_to(Vector2(7.5,3.5))=="","newly open route")
	room.undo()
	check(walker.route.is_empty(),"invalidate path on undo")
	check(not walker.walkable(Vector2(4.5,3.5)),"rebuild obstacles after undo")

func test_progress() -> void:
	var folder="user://migration-"+str(Time.get_ticks_usec())+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var legacy=folder+"home.json"
	var next=folder+"home_v2.json"
	var a=Home.new("")
	var v1=a.items.slice(0,30)
	v1[0]=null
	var data=JSON.stringify({"version":1,"items":v1})
	var file=FileAccess.open(legacy,FileAccess.WRITE)
	file.store_string(data)
	file.close()
	var b=Home.new(next,legacy)
	check(b.items.slice(0,30)==v1 and not b.locked and b.book.total()==30,"legacy layout")
	check(not b.place(30,[8,8,0]),"locked before purchase")
	check(b.acquire(30)!="" and b.book.money==20,"insufficient coins")
	check(b.acquire(33)!="" and b.book.wood==0,"insufficient materials")
	check(b.place(0,[0,4,3]),"decorating")
	check(b.book.money==60,"first quest")
	b.undo()
	b.undo(true)
	b.award(0)
	check(b.book.money==60,"no duplicate after undo")
	check(b.acquire(30)=="" and b.book.money==20,"buy")
	check(b.acquire(30)!="" and b.book.money==20,"duplicate blocked")
	for task in [1,2,3]:b.award(task)
	check(b.book.wood==4 and b.book.fabric==4,"task payout")
	for id in range(31,36):check(b.acquire(id)=="","collect "+str(id))
	check(b.book.money==5 and b.book.fabric==0 and b.book.wood==0,"balances")
	check(b.place(34,[6,8,0]) and b.place(35,[6,8,0]),"unlocked rug")
	b.undo()
	check(b.book.total()==36 and b.items[35]==null,"inventory not undone")
	b.undo(true)
	var loaded=Home.new(next,legacy)
	check(loaded.items==b.items and loaded.book.snapshot()==b.book.snapshot(),"v2 restore")
	check(FileAccess.get_file_as_string(legacy)==data,"unchanged v1")
	check(loaded.book.refresh("2099-01-01") and loaded.book.completed.is_empty() and loaded.book.total()==36,"daily rollover")
	check(not loaded.book.refresh("2098-01-02"),"clock rollback")
	var corrupt=b.book.snapshot()
	corrupt.owned=[30,30]
	check(not b.book.restore(corrupt),"duplicate acquisition rejected")

func test_activities() -> void:
	var room=Home.new("")
	var player=Resident.new(room.items)
	var action=Activities.new(player)
	room.layout_changed.connect(func(_state):action.cancel())
	room.layout_changed.connect(player.rebuild)
	for id in [0,1,4,6,7]:
		check(action.start(id,room.items)=="","default approach "+str(id))
		for i in range(150):
			player.advance(.05)
			action.tick(.05)
		check(action.active==id and player.walkable(player.at),"arrival")
		action.cancel()
	room.store_all()
	for id in range(30,36):room.book.owned.append(id)
	for id in Activities.ACTIONS:
		for turn in range(4):
			player.at=Vector2(1.5,1.5)
			check(room.place(id,[4,4,turn]),"place for interaction")
			check(action.start(id,room.items)=="","approach rotated")
			var n=0
			for i in range(90):
				player.advance(.06)
				if action.tick(.06)==id:n+=1
			check(n==1 and action.active==id and player.walkable(player.at),"once per use "+str(id))
			room.store(id)
			check(action.active<0 and action.pending<0,"cancel after layout changes")
	room.place(7,[4,4,0])
	room.place(8,[4,5,0])
	room.place(6,[3,4,0])
	room.place(10,[5,4,0])
	check(action.start(7,room.items)!="" and action.active<0,"blocked chair")
	room.store(8)
	action.start(7,room.items)
	action.cancel()
	check(action.pending<0 and player.route.is_empty(),"cancel en route")
