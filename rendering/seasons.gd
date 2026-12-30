extends RefCounted
# Weather is generated locally in six-hour blocks. Previews never change the
# system clock or collection date, and are deliberately excluded from saves.
const NAMES=["春日","盛夏","金秋","冬日"]
const WEATHER=["晴","多云","小雨","飘雪"]
const DEMO=["樱花晴日","夏日听雨","秋林薄云","冬夜初雪"]
const TOP=["9bceda","82c5da","ebb982","a2b8cc"]
const SKY=["fff2d9","e5f5e4","fbe0b3","f4f3f1"]
const LAND=["b0cda1","83bd91","dbad69","e4edf0"]
const CANOPY=["eca6ae","66a780","c46b44","769aa1"]
const MIST=["aac7bf","81b8af","dfa27b","98b3c0"]
var season=0
var weather=0
var preview=-1
var visible=false
var elapsed=0.0
var phase=0.0
var date={}
var minute=0

func update_calendar(now:Dictionary) -> void:
	date=now
	minute=now.hour*60+now.minute
	season=posmod(now.month-3,12)/3
	var value=(now.year*101+now.month*37+now.day*19+(now.hour/6)*7)%17
	weather=0 if value<8 else (1 if value<12 else (3 if season==3 else 2))
	if preview>=0:
		season=preview
		weather=[0,2,1,3][preview]

func set_preview(index:int,g) -> void:
	preview=index
	update_calendar(Time.get_datetime_dict_from_system())
	g.house.time_of_day([570,900,1025,1170][index] if index>=0 else minute)
	visible=false
	g.queue_redraw()

func tick(g,delta:float) -> void:
	elapsed+=delta
	if elapsed<.075 or g.journal.visible or g.help_open or g.confirm_empty or g.floors.visible:return
	phase=fmod(phase+minf(elapsed,.12),720.0)
	elapsed=0
	if g.builder==null and not g.moving:g.queue_redraw()

func blend(day:Color,night:Color,n:float) -> Color:
	var c=day.lerp(night,n)
	if weather==2:return c.lerp(Color("7b9bab"),.21)
	if weather==1:return c.lerp(Color("b9bec8"),.10)
	return c

func disk(g,x:float,y:float,r:float,c:Color) -> void:
	for j in range(-int(r),int(r)+1,4):
		var w=roundf(sqrt(maxf(0.0,r*r-j*j))/3)*3
		g.draw_rect(Rect2(x-w,y+j,w*2,4),c)

func cloud(g,x:float,y:float,c:Color) -> void:
	for v in [Rect2(0,-5,118,8),Rect2(13,-13,83,8),Rect2(28,-22,50,10),Rect2(41,-28,23,6),Rect2(113,2,25,4)]:
		g.draw_rect(Rect2(Vector2(x,y)+v.position,v.size),c)

func tree(g,x:float,y:float,scale:float,c:Color,n:float) -> void:
	var bark=blend(Color("966748"),Color("413f58"),n)
	g.draw_rect(Rect2(x-4*scale,y-78*scale,8*scale,78*scale),bark)
	if season==3:
		for i in 4:
			var width=(46-i*8)*scale
			var base=y-(23+i*21)*scale
			for row in 5:
				var r=width*(1.0-row*.17)
				g.draw_rect(Rect2(x-r,base-row*8*scale,r*2,9*scale),c.darkened(.09 if row==0 else 0.0))
				if row>=3:g.draw_rect(Rect2(x-r,base-row*8*scale,r*2,9*scale),blend(Color("f2f6ee"),Color("9baecb"),n))
	else:
		for item in [[-16,-56,28],[17,-60,27],[0,-85,27]]:
			var a=x+item[0]*scale
			var b=y+item[1]*scale
			disk(g,a,b,item[2]*scale,c.darkened(.12))
			disk(g,a-2*scale,b-6*scale,(item[2]-2)*scale,c)
			for j in 4:g.draw_rect(Rect2(a-13*scale+j*7*scale,b-11+(j%3)*4,5*scale,3*scale),c.lightened(.2))

