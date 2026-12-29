extends RefCounted
const Home = preload("res://home.gd")
const Catalog = preload("res://collection.gd")
const TABS = ["日常委托","家具商店","手作工坊","收藏图鉴"]
const TIPS = ["摆一个新物件，或移动屋里的家具。","点沙发或任意椅凳。","点击床铺，床边要有空位。","点一下书架，让小人读一会儿。","仓库第 1 页有电视柜，先摆出来。"]
const TASK_ICON = [21,0,1,4,5]
const INK = Color("533e36")
const HAZEL = Color("916844")
const PAPER = Color("fffae9")
const LEAF = Color("326659")
const PALE = Color("e2ecd0")
const LINE = Color("dec9a2")
var visible := false
var page := 0
var sheet := 2
var info := ""

func open(g) -> void:
	g.mode(true)
	g.home.book.refresh(Time.get_date_string_from_system())
	info=""
	visible=true
	g.queue_redraw()

func event(g,key: String) -> void:
	info=""
	if key=="dismiss":
		visible=false
	elif key.begins_with("chapter"):
		page=key.substr(7).to_int()
	elif key=="older":
		sheet=maxi(0,sheet-1)
	elif key=="newer":
		sheet=mini(2,sheet+1)
	elif key.begins_with("visit"):
		visible=false
		g.use_object(key.substr(5).to_int())
	elif key.begins_with("claim"):
		var id=key.substr(5).to_int()
		var problem=g.home.acquire(id)
		info=problem if problem!="" else "已收集「"+Home.NAMES[id]+"」，现在可以摆放了"
	elif key.begins_with("view"):
		var id=key.substr(4).to_int()
		if g.home.book.is_owned(id):
			visible=false
			g.tab=0
			g.page=g.filtered().find(id)/9
			g.choose(id,true)
		else:
			page=1 if Catalog.SHOP.has(id) else 2
			info="在这里解锁「"+Home.NAMES[id]+"」"
	g.queue_redraw()

func render(g) -> void:
	var book=g.home.book
	g.buttons.clear()
	g.draw_rect(Rect2(0,0,1440,900),Color("382e26a3"))
	g.panel(Rect2(249,104,942,692),Color("ba9663"),26,INK,2,10)
	g.panel(Rect2(249,98,942,692),PAPER,26,INK,3)
	g.panel(Rect2(250,99,940,92),LEAF,24)
	g.draw_rect(Rect2(250,149,940,42),LEAF)
	g.draw_line(Vector2(251,191),Vector2(1188,191),Color("e8b570"),4)
	g.draw_texture_rect(g.HOUSE,Rect2(273,109,77,77),false)
	g.txt("家园手册",366,164,29,PAPER,true)
	var resources=["金币  %d"%book.money,"木材  %d"%book.wood,"布料  %d"%book.fabric]
	for i in range(3):
		var x=617+153*i
		g.panel(Rect2(x,130,137,46),[Color("ffe3a5"),Color("f5d6b6"),PALE][i],13)
		g.txt(resources[i],x,160,18,INK,true,137)
	g.btn("dismiss",Rect2(1106,128,49,48),"",true,false,"close")
	for i in range(4):
		g.btn("chapter"+str(i),Rect2(290+i*218,201,206,49),TABS[i],true,page==i)
	match page:
		0:tasks(g,book)
		1,2:market(g,book)
		3:gallery(g,book)

