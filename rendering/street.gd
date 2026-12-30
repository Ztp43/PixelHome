extends RefCounted

# All positions use the house's projected pixels before zoom. The two far
# streets lie beyond the high walls, the two near pavements below the plinth.
const ART=preload("res://art/street.png")
const YARD=["a9cf79","8ac573","d8bf6f","dae6e2"]
const STONE=["e8d3ae","e7cfaa","ebcea0","dbe2de"]
const MARGIN=368.0
const ROAD=Rect2(128,0,128,192)
const LAMP=4
const TERRACE=5
const BENCH=6
const MAIL=7
var atlas_origin:Vector2
var tint:Color
var night:float
var time:float
var view:Rect2
var plot:Vector2

# Reuse one strip in both directions without flipping the room or the HUD.
func sprite(g,r:Rect2,at:Vector2,pivot:Vector2,side:=1,size:=1.0) -> void:
	var pos=at-pivot*size
	if side==-1:pos.x=at.x-(r.size.x-pivot.x)*size
	var target=Rect2(pos,r.size*size)
	if not view.intersects(target):return
	if side==-1:target.size.x=-target.size.x
	g.draw_texture_rect_region(ART,target,Rect2(atlas_origin+r.position,r.size),tint)

func light(g,at:Vector2,r:float,strength:float) -> void:
	if night<.01:return
	var halo=Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2)
	if not view.intersects(halo):return
	g.draw_texture_rect(g.house.GLOW,halo,false,Color(1,.71,.28,strength*night))

func prop(g,id:int,at:Vector2,side:=1,size:=1.0) -> void:
	var pivot=Vector2(64,142 if id<4 else 154)
	sprite(g,Rect2(128*id,256,128,160),at,pivot,side,size)
	if id==LAMP:
		var bulb=at-Vector2(0,100*size)
		light(g,bulb,88*size,1.0)
		light(g,at,72*size,.51)
		g.draw_circle(bulb,6*size,Color(1,.94,.64,.92*night))

func hedge(g,id:int,at:Vector2,side:int,size:=1.0) -> void:
	sprite(g,Rect2(128*id,416,128,96),at,Vector2(64,58),side,size)

func shop(g,id:int,at:Vector2,side:int) -> void:
	sprite(g,Rect2(384+id*320,-48,320,304),at,Vector2(118,241),side)
	if night<.01:return
	for offset in [-52,0,52]:
		var centre=at+Vector2(side*offset,offset*.5-32)
		light(g,centre,53,.81)
		light(g,centre+Vector2(-12*side,43),44,.41)

func neighbour(g,id:int,at:Vector2,direction:int) -> void:
	var pose=int(time*7+id)%4
	var part=Vector2(32*pose,128+id*64) if id!=2 else Vector2(512+32*pose,448)
	sprite(g,Rect2(part,Vector2(32,64)),at,Vector2(16,59),direction,1.14)

func pedestrians(g,corner:Vector2,near:bool) -> void:
	# Continue around the corner instead of spawning at the centre of the view.
	# Both walks loop cleanly when the shared weather animation wraps at 720 s.
	var spacing=640
	var shift=fposmod(time*(24 if near else -24)+(86 if near else 290),spacing)
	var first=floori((view.position.x-corner.x-shift-24)/spacing)
	var last=ceili((view.end.x-corner.x-shift+24)/spacing)
	for i in range(first,last+1):
		var x=i*spacing+shift
		var length_px=plot.x if (x<0)==near else plot.y
		if absf(x)>length_px+(280 if near else 246):continue
		var y=(96-absf(x)*.5) if near else (-174+absf(x)*.5)
		if not near:y+=55*(1-smoothstep(0,150,absf(x)))
		neighbour(g,posmod(i+(1 if near else 2),3),corner+Vector2(x,y),1 if near else -1)

func planter(g,pos:Vector2,size:=1.0) -> void:
	sprite(g,Rect2(0,64,128,64),pos,Vector2(64,32),1,size)

func outline(front:Vector2,margin:float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0,-margin),Vector2(plot.x+margin*2,plot.x*.5),
		front+Vector2(0,margin),Vector2(-plot.y-margin*2,plot.y*.5)])

