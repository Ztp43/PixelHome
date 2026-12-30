extends SceneTree
const Town=preload("res://ui/town.gd")
var failures=0

func check(ok:bool,label:String) -> void:
	if ok:return
	failures+=1
	printerr("FAIL ",label)

func _initialize() -> void:
	var town=Town.new()
	town.build_streets()
	var actor=town.walker
	var grid=town.streets
	var seen={}
	check(grid.passage({})=="" and grid.safe_cells.size()==grid.tiles.size(),"connected streets")
	for i in town.doors.size():
		var place=town.data.places[i]
		check(not seen.has(town.address(i)),"unique street address")
		seen[town.address(i)]=true
		check(actor.walkable(town.doors[i]),"unobstructed door "+place.id)
		check(town.project(town.doors[i]).distance_to(town.centres[i])<=120,"door by building")
	check(town.data.places[0].id=="home","home pin")
	for tile in grid.tiles:
		var p=Vector2(tile)+Town.HALF
		check(town.unproject(town.project(p)).is_equal_approx(p),"street projection")
	for from in town.doors:
		for to in town.doors:
			actor.at=from
			check(actor.go_to(to)=="","reachable destination")
			for tick in 500:
				if actor.route.is_empty():break
				var before=actor.at
				actor.advance(.05)
				check(actor.clear_segment(before,actor.at),"stay on streets")
				var cell=Vector2i(actor.at.floor())
				if cell.x>town.data.river[0] and cell.x<town.data.river[1]:
					check(absi(cell.y)<=1,"cross water on the bridge")
			check(actor.at.is_equal_approx(to),"arrive at doorstep")
	check(actor.go_to(Vector2(.5,.5))!="","cannot cross fountain")
	check(actor.go_to(Vector2(9.5,5.5))!="","cannot cross river")
	actor.at=Vector2(9.5,.5)
	actor.slide(Vector2(0,10))
	check(actor.at.y<2 and actor.walkable(actor.at),"bridge rail collision")
	print("TOWN NAVIGATION TESTS: ",failures," failures")
	quit(failures)