func background(g,with_particles:=true) -> void:
	var n=g.house.night
	var top=blend(Color(TOP[season]),Color("333659"),n)
	var sky=blend(Color(SKY[season]),Color("816e8d"),n)
	var base=blend(Color(LAND[season]),Color("424a64"),n)
	var mountains=blend(Color(MIST[season]),Color("525372"),n)
	for row in 48:
		g.draw_rect(Rect2(0,row*10,1440,11),top.lerp(sky,row/47.0))
	if weather==0 or n>.5:
		var p=Vector2(884,181)
		g.draw_texture_rect(g.house.GLOW,Rect2(p-Vector2(137,137),Vector2(274,274)),false,Color("fff3b99e"))
		disk(g,p.x,p.y,35,Color("fff5cc"))
		if n>.5:
			disk(g,p.x+13,p.y-9,31,top.lerp(sky,.34))
			for i in 52:
				var x=(i*113+89)%1021
				var y=(i*i*23+77)%297
				g.draw_rect(Rect2(x,y,3,3),Color(1,1,.8,.58+sin(i+phase*1.5)*.32))
	for i in range(5 if weather==0 else 10):
		var x=roundf(fposmod(i*297+phase*(2+i%3),1210))-165
		cloud(g,x,112+(i*67)%202,Color("fffaf574") if n<.5 else Color("cbc2d728"))
	for layer in 3:
		var col=mountains.lerp(base,layer*.3)
		for x in range(0,1440,10):
			var y=320+layer*46+45*sin(x*.009+layer*1.8)+18*cos(x*.021+layer)
			y=roundf(y/5)*5
			g.draw_rect(Rect2(x,y,10,520-y),col)
	g.draw_rect(Rect2(0,500,1440,401),base)
	for i in 24:
		var x=i*49-23
		var y=458+21*sin(i*2.8)
		var crown=base.lerp(mountains,.57).darkened(.10)
		disk(g,x,y,45+(i*7)%26,crown)
	for i in range(16):
		var bx=i*69
		var by=476+i%3*14
		var c=base.darkened(.085)
		g.draw_rect(Rect2(bx,by,35,28),c)
		for j in 5:g.draw_rect(Rect2(bx-5+j*4,by-4*j,45-j*8,4),c)
		if n>.45:
			g.draw_rect(Rect2(bx+7,by+9,5,7),Color("ffd983"))
			g.draw_rect(Rect2(bx+20,by+9,5,7),Color("ffe2a2"))
	for j in 18:
		g.draw_rect(Rect2(0,525+22*j,1440,23),base.lightened(j*.013))
	for i in 169:
		var x=(47+i*179)%1040
		var y=550+(i*127)%337
		var c=base.darkened(.094)
		g.draw_rect(Rect2(x,y,13,3),c)
		if i%6==0:
			g.draw_rect(Rect2(x+5,y-3,4,3),c)
			g.draw_rect(Rect2(x+2,y-7,9,4),Color("fff5c4") if season<2 else Color("fae3cf"))
	var leaves=blend(Color(CANOPY[season]),Color("3e4f64"),n)
	for p in [Vector2(18,500),Vector2(1013,564),Vector2(98,710),Vector2(960,732),Vector2(28,751),Vector2(898,766)]:
		tree(g,p.x,p.y,.71+fposmod(p.x,.33),leaves,n)
	# Distant landscape fades into a pale central clearing behind the house.
	g.draw_texture_rect(g.house.GLOW,Rect2(-623,-291,2220,1630),false,Color("fff8dcac") if n<.5 else Color("c0c6ed42"))
	if with_particles:particles(g,1040)

func particles(g,width:int) -> void:
	for i in range(140 if weather>=2 else 32):
		var t=phase*(.65+.13*(i%4))
		var y=fposmod(i*37+t*(365 if weather==2 else 48),914)
		var x=fposmod(i*137+sin(i+t*1.2)*21-y*(.16 if weather==2 else .08),width)
		if weather==2:g.draw_line(Vector2(x,y),Vector2(x-3,y+14),Color("efffff7c"),1.6)
		elif weather==3:g.draw_rect(Rect2(x,y,3+i%4,3+i%4),Color("ffffffca"))
		elif season!=1:
			var c=[Color("fff2ef"),Color("f9ffe0"),Color("ffb654"),Color("fffafb")][season]
			g.draw_rect(Rect2(x,y,3+i%5,4),c)

