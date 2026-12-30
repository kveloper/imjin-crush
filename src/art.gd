extends Node2D
const FONT=preload("res://assets/font.ttf")
const SEA=preload("res://assets/bg.png")
const LOGO=preload("res://assets/title.png")
const TILE=[preload("res://assets/sword.png"),preload("res://assets/cannon.png"),preload("res://assets/heal.png"),preload("res://assets/anger.png"),preload("res://assets/su.png")]
const PEOPLE=[preload("res://assets/boss1.png"),preload("res://assets/boss2.png"),preload("res://assets/boss3.png"),preload("res://assets/boss4.png"),preload("res://assets/boss5.png"),preload("res://assets/yi.png")]
const GOLD=Color("edc67a")
const LIGHT=Color("fff1c9")
const BRONZE=Color("97602d")
const INK=Color("050e19")
const BLUE=Color("12293e")
const PALE=Color("bcd3df")
const BLACK=Color(0,0,0,0.75)
const HUES=[Color("ff6155"),Color("ffbb38"),Color("79ff9e"),Color("e9a1ff"),Color("68deff")]
var W=1440.0
var H=810.0
var tall=false
var now=0.0
var buttons=[]
var hover=Vector2(-100,-100)
var down=""
var glow:GradientTexture2D

func setup_art():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glow=GradientTexture2D.new()
	glow.width=128
	glow.height=128
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(0.5,0.5)
	glow.fill_to=Vector2(1,0.5)
	glow.gradient=Gradient.new()
	glow.gradient.offsets=PackedFloat32Array([0,0.3,1])
	glow.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0.45),Color(1,1,1,0)])

func halo(p,r,c):
	draw_texture_rect(glow,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,c)

func poly(points,c):
	draw_colored_polygon(PackedVector2Array(points),c)

func line(a,b,c,width=1.5):
	draw_line(a,b,c,width,true)

func path(points,c,width=1.5):
	draw_polyline(PackedVector2Array(points),c,width,true)

func grad(rect:Rect2,top,bottom):
	var p=rect.position
	var q=rect.end
	draw_polygon([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)],[top,top,bottom,bottom])

func label(txt,p,sz,c=LIGHT,max_w=0,align=0,shadow=true):
	var s=str(txt)
	var font_size=roundi(sz)
	var wid=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	if max_w>0 and wid>max_w:
		font_size=floori(font_size*max_w/wid)
		wid=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var base=p+Vector2(-wid*(1-align)*0.5,(FONT.get_ascent(font_size)-FONT.get_descent(font_size))*0.5)
	if shadow:draw_string(FONT,base+Vector2(1,2),s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,BLACK)
	draw_string(FONT,base,s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,c)

func diamond(p,r,c):
	poly([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)],c)

func glint(p,r,c):
	for v in [Vector2.RIGHT,Vector2.DOWN]:
		var side=v.rotated(PI/2)*r*0.13
		poly([p-v*r,p+side,p+v*r,p-side],c)
	halo(p,r,c)

func rule(p,length):
	for d in [-1,1]:
		line(p+Vector2(12*d,0),p+Vector2(length*d,0),BRONZE,2)
		line(p+Vector2(12*d,-1),p+Vector2(length*0.75*d,-1),GOLD,1)
		diamond(p+Vector2(16*d,0),3,GOLD)
	diamond(p,8,GOLD)
	diamond(p,5,INK)
	diamond(p,2.5,LIGHT)

func corner(p,dir,z):
	var points=[]
	for k in [Vector2(0,42),Vector2(0,0),Vector2(42,0),Vector2(31,5),Vector2(5,5),Vector2(5,31)]:
		points.append(p+k*dir*z)
	poly(points,GOLD)
	for turn in 2:
		var vs=[]
		for k in [Vector2(4,21),Vector2(14,21),Vector2(14,14),Vector2(26,14),Vector2(26,9),Vector2(39,9),Vector2(47,1)]:
			vs.append(p+(Vector2(k.y,k.x) if turn else k)*dir*z)
		path(vs,GOLD,1.8*z)
	diamond(p+Vector2(10,10)*dir*z,3.7*z,LIGHT)
	diamond(p+Vector2(2,2)*dir*z,4*z,BRONZE)
	diamond(p+Vector2(2,2)*dir*z,2*z,LIGHT)

func frame(rect:Rect2,z=1.0):
	draw_rect(rect.grow(2*z),BLACK,false,5*z)
	draw_rect(rect,BRONZE,false,4*z)
	draw_rect(rect.grow(z),GOLD,false,1.4*z)
	draw_rect(rect.grow(-5*z),Color("cb9c55"),false,1*z)
	for dx in [-1,1]:
		for dy in [-1,1]:
			var d=Vector2(dx,dy)
			corner(rect.get_center()-rect.size*0.5*d,d,z)

func panel(rect):
	draw_rect(rect.grow(6),Color(0,0,0,0.48))
	grad(rect,Color("142c40"),INK)
	frame(rect)