func paving(g,front:Vector2,season:int) -> void:
	# A bounded block set in the existing seasonal landscape. At the widest
	# zoom the kerbs and the edges of the streets are still on the ground.
	var lawn=Color(YARD[season])*tint
	for n in [444,437,432,424,409]:
		g.draw_colored_polygon(outline(front,n),lawn.darkened(.28 if n==444 else (.10 if n==424 else 0.0)))
	g.draw_colored_polygon(outline(front,MARGIN+3),Color("aa906a")*tint)
	g.draw_colored_polygon(outline(front,MARGIN),Color(STONE[season])*tint)
	# Project the paving tile as a diamond. Clamp the last row and column
	# to the plot boundary, including on non-square floors.
	var step=64
	while step*g.scale_room<32:step*=2
	var middle=Vector2(view.get_center().y+view.get_center().x*.5,view.get_center().y-view.get_center().x*.5)
	var reach=view.size.y*.5+view.size.x*.25+step
	var lo=((middle-Vector2.ONE*reach+Vector2.ONE*MARGIN)/step).floor().max(Vector2.ZERO)*step-Vector2.ONE*MARGIN
	var hi=(middle+Vector2.ONE*reach).min(plot+Vector2.ONE*MARGIN)
	var uv=PackedVector2Array()
	for point in [Vector2(64,0),Vector2(128,32),Vector2(64,64),Vector2(0,32)]:
		uv.append((point+atlas_origin)/ART.get_size())
	for a in range(int(lo.x),ceili(hi.x),step):
		var dx=minf(step,plot.x+MARGIN-a)
		for b in range(int(lo.y),ceili(hi.y),step):
			var p=Vector2(a-b,(a+b)*.5)
			if not view.grow(step).has_point(p):continue
			var dy=minf(step,plot.y+MARGIN-b)
			var x=Vector2(dx,dx*.5)
			var y=Vector2(-dy,dy*.5)
			g.draw_primitive(PackedVector2Array([p,p+x,p+x+y,p+y]),PackedColorArray([tint]),uv,ART)

func lane(g,front:Vector2,side:int,length_px:float) -> void:
	var start=(view.position.x-front.x if side==1 else front.x-view.end.x)
	var end=(view.end.x-front.x if side==1 else front.x-view.position.x)
	var crossing=maxi(1,roundi(length_px/128.0)-1)
	for i in range(maxi(0,floori(start/128)),mini(ceili(end/128),floori((length_px+MARGIN+112)/128))):
		var region=ROAD
		if i==crossing:region.position.x+=128
		sprite(g,region,front+Vector2(i*128*side,112-i*64),Vector2(0,64),side)

func garden(g,front:Vector2,season:int) -> void:
	# The apron and foundations remain behind all indoor geometry. Two breaks
	# in the flower borders lead to the street instead of covering a door.
	var turf=Color(YARD[season])*tint
	var points=outline(front,47)
	for j in range(2):
		g.draw_colored_polygon(points,Color("856745")*tint if j==0 else turf)
		for i in points.size():points[i].y-=3
	# A garden in the rear setback of an extended or L-shaped plan.
	if not g.view_plan().tiles.has(g.view_plan().bounds.position):
		planter(g,Vector2(0,6))
		prop(g,0,Vector2(0,6),1,.73)
	for side in [-1,1]:
		var length_px=front.y+front.x*side*.5
		# The side vertices are (width*32, width*16) and (-depth*32, depth*16).
		var edge=Vector2(side*length_px,length_px*.5)
		var span=(edge-front).abs().x
		var gate=minf(146,span*.5)
		var a=front+Vector2(gate*side,-gate*.5+28)
		for step in 3:
			var c=a+Vector2(step*9*side,step*6)
			g.draw_line(c-Vector2(26*side,-13),c+Vector2(26*side,-13),Color("ac8862")*tint,9)
			g.draw_line(c-Vector2(26*side,-13)-Vector2(0,2),c+Vector2(26*side,-13)-Vector2(0,2),Color("ffdfa6")*tint,7)
		for ends in [Vector2(0,gate-32),Vector2(gate+32,span+27)]:
			var width=ends.y-ends.x
			var count=maxi(1,roundi(width/106))
			for j in count:
				var u=ends.x+width*(j+.5)/count
				var anchor=front+Vector2(u*side,37-u*.5)
				if not view.grow(160).has_point(anchor):continue
				var size=width/count/105
				hedge(g,1,anchor-Vector2(0,3),side,size)
				hedge(g,j%2*2,anchor+Vector2(0,8),side,size)
		if side==-1:prop(g,MAIL,front+Vector2(-gate+38,76-(gate-38)*.5),1,.8)
		prop(g,side+1,edge+Vector2(side*35,32),side,.91)
		prop(g,3,edge+Vector2(side*89,8),side,1.05)
		if span>200 and side==1:prop(g,BENCH,front+Vector2(span-64,78-(span-64)*.5),side,.66)
	pedestrians(g,front,true)
	for side in [-1,1]:
		var span=front.y-front.x*side*.5
		prop(g,LAMP,front+Vector2(side*(span+24),105-(span+24)*.5),side,.82)
		# The rows of trees across the road stay behind the path at all zooms.
		var limit=minf(span+MARGIN+180,view.end.x-front.x if side==1 else front.x-view.position.x)
		for j in range(ceili((limit+90)/154)):
			var d=134+j*154
			var root=front+Vector2(side*d,300-d*.5)
			planter(g,root,1.24)
			prop(g,posmod(j+side,4),root,side,.86)