func window(g,e:Vector3i,at:Vector2,k:int) -> void:
	g.street.pane(g,e,at,k)
	var f=g.scale_room
	var sign_x=-1 if e.z==1 else 1
	var seed=e.x*83+e.y*67
	var lim=91 if k==5 else 59
	var tone=[Color("ffa7b4"),Color("9ee373"),Color("ed8c42"),Color("eff9ff")][season]
	for i in 7:
		var dx=-11+i*3.6
		var z=lim-7+posmod(i*23+seed,5)
		var p=at+Vector2(dx*sign_x,dx*.5-107+z)*f
		g.draw_rect(Rect2(p,Vector2(3.7,3)*f),tone.darkened(g.house.night*.44))
	if weather<2:return
	for i in 11:
		var u=posmod(i*19+seed,20)-10
		var y=fposmod(i*13+seed+phase*(88 if weather==2 else 18),lim-6)
		if abs(u)<2:continue
		var p=at+Vector2(u*sign_x,y-106+u*.5)*f
		if weather==2:g.draw_line(p,p+Vector2(-1,5)*f,Color("fbffffa6"),1.3)
		else:g.draw_rect(Rect2(p,Vector2(1.9,1.9)*f),Color("ffffffed"))

func chip(g) -> void:
	var r=Rect2(30,168,156,42)
	g.btn("season",r,"")
	var center=r.position+Vector2(22,20)
	g.draw_circle(center-Vector2(0,3),8,Color("f4ae43"))
	if weather>0:
		g.draw_circle(center+Vector2(4,-2),7,Color("a0baca"))
		g.draw_rect(Rect2(center+Vector2(-10,0),Vector2(23,6)),Color("a0baca"))
		if weather>=2:
			for i in 3:g.draw_rect(Rect2(center+Vector2(-7+i*7,9),Vector2(3,4)),Color("759fbb"))
	g.txt(NAMES[season]+" · "+WEATHER[weather],r.position.x+37,r.position.y+27,15,g.INK,true,114)
	if preview>=0:
		g.panel(Rect2(36,215,145,29),g.INK,10)
		g.txt("景色预览中",36,235,14,g.PAPER,true,145)

func render(g) -> void:
	g.buttons.clear()
	g.draw_rect(Rect2(0,0,1440,900),Color("24253a96"))
	g.panel(Rect2(341,239,758,420),g.PAPER,24,g.INK,2,9)
	g.txt("窗外四季",382,310,28,g.INK,true)
	g.txt("%d 月 %d 日  ·  本地日历"%[date.month,date.day],661,304,17,g.HAZEL,true,291)
	g.btn("close",Rect2(1004,266,51,48),"",true,false,"close")
	for i in 4:
		var r=Rect2(378+i*172,344,159,166)
		g.btn("scene"+str(i),r,"",true,preview==i)
		g.panel(r.grow(-9).grow_side(SIDE_BOTTOM,-44),Color(TOP[i]),9)
		var p=r.position
		if i==0:
			disk(g,p.x+105,p.y+38,16,Color("fff0a6"))
		elif i==3:
			disk(g,p.x+105,p.y+38,14,Color("fff7d4"))
			disk(g,p.x+112,p.y+33,12,Color(TOP[i]))
			for j in 10:g.draw_rect(Rect2(p.x+24+j*11,p.y+18+(j*29)%74,4,4),Color.WHITE)
		else:
			var base=p+Vector2(110,39)
			disk(g,base.x,base.y,14,Color("faf4e9"))
			disk(g,base.x-13,base.y+5,10,Color("faf4e9"))
			g.draw_rect(Rect2(base-Vector2(25,0),Vector2(49,13)),Color("faf4e9"))
			if i==1:
				for j in 5:
					var point=base+Vector2(j*9-18,18+j%2*8)
					g.draw_line(point,point+Vector2(-2,8),Color("e3f4ff"),2.7)
		var old=season
		season=i
		tree(g,p.x+62,p.y+110,.75,Color(CANOPY[i]),0)
		season=old
		g.draw_rect(Rect2(p+Vector2(10,104),Vector2(139,10)),Color(LAND[i]))
		g.txt(DEMO[i],p.x,p.y+144,17,g.PAPER if preview==i else g.INK,true,159)
	g.txt("景色预览只改变画面，日常委托仍按本机日期刷新。",382,554,17,g.HAZEL)
	g.btn("auto",Rect2(754,578,297,51),"跟随本机时间与季节",true,preview<0)