func plaque(p,w,h,c,edge):
	var u=w/2.0
	var v=h/2.0
	var a=min(v*0.57,19.0)
	var points=[]
	for k in [Vector2(-u,0),Vector2(-u+a,-v),Vector2(u-a,-v),Vector2(u,0),Vector2(u-a,v),Vector2(-u+a,v)]:
		points.append(p+k)
	poly(points,c)
	points.append(points[0])
	path(points,edge,1.8)

func button(id,txt,p,w=344,h=69,primary=false):
	var rect=Rect2(p-Vector2(w,h)/2,Vector2(w,h))
	buttons.append([id,rect])
	var hot=rect.has_point(hover)
	if down==id:p.y+=3
	if hot:halo(p,w*0.62,Color(1,0.7,0.2,0.18))
	plaque(p+Vector2(0,4),w+6,h+5,BLACK,BLACK)
	plaque(p,w,h,Color("591710") if primary else INK,LIGHT if hot else GOLD)
	var fill=(Color("ae291b") if primary else Color("10263b")).lightened(0.12 if hot else 0)
	plaque(p,w-11,h-10,fill,Color("eb984a") if primary else BRONZE)
	grad(Rect2(p.x-w/2+24,p.y-h/2+6,w-48,h-12),Color(1,0.7,0.35,0.09),Color(0,0,0,0.23))
	for d in [-1,1]:
		var q=p+Vector2(d*(w/2-25),0)
		diamond(q,7,GOLD)
		diamond(q,3,fill)
		if primary:
			path([q+Vector2(-d*7,-10),q+Vector2(-d*17,0),q+Vector2(-d*7,10)],GOLD,2)
	label(txt,p,h*0.48,LIGHT,w-78)

func icon(id,p,r):
	var rect=Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2)
	buttons.append([id,rect.grow(4)])
	draw_circle(p,r+2,BLACK)
	draw_circle(p,r,BLUE if rect.has_point(hover) else Color("081523e8"))
	draw_circle(p,r,GOLD,false,1.8,true)
	draw_circle(p,r-4,BRONZE,false,1,true)
	var f=r/25.0
	if id=="pause":
		for d in [-1,1]:line(p+Vector2(5*d,-9)*f,p+Vector2(5*d,9)*f,LIGHT,5*f)
	elif id=="full":
		for a in [-1,1]:
			for b in [-1,1]:
				var d=Vector2(a,b)*f
				path([p+Vector2(4,10)*d,p+10*d,p+Vector2(10,4)*d],LIGHT,2.4*f)
	elif id in ["sound","silent"]:
		poly([p+Vector2(-12,-4)*f,p+Vector2(-7,-4)*f,p+Vector2(0,-10)*f,p+Vector2(0,10)*f,p+Vector2(-7,4)*f,p+Vector2(-12,4)*f],LIGHT)
		if id=="sound":
			for a in [6,11]:draw_arc(p,a*f,-0.85,0.85,16,LIGHT,2*f,true)
		else:
			for a in [-1,1]:line(p+Vector2(4,4*a)*f,p+Vector2(12,-4*a)*f,LIGHT,2*f)
	elif id=="close":
		for a in [-1,1]:line(p+Vector2(-9,9*a)*f,p+Vector2(9,-9*a)*f,LIGHT,3*f)
	else:label("?",p,r*1.25)

func backdrop(menu):
	var size=SEA.get_size()
	var s=max(W/size.x,H/size.y)*1.02
	var center=Vector2(W,H)*0.5
	var span=size*s
	draw_texture_rect(SEA,Rect2(center-span*0.5,span),false)
	draw_rect(Rect2(-20,-20,W+40,H+40),Color(0.01,0.04,0.1,0.09 if menu else 0.54))
	grad(Rect2(0,H*0.62,W,H*0.38),Color(0,0,0,0),Color(0.005,0.02,0.06,0.75))
	for i in (120 if menu else 48):
		var p=Vector2(fposmod(i*631.1-now*180,W),fposmod(i*319.33+now*(550+i%4*73),H))
		line(p,p+Vector2(-4,17),Color(0.67,0.87,1,0.11),1)
	if menu:
		for i in 52:
			var p=Vector2(fposmod(i*726.35+now*(12+i%9)+26*sin(i+now),W),H-fposmod(i*153.831+now*(20+i%11*3),H))
			var a=(0.5+0.5*sin(i*672+now*2))*min(1.0,p.y/300.0)
			halo(p,13,Color(1,0.25,0,a*0.55))
			line(p,p+Vector2(1,2+i%4),Color(1,0.73,0.32,a),2)
		frame(Rect2(19,19,W-38,H-38),1.25)
		for y in [20,H-20]:rule(Vector2(W/2,y),78)

func logo(p,w):
	var span=LOGO.get_size()*w/LOGO.get_width()
	var rect=Rect2(p-span/2,span)
	for j in [12,7,3]:
		draw_texture_rect(LOGO,Rect2(rect.position+Vector2(-2,j),span),false,Color(0.015,0.02,0.04,0.68))
	draw_texture_rect(LOGO,rect,false)
	for k in [Vector2(-0.35,0.23),Vector2(0.12,0.13),Vector2(0.418,-0.343)]:
		var bright=pow(max(0.0,sin(now*1.97+k.x*8)),12)
		if bright>0.02:glint(p+span*k,w*0.042*bright,Color(1,0.96,0.75,bright))