func avenue(g) -> void:
	# A small green square separates the two rows of shops.
	for side in [-1,1]:
		var length_px=plot.x if side==1 else plot.y
		# Tall trees behind the shops and at the ends of the streets.
		for j in range(ceili((length_px+630)/80)):
			var d=32+j*80
			if not view.grow(210).has_point(Vector2(side*d,d*.5-355)):continue
			prop(g,posmod(j+side,4),Vector2(side*d,d*.5-350-17*(j%3)),side,1.18)
		for j in range(5):
			var d=length_px+250+j*72
			prop(g,posmod(j-side,4),Vector2(side*d,length_px*.5-20-j*34),side,1.03)
		for i in range(4):
			var p=Vector2(side*(22+i*75),-215+i*25)
			prop(g,(i+1)%3,p,side,1.15)
		var hi=minf(length_px-74,view.end.x if side==1 else -view.position.x)
		for i in range(maxi(0,ceili((hi+32)/308))):
			var d=236+i*308
			var foot=Vector2(d*side,d*.5-216)
			shop(g,(i+int(side==1))%2,foot,side)
			prop(g,0 if i%2==0 else 1,foot+Vector2(139*side,101),side,1.04)
			prop(g,LAMP,foot+Vector2(-103*side,-8),side,.74)
			hedge(g,0,foot+Vector2(47*side,87),-side,.77)
		planter(g,Vector2(91*side,-141),.83)
		prop(g,1 if side==-1 else 0,Vector2(91*side,-141),side,.93)
		prop(g,TERRACE if side==1 else BENCH,Vector2(42*side,-133),-side,.76)
	pedestrians(g,Vector2.ZERO,false)

func pane(g,e:Vector3i,at:Vector2,kind:int) -> void:
	# Keep the sill, curtains and mullions in the wall atlas. Only the glass
	# beneath the crossbar gets a slice of the same continuous street elevation.
	var side=-1 if e.z==1 else 1
	var index=posmod(e.y if e.z==1 else e.x,4)
	var source=Vector2((g.seasons.season%2)*1024+640+index*48,(g.seasons.season/2)*560+478)
	var f=g.scale_room
	g.draw_set_transform_matrix(Transform2D(Vector2(side,.5)*f,Vector2.DOWN*f,at))
	var panes=[Vector2(-14,14)] if kind==6 else [Vector2(-9,-1),Vector2(1,9)]
	for part in panes:
		var r=Rect2(part.x,-81,part.y-part.x,37)
		var src=Rect2(source+Vector2((part.x+16)*1.5,0),Vector2(r.size.x*1.5,80))
		g.draw_texture_rect_region(ART,r,src,Color(1,1,1,.84))
		if g.house.night>0:
			src.position.x+=192
			g.draw_texture_rect_region(ART,r,src,Color(1,1,1,g.house.night))
	g.draw_set_transform(Vector2.ZERO)

func render(g) -> void:
	var bounds=g.view_plan().bounds
	var base=g.project(Vector2(bounds.position))
	plot=Vector2(bounds.size)*32
	var front=Vector2(plot.x-plot.y,(plot.x+plot.y)*.5)
	var scale_px=g.scale_room
	var s=g.seasons.season
	atlas_origin=Vector2((s%2)*1024,(s/2)*560+48)
	night=g.house.night
	time=g.seasons.phase
	tint=g.seasons.blend(Color.WHITE,Color("646997"),night)
	view=Rect2(-base/scale_px,Vector2(1440,900)/scale_px)
	g.seasons.background(g,false)
	g.draw_set_transform(base,0,Vector2.ONE*scale_px)
	paving(g,front,s)
	for side in [-1,1]:
		lane(g,front,side,front.y-front.x*side*.5)
	avenue(g)
	garden(g,front,s)
	g.draw_set_transform(Vector2.ZERO)
	g.seasons.particles(g,1440)