func tasks(g,book) -> void:
	g.txt("今日完成   %d / 5"%book.completed.size(),294,294,21,LEAF,true)
	for slot in range(5):g.panel(Rect2(503+slot*43,281,37,10),LEAF if slot<book.completed.size() else LINE,5)
	g.txt("完成自动领取   ·   每天 0 点刷新",828,294,16,HAZEL)
	for i in range(5):
		var row=Catalog.TASKS[i]
		var y=315+88*i
		var done=i in book.completed
		g.panel(Rect2(290,y,859,77),Color("eef2da") if done else Color("fff2d5"),13,LINE,1)
		g.thumbnail(TASK_ICON[i],Rect2(307,y+9,65,58))
		g.txt(row[0],395,y+31,19,INK,true)
		var tip="点击电视柜，看小鱼在屏幕上游动。" if i==4 and g.home.items[5]!=null else TIPS[i]
		var floor_id=g.home.item_level(TASK_ICON[i])
		if i>0 and floor_id>=0 and floor_id!=g.home.level:tip=Home.NAMES[TASK_ICON[i]]+"在"+Home.LEVELS[floor_id]+"，可前往或搬至本层。"
		g.txt(tip,395,y+58,16,HAZEL)
		var drop="金币 +40"
		if row[2]>0:drop+="   木材 +%d"%row[2]
		if row[3]>0:drop+="   布料 +%d"%row[3]
		g.txt(drop,710,y+45,16,LEAF,true,300)
		if done:
			g.mark(1036,y+38,LEAF)
			g.txt("已领取",1051,y+45,17,LEAF,true)
		else:
			var id=TASK_ICON[i]
			var placed=i>0 and g.home.items[id]!=null
			g.btn(("visit" if placed else "view")+str(id),Rect2(1016,y+17,115,43),"去完成" if placed else "去摆放")

func market(g,book) -> void:
	g.txt("完成日常委托可获得金币和材料，每款只能收集一次。",292,296,17,HAZEL)
	for i in range(3):
		var id=30+i if page==1 else 33+i
		var x=291+i*291
		var has=book.is_owned(id)
		g.panel(Rect2(x,325,276,349),Color("ffefd0"),18,LINE,2)
		g.panel(Rect2(x+18,343,240,154),Color("fff8e6"),13)
		g.thumbnail(id,Rect2(x+42,354,192,134))
		g.txt(Home.NAMES[id],x,537,23,INK,true,276)
		var req=""
		if page==1:req="%d 金币"%Catalog.SHOP[id]
		else:
			var needs=Catalog.RECIPES[id]
			if needs[0]>0:req="木材 × %d"%needs[0]
			if needs[1]>0:req+="   布料 × %d"%needs[1]
		g.txt(req.strip_edges(),x,576,18,HAZEL,true,276)
		var verb="购买" if page==1 else "制作"
		g.btn(("view" if has else "claim")+str(id),Rect2(x+28,600,220,51),"已拥有 · 去摆放" if has else verb,true,not has)
	g.txt(info if info!="" else "收藏进度   %d / %d"%[book.total(),Home.COUNT],290,739,19,LEAF,true,860)

func gallery(g,book) -> void:
	g.txt("已收藏  %d / %d"%[book.total(),Home.COUNT],292,295,20,LEAF,true)
	g.txt("点已拥有的物品去摆放，点未收集的款式查看来源。",696,294,16,HAZEL)
	for j in range(12):
		var id=sheet*12+j
		var x=290+j%4*218
		var y=316+floori(j/4.0)*119
		var owned=book.is_owned(id)
		var key="view"+str(id)
		var area=Rect2(x,y,205,106)
		g.buttons[key]=area
		g.panel(area,Color("ffecbe") if g.hover==key else Color("fff3d8"),12,LINE,1)
		g.thumbnail(id,Rect2(x+10,y+12,79,79),Color.WHITE if owned else Color(1,1,1,.46))
		g.txt(Home.NAMES[id],x+96,y+46,16,INK,true)
		var caption="已摆放" if g.home.items[id]!=null else "在仓库"
		if owned and g.home.item_level(id)>=0:caption="在"+Home.LEVELS[g.home.item_level(id)]
		if not owned:caption="商店购买" if id<33 else "前往制作"
		g.txt(caption,x+96,y+75,15,LEAF if owned else HAZEL)
	g.btn("older",Rect2(569,696,54,49),"",sheet>0,false,"prev")
	g.btn("newer",Rect2(817,696,54,49),"",sheet<2,false,"next")
	g.txt("%d   /   3"%(sheet+1),625,730,20,INK,true,190)
