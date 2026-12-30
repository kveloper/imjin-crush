extends "res://src/art.gd"
const Battle=preload("res://src/battle.gd")
const STAGES=Battle.STAGES
const N=Battle.N
const NAMES=["백병전","화포","회복","분노","수자"]
const FX=["blade","gun","heal","rage","power"]
const SAVE="user://campaign.cfg"
var screen="title"
var overlay=""
var help_page=0
var return_to=""
var unlocked=0
var muted=false
var sounds={}
var players=[]
var battle
var board=[]
var state=[]
var selected=-1
var start_cell=-1
var origin=Vector2.ZERO
var finger=-2
var last_size=Vector2.ZERO
var grid:Rect2
var tile=0.0
var cards=[]
var center=Vector2.ZERO
var shake=0.0
var event={}
var elapsed=0.0
var duration=0.0
var idle=0.0
var hint=[]
var burst=[]
var flash=[0.0,0.0]
var message=""
var msg_time=0.0
var salvo=0
var total_damage=0
var total_heal=0
var impact_left=0.0
var incoming_damage=0
var clock_us=0
const IMPACT_TIME=0.8

func _ready():
	setup_art()
	var cfg=ConfigFile.new()
	if cfg.load(SAVE)==OK:
		unlocked=clampi(cfg.get_value("game","level",0),0,4)
		muted=cfg.get_value("game","mute",false)
	for key in ["tap","move","miss","smash","win","lose"]+FX:
		sounds[key]=load("res://audio/"+key+".wav")
	for i in 10:
		var player=AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	layout()
	get_window().focus_exited.connect(func():
		cancel_input()
		if screen=="battle" and overlay=="":overlay="pause")
	get_tree().auto_accept_quit=true

func save():
	var cfg=ConfigFile.new()
	cfg.set_value("game","level",unlocked)
	cfg.set_value("game","mute",muted)
	cfg.save(SAVE)

func sound(key,pitch=1.0):
	if muted:return
	var player=players.pop_front()
	players.push_back(player)
	player.stream=sounds[key]
	player.pitch_scale=pitch
	player.volume_db=-4
	player.play()

func layout():
	last_size=get_viewport_rect().size
	tall=last_size.aspect()<1.18
	var limits=Vector2(750,1120) if tall else Vector2(1440,810)
	var factor=min(last_size.x/limits.x,last_size.y/limits.y)
	scale=Vector2.ONE*factor
	W=last_size.x/factor
	H=last_size.y/factor
	center=Vector2(W,H)/2
	if tall:
		var side=min(W-64,H-491,890.0)
		var height=min(390.0,H-side-210)
		var w=min(W/2-36,side*0.55)
		var y=(H-side-height-136)/2+64
		cards=[Rect2(W/2-w-9,y,w,height),Rect2(W/2+9,y,w,height)]
		grid=Rect2(W/2-side/2,y+height+42,side,side)
	else:
		var side=min(640.0,H-185)
		var w=min((W-side)/2-64,410.0)
		var y=H/2-side/2
		grid=Rect2(W/2-side/2,y,side,side)
		cards=[Rect2(grid.position.x-36-w,y-12,w,side+24),Rect2(grid.end.x+36,y-12,w,side+24)]
	tile=grid.size.x/N
	cancel_input()

func cancel_input():
	finger=-2
	down=""
	start_cell=-1
	selected=-1

func start(level):
	clock_us=Time.get_ticks_usec()
	screen="battle"
	overlay=""
	battle=Battle.new(level)
	state=battle.state()
	board=battle.board.duplicate()
	event={}
	burst=[]
	flash=[0.0,0.0]
	shake=0.0
	impact_left=0.0
	idle=0
	msg_time=0
	cancel_input()
	sound("smash",0.83)

func action(id):
	match id:
		"sound","silent":
			muted=not muted
			save()
			if muted:
				for p in players:p.stop()
		"full":
			var full=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		"start":
			if unlocked>0:overlay="continue"
			else:start(0)
		"first":start(0)
		"continue":start(unlocked)
		"retry":start(battle.stage)
		"next":start(battle.stage+1)
		"help":
			return_to=overlay
			help_page=0
			overlay="help"
		"forward":help_page+=1
		"back":help_page-=1
		"credits","pause":overlay=id
		"close":
			overlay=return_to if overlay=="help" else ""
			clock_us=Time.get_ticks_usec()
		"home":
			screen="title"
			overlay=""
			event={}
			shake=0
			burst=[]
	cancel_input()
	sound("tap")

func hit_button(p):
	for item in buttons:
		if item[1].has_point(p):return item[0]
	return ""

func cell_at(p):
	if not grid.has_point(p):return -1
	var v=(p-grid.position)/tile
	return floori(v.y)*N+floori(v.x)

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			if overlay in ["won","lost"]:return
			if overlay:action("close")
			elif screen=="battle":action("pause")
		elif e.keycode==KEY_F11:action("full")
		return
	var touch=e is InputEventScreenTouch or e is InputEventScreenDrag
	if not touch and not (e is InputEventMouseMotion or e is InputEventMouseButton):return
	if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
	var index=e.index if touch else -1
	var p=e.position/scale
	if not touch:hover=p
	if finger!=-2 and index!=finger:return
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		if start_cell>=0 and (p-origin).length()>tile*0.32:
			var delta=p-origin
			var b=start_cell+(int(sign(delta.x)) if abs(delta.x)>abs(delta.y) else N*int(sign(delta.y)))
			if b>=0 and b<49 and battle.adjacent(start_cell,b):
				try_move(start_cell,b)
			start_cell=-1
		return
	if e.pressed:
		finger=index
		down=hit_button(p)
		if down or overlay or screen!="battle" or event:return
		origin=p
		start_cell=cell_at(p)
		if start_cell in battle.locks:
			start_cell=-1
			notice("쇠사슬로 묶인 칸입니다")
			sound("miss")
	elif finger==index:
		finger=-2
		if down and hit_button(p)==down:action(down)
		elif start_cell>=0 and not overlay and not event:
			var b=cell_at(p)
			if b>=0 and battle.adjacent(start_cell,b):try_move(start_cell,b)
			elif b==start_cell:
				if selected>=0 and battle.adjacent(selected,b):try_move(selected,b)
				else:
					selected=-1 if selected==b else b
					sound("tap")
		down=""
		start_cell=-1

func notice(s):
	message=s
	msg_time=1.4

func try_move(a,b):
	selected=-1
	idle=0
	msg_time=0
	total_damage=0
	total_heal=0
	if a in battle.locks or b in battle.locks:
		notice("쇠사슬로 묶인 칸입니다")
		sound("miss")
		return
	battle.play(a,b)
	step()

func step():
	if not battle.events:
		event={}
		board=battle.board.duplicate()
		state=battle.state()
		if not state[1]:
			overlay="won"
			unlocked=max(unlocked,min(4,battle.stage+1))
			save()
			sound("win")
		elif not state[0]:
			overlay="lost"
			sound("lose")
		return
	event=battle.events.pop_front()
	state=event.state
	board=event.board
	elapsed=0.0
	duration=0.18
	match event.type:
		"swap":sound("move")
		"miss":
			sound("miss")
			notice("가로 또는 세로로 3개를 맞추세요")
		"shuffle":
			notice("가능한 수가 없어 다시 섞었습니다")
			duration=0.5
		"match":
			var k=event.kind
			duration=0.39 if event.power else 0.3
			if k==4:duration=1.32
			for i in event.cells:particles(cell(i),HUES[k],9 if event.power else 5)
			if event.power:sound("power")
			sound(FX[k],min(1.38,1+0.045*(event.chain-1)))
			salvo=0
			if k in [0,1,4]:strike(0,event.amount,k,event.power>0 or k==4)
			elif k==2:total_heal+=event.amount
		"drop":duration=0.23
		"gather":
			duration=0.34
			sound("power",1.32)

func cell(i):
	return grid.position+Vector2(i%N+0.5,i/N+0.5)*tile

func particles(p,c,n):
	for j in n:
		var v=Vector2.from_angle(randf()*TAU)*randf_range(60,420)
		burst.append([p,v,c,randf_range(0.23,0.54)])

func strike(side,amount,k,strong):
	shake=16 if strong else (9 if k==1 else 5)
	flash[side]=0.46 if strong else 0.28
	particles(cards[side].get_center(),HUES[k],36 if strong else 20)
	if not side:total_damage+=amount

func tick_enemy(dt):
	impact_left=maxf(0,impact_left-dt)
	var hit=battle.advance_time(dt)
	if not hit:return
	incoming_damage=hit
	impact_left=IMPACT_TIME
	state[0]=battle.hp
	state[2]=battle.rage
	msg_time=0
	strike(1,hit,0,true)
	sound("smash")
	if not battle.hp:
		cancel_input()
		battle.events.clear()
		board=battle.board.duplicate()
		event={"type":"defeat"}
		duration=IMPACT_TIME
		elapsed=0
	elif battle.stage==2:
		idle=0
		if selected in battle.locks or start_cell in battle.locks:cancel_input()
		if not event and battle.events:step()

func _process(dt):
	# Godot can cap frame delta on slow devices. Measure active combat in real seconds.
	var stamp=Time.get_ticks_usec()
	var seconds=(stamp-clock_us)/1000000.0
	clock_us=stamp
	update_game(dt,seconds)

func update_game(dt,seconds=dt):
	if last_size!=get_viewport_rect().size:layout()
	now+=dt
	if screen=="battle" and not overlay:
		if event:
			elapsed+=dt
			if event.type=="match" and event.kind==4 and elapsed>0.38*(salvo+1) and salvo<2:
				salvo+=1
				strike(0,event.amount,4,true)
				sound("gun",1.05+salvo*0.15)
			if elapsed>=duration:step()
		else:
			if idle<6 and idle+dt>=6:
				hint=battle.moves.pick_random()
				for m in battle.moves:
					if m[2]>hint[2]:hint=m
			idle+=dt
		for b in burst:
			b[0]+=b[1]*dt
			b[1].y+=530*dt
			b[3]-=dt
		while burst and burst[0][3]<=0:burst.pop_front()
		msg_time-=dt
		shake=max(0,shake-48*dt)
		for j in 2:flash[j]=max(0,flash[j]-dt)
		tick_enemy(seconds)
	position=Vector2(randf_range(-shake,shake),randf_range(-shake,shake))*scale if not overlay else Vector2.ZERO
	queue_redraw()

func _draw():
	buttons=[]
	backdrop(screen=="title")
	if screen=="title":
		var gap=108 if tall else 86
		var y=H*0.5+(80 if tall else 31)
		var w=min(W*0.89,900 if tall else 815)
		logo(Vector2(W/2,y-w*0.16-(121 if tall else 77)),w)
		for i in 3:
			button(["start","help","credits"][i],["게임 시작","게임 방법","만든 사람"][i],Vector2(W/2,y+gap*i),420 if tall else 348,88 if tall else 68,i==0)
		for i in 2:icon([("silent" if muted else "sound"),"full"][i],Vector2(W-(160 if tall else 141)+i*(77 if tall else 64),78 if tall else 66),32 if tall else 25)
	else:
		draw_battle()
	if overlay:
		buttons=[]
		draw_rect(Rect2(0,0,W,H),Color(0.005,0.018,0.045,0.77))
		dialog()

func draw_battle():
	var level=battle.stage
	var data=STAGES[level]
	var y=cards[0].position.y/2
	var stage_text="제 "+str(level+1)+" 전"
	var mid=Vector2(W/2,y)
	plaque(mid+Vector2(-119,0),115,40,Color("611b18"),GOLD)
	label(stage_text,mid+Vector2(-119,0),23)
	label(data[0],mid+Vector2(63,0),41,LIGHT,228)
	for d in [-1,1]:rule(mid+Vector2(d*(225 if tall else 272),0),32 if tall else 76)
	icon("pause",Vector2(cards[1].end.x-22,y),31 if tall else 25)
	icon("help",Vector2(cards[0].position.x+22,y),31 if tall else 25)
	for i in 2:portrait(i)
	draw_rect(grid.grow(12),INK)
	draw_rect(grid.grow(6),Color("1c3140"))
	for i in 49:
		var box=Rect2(cell(i)-Vector2.ONE*(tile-2)/2,Vector2.ONE*(tile-2))
		draw_rect(box,Color("08121d") if i%2 else Color("101f2e"))
	var t=clampf(elapsed/duration,0,1) if event else 0.0
	for i in 49:
		var p=cell(i)
		var z=tile*0.925
		var alpha=1.0
		if event:
			match event.type:
				"swap","miss":
					if i==event.a or i==event.b:
						p=cell(event.a+event.b-i).lerp(p,smoothstep(0.0,1.0,t))
				"drop":
					if event.falls.has(i):
						p.y-=tile*event.falls[i]*(1.0-t*t)
						if p.y<grid.position.y:continue
						alpha=min(1.0,(p.y-grid.position.y)/(tile*0.46))
				"gather":
					if i in event.from:p=cell(event.from[i]).lerp(p,smoothstep(0.0,1.0,t))
				"match":
					if i in event.cells:
						z*=max(0.001,1+0.18*sin(t*TAU)-t)
						alpha=1-t
						halo(p,tile*0.9,HUES[event.kind]*Color(1,1,1,1-t))
		if i==selected:z*=1.07
		gem(board[i],p,z,alpha)
		if i in battle.locks:
			for d in [-1,1]:
				line(p+Vector2(-0.39,d*0.37)*tile,p+Vector2(0.39,-d*0.37)*tile,INK,10)
				line(p+Vector2(-0.39,d*0.37)*tile,p+Vector2(0.39,-d*0.37)*tile,PALE,4)
			diamond(p,15,INK)
			diamond(p,9,PALE)
		if i==selected or (not event and idle>=6 and i in [hint[0],hint[1]] and selected<0):
			var a=1.0 if i==selected else 0.62+0.37*sin(now*5)
			draw_rect(Rect2(p-Vector2.ONE*tile*0.48,Vector2.ONE*tile*0.96),Color(1,1,0.8,a),false,4,true)
	frame(grid.grow(12))
	var foot=Vector2(W/2,grid.end.y+12+(H-grid.end.y-12)*0.5)
	var status="인접한 보석을 바꿔 3개 이상 맞추세요"
	if state[3]>0:status="제 "+str(state[3]+1)+" 턴     /     보석을 교환하세요"
	if idle>=6:status="빛나는 두 칸을 바꿔 보세요"
	if event:
		status="연쇄 진행 중"
		if total_damage:status="누적 피해   "+str(total_damage)
		if total_heal:status+="      회복   +"+str(total_heal)
	if msg_time>0:status=message
	if impact_left>0:status=data[2]+"   /   아군 피해 "+str(incoming_damage)
	label(status,foot,27 if tall else 23,LIGHT,grid.size.x-45)
	if not tall:
		for d in [-1,1]:rule(foot+Vector2(d*403,0),116)
	effects(t)
	if impact_left>0:
		var p=cards[1].get_center()
		var a=impact_left/IMPACT_TIME
		var v=Vector2(0.5,-0.32)*cards[1].size.x
		var q=(p-v).lerp(p+v,minf(1,(1-a)*4))
		line(p-v,q,Color(1,0.19,0.08,a),21*a)
		line(p-v,q,Color(1,0.97,0.72,a),6*a)
		glint(q,112*a,Color(1,0.61,0.32,a))
		label("-"+str(incoming_damage),p-Vector2(0,48*(1-a)),65,Color("ffb293"))

func gem(value,p,z,alpha=1.0):
	var k=value&7
	var power=value>=8
	var pulse=0.5+0.5*sin(now*5+p.x)
	if power:
		halo(p,z*(0.8+pulse*0.23),Color(1,0.95,0.45,alpha))
		z*=0.91
	var rect=Rect2(p-Vector2.ONE*z/2,Vector2.ONE*z)
	draw_texture_rect(TILE[k],rect,false,Color(1,1,1,alpha))
	if power:
		draw_rect(rect.grow(2),Color(1,0.98,0.68,alpha),false,3,true)
		glint(p+Vector2(0.33,-0.34)*z,z*(0.26+0.10*pulse),LIGHT)
		glint(p+Vector2(-0.37,0.3)*z,z*0.19,Color.WHITE)

func portrait(i):
	var r=cards[i]
	var l=battle.stage
	var data=STAGES[l]
	var hp=state[0] if i else state[1]
	if not i and event and event.type=="match" and event.kind==4:
		hp=max(0,event.before_enemy-event.amount*(salvo+1))
	var mx=1000 if i else data[4]
	var frac=float(hp)/mx
	var x=r.get_center().x
	var y=r.position.y
	var w=r.size.x
	var h=r.size.y
	var accent=Color("3399de") if i else Color("dc3d23")
	var tex=PEOPLE[5 if i else l]
	var body_h=h-(130 if tall else 185)
	var body=Rect2(r.position,Vector2(w,body_h))
	draw_rect(r.grow(6),BLACK)
	grad(r,Color("112438") if i else Color("381a20"),INK)
	var source=Rect2(0,0,tex.get_width(),tex.get_height())
	if tall:
		source.size.y=source.size.x*body_h/w
		source.position.y=clampf(385.0-source.size.y*0.36,0.0,tex.get_height()-source.size.y)
	elif body_h/w>1.3333:
		source.size.x=source.size.y*w/body_h
		source.position.x=(tex.get_width()-source.size.x)*0.5
	else:source.size.y=source.size.x*body_h/w
	draw_texture_rect_region(SEA,body,Rect2(450,20,680,600),Color(0.54,0.54,0.6))
	grad(body,Color(accent,0.20),Color(accent,0.05))
	draw_texture_rect_region(tex,body,source,Color(1+(1-frac)*0.5,0.35+frac*0.65,0.35+frac*0.65))
	draw_rect(body,Color(1,0.03,0,0.26*(1-frac)))
	if flash[i]>0:draw_rect(body,Color(1,0.47,0.26,flash[i]))
	var y0=body.end.y
	grad(Rect2(r.position.x,y0-92,w,92),Color(0.01,0.03,0.07,0),INK)
	label("이순신" if i else data[1],Vector2(x,y0-28),31 if tall else 36,LIGHT,w-29)
	var bar=Rect2(r.position.x+21,y0+1,w-42,31)
	draw_rect(bar.grow(2),GOLD)
	draw_rect(bar.grow(1),Color("260e13"))
	if frac>0:grad(Rect2(bar.position,Vector2(bar.size.x*frac,bar.size.y)),accent.lightened(0.21),accent.darkened(0.42))
	for j in range(1,10):
		var p=bar.position+Vector2(bar.size.x*j/10,0)
		line(p,p+Vector2(0,31),Color(0,0,0,0.21),1)
	label(str(hp)+" / "+str(mx),bar.get_center(),23,Color.WHITE)
	var detail=""
	var heading=""
	if i:
		heading="분노   +"+str(state[2])+"%"
		detail="최대 분노  /  백병전 전환" if state[2]==110 else "공격력 증가   /   최대 +110%"
	else:
		heading="공격까지 %.1f초   /   피해 %d" % [ceilf(battle.remaining*10)/10,battle.damage()]
		detail=data[3] if l!=4 else NAMES[battle.guard]+" 방어 중  ·  피해 절반"
	var urgent=not i and battle.remaining<=3.0
	var tint=HUES[3] if i else Color("ffaf66")
	if urgent:tint=Color("ff5442").lerp(LIGHT,0.3+0.28*sin(12*battle.remaining))
	label(heading,Vector2(x,y0+(53 if tall else 58)),23 if tall else 25,tint,w-30)
	var gauge=Rect2(bar.position.x,y0+(72 if tall else 81),bar.size.x,12 if tall else 15)
	var fill=state[2]/110.0 if i else clampf(1.0-battle.remaining/battle.interval,0,1)
	draw_rect(gauge.grow(2),tint if urgent else BRONZE)
	draw_rect(gauge,Color("251632") if i else Color("341613"))
	if fill>0:
		var filled=Rect2(gauge.position,Vector2(gauge.size.x*fill,gauge.size.y))
		grad(filled,tint,Color("9132d5") if i else Color("dc3211" if urgent else "d56808"))
		line(Vector2(filled.end.x,filled.position.y),filled.end,LIGHT,2)
		if not i:halo(Vector2(filled.end.x,filled.get_center().y),15,Color(tint,0.75))
	if not tall and not i:
		label(data[2],Vector2(x,y0+120),23,GOLD)
		for d in [-1,1]:diamond(Vector2(x+d*83,y0+120),4,BRONZE)
	label(detail,Vector2(x,y0+(103 if tall else (133 if i else 150))),20,PALE,w-38)
	frame(r)

func effects(t):
	for b in burst:
		if b[3]<=0:continue
		var p=b[0]
		halo(p,12,Color(b[2],b[3]))
		line(p,p-b[1]*0.031,Color(b[2],min(1.0,b[3]*4)),3)
	if not event or event.type!="match":return
	var k=event.kind
	var dest=cards[1 if k in [2,3] else 0].get_center()
	if k in [2,3] and impact_left>0:dest.y+=60
	var c=HUES[k]
	var a=1-t
	if k==4:
		var phase=clampf((elapsed-salvo*0.38)/0.46,0,1)
		var source=cards[1].get_center()
		var target=dest+Vector2(12,22)*(salvo-1)
		var points=[source]
		for j in range(1,24):
			var p=source.lerp(target,j/24.0)
			p.y+=sin(j*7+floor(now*25))*21
			points.append(p)
		points.append(target)
		path(points,Color(0.15,0.53,1,0.55*(1-phase)),26)
		path(points,Color(0.52,0.9,1,1-phase),11)
		path(points,Color(1,1,1,1-phase),4)
		halo(target,370*(1-phase),Color(0.4,0.85,1,0.95))
		for r in [92,166,221]:
			draw_arc(target,phase*r+5,0,TAU,64,Color(0.7,0.92,1,1-phase),6,true)
		halo(source,150,Color(0.2,0.7,1,1-phase))
	for j in event.cells:
		var p=cell(j)
		var v=p.lerp(dest,min(1.0,t*2))
		line(v,p.lerp(dest,max(0.0,t*2-0.36)) if t<0.68 else dest,Color(c,a),5)
		halo(v,39,Color(c,a))
	if k==0 or k==4:
		var radius=cards[0].size.x*0.68
		var v=Vector2(1,-0.6 if salvo%2==0 else 0.6)*radius
		var phase=fmod(elapsed,0.38)/0.38 if k==4 else t
		var q=dest-v+v*2*min(1.0,phase*4)
		line(dest-v,q,Color(c,1-phase),22*(1-phase))
		line(dest-v,q,Color(1,1,0.8,1-phase),7*(1-phase))
		glint(q,130*(1-phase),Color(1,0.85,0.65,1-phase))
	else:
		halo(dest,205,Color(c,a))
		draw_arc(dest,30+130*t,0,TAU,56,Color(c,a),max(1,9*a),true)
	var number=str(event.amount)
	var txt=("+" if k in [2,3] else "-")+number+("%" if k==3 else "")
	if k==4:txt="-"+str(event.amount*(salvo+1))
	label(txt,dest-Vector2(0,42*t),65,LIGHT,cards[0].size.x-5)
	var title=NAMES[k]
	if k==4:title="수군 총공세   "+str(salvo+1)+"격"
	elif event.overflow:title="분노 폭발"
	elif event.power:title="강화 "+title
	if event.chain>1:title=str(event.chain)+"연쇄   "+title
	plaque(grid.get_center(),356,70,Color("081320ec"),GOLD)
	label(title,grid.get_center(),36,c,300)


func dialog():
	if overlay=="help":
		guide()
		return
	var z=1.12 if tall else 1.0
	var size=Vector2(592,536)*z
	var r=Rect2(center-size/2,size)
	panel(r)
	var title=""
	var info=""
	var detail=""
	var choices=[]
	match overlay:
		"continue":
			title="출전할 해전"
			info="제 "+str(unlocked+1)+" 전   "+STAGES[unlocked][0]
			detail="처음부터 시작해도 해금한 전투는 유지됩니다"
			choices=[["continue","이어하기"],["first","처음부터"]]
		"credits":
			title="만든 사람"
			info="2026년 정상혁 제작"
			detail="배민 을지로체 사용"
			choices=[["close","돌아가기"]]
		"pause":
			title="일시 정지"
			info=STAGES[battle.stage][0]
			detail=STAGES[battle.stage][2]+"   ·   "+STAGES[battle.stage][3]
			choices=[["close","계속 전투"],["help","게임 방법"],["home","타이틀로"]]
			icon("silent" if muted else "sound",center+Vector2(-221,-205)*z,29*z)
			icon("full",center+Vector2(221,-205)*z,29*z)
		"won","lost":
			var win=overlay=="won"
			title=("전 해전 승리" if battle.stage==4 else "승리") if win else "패배"
			info=STAGES[battle.stage][0]+"    /    "+str(state[3])+"턴"
			detail="최고 "+str(battle.stats[0])+"연쇄     강화 발동 "+str(battle.stats[1])+"회     총공세 "+str(battle.stats[2])+"회"
			if win:
				if battle.stage<4:
					choices=[["next","다음 해전"],["home","타이틀로"]]
				else:
					choices=[["home","타이틀로"],["first","처음부터"]]
			else:choices=[["retry","다시 도전"],["help","게임 방법"],["home","타이틀로"]]
	if overlay=="continue":icon("close",center+Vector2(232,-205)*z,28*z)
	label(title,center-Vector2(0,194)*z,54*z,GOLD)
	rule(center-Vector2(0,140)*z,172*z)
	label(info,center-Vector2(0,85)*z,34*z)
	label(detail,center-Vector2(0,36)*z,23*z,PALE,size.x-74)
	if overlay=="credits":
		logo(center+Vector2(0,37)*z,311*z)
		label("Godot Engine   /   godotengine.org/license",center+Vector2(0,116)*z,18*z,PALE)
	for i in choices.size():
		button(choices[i][0],choices[i][1],center+Vector2(0,185-(choices.size()-i-1)*78)*z,364*z,62*z,i==0)

const HELP=[
	["교환과 전투",[
		["목표","왼쪽 적장의 체력을 먼저 0으로 만드세요.","오른쪽 이순신의 체력이 0이 되면 패배합니다."],
		["조작","보석을 상하좌우로 한 칸 끌거나, 이웃한 두 칸을","차례로 누르세요. 대각선 교환은 할 수 없습니다."],
		["매치","같은 보석을 가로 또는 세로로 3개 이상 이으세요.","실패한 교환은 되돌아오며 턴을 쓰지 않습니다."],
		["적의 공격","주황색 게이지가 차면 적이 공격합니다. 가만히 있거나","연쇄가 이어질 때도 시간이 흐릅니다. 3초 전부터 빨갛게 빛납니다."],
		["힌트","6초가 지나면 교환할 두 칸이 빛납니다. 막히면 자동으로","섞입니다. 일시 정지와 도움말을 열면 시간이 멈춥니다."]]],
	["보석의 효과",[
		["백병전","칼로 적을 벱니다. 보석 3개로 기본 피해 60을 줍니다.","백병전을 방어하는 적에게는 화포가 유리합니다."],
		["화포","포탄으로 적을 공격합니다. 3개로 기본 피해 60을","줍니다. 화포 방어 중에는 백병전을 노리세요."],
		["회복","3개로 체력 48을 회복합니다. 최대 체력은 1,000입니다.","적의 다음 공격보다 체력이 낮다면 회복이 우선입니다."],
		["분노","3개로 공격력 보너스가 15%p 오릅니다. 최대 +110%에","도달한 뒤 맞춘 분노는 백병전 공격으로 바뀝니다."],
		["수자","5개 이상 연결하면 나오는 푸른 보석입니다.","셋이 모이면 연속 공격과 회복이 함께 발동합니다."]]],
	["강화와 연쇄",[
		["연쇄","빈칸에 보석이 떨어져 다시 맞으면 연쇄가 됩니다.","단계마다 효과가 15%씩 늘며 최대 90% 증가합니다."],
		["4개 이상","같은 색의 빛나는 스킬 보석이 남습니다. 같은 색과","함께 맞추면 1개당 기본 효과의 2배가 추가됩니다."],
		["5개 이상","스킬 보석과 수자가 함께 생깁니다. 가로세로의","교차점이 같은 ㄴ자, T자, 십자도 하나로 셉니다."],
		["총공세","수자는 판 아래 중앙으로 자동 집결합니다. 셋이","맞으면 기본 450 피해를 세 번 주고 체력 250을 회복합니다."],
		["진행","승리하면 다음 해전이 열립니다. 매번 체력은 최대로,","분노는 0으로 시작합니다. 패배한 해전은 재도전하세요."]]],
	["적장의 전술",[
		["한산도","기습을 받으면 분노 보너스가 15%p 깎입니다.","분노를 모은 뒤 적이 공격하기 전에 공격하세요."],
		["안골포","철갑 방어로 백병전 피해를 절반만 받습니다.","화포와 수자를 적극적으로 활용하세요."],
		["정유재란","적이 공격하면 2턴 동안 5칸을 바꿀 수 없습니다.","묶인 칸도 주변 보석을 움직여 맞출 수 있습니다."],
		["명량","화공 피해에는 화상 피해 36이 포함됩니다. 회복 보석의","효과가 반으로 줄어드니 빨리 승부를 내세요."],
		["노량","적이 공격할 때마다 백병전과 화포를 번갈아 절반씩","막습니다. 적 체력이 절반 이하면 공격력이 45 오릅니다."]]]
]

func guide():
	var page=HELP[help_page]
	var h=958 if tall else 746
	var w=704 if tall else 906
	var rect=Rect2(center-Vector2(w,h)*0.5,Vector2(w,h))
	panel(rect)
	var top=rect.position.y
	var x=rect.position.x
	label(page[0],Vector2(W/2,top+62),44,GOLD)
	label(str(help_page+1)+" / 4",Vector2(x+72,top+61),25,PALE)
	icon("close",Vector2(rect.end.x-65,top+62),30)
	rule(Vector2(W/2,top+105),w*0.4)
	var step_h=126 if tall else 91
	for i in 5:
		var entry=page[1][i]
		var y=top+110+(i+0.5)*step_h
		if i>0:line(Vector2(x+39,y-step_h/2),Vector2(rect.end.x-39,y-step_h/2),Color("375063"))
		if help_page==1:gem(i,Vector2(x+(66 if tall else 73),y),56)
		if help_page==2 and i==1:gem(8,Vector2(x+69,y),54)
		if tall:
			var left=x+116 if help_page==1 or (help_page==2 and i==1) else x+39
			label(entry[0],Vector2(left,y-36),27,GOLD,0,1)
			for j in 2:label(entry[j+1],Vector2(left,y+j*32+1),25,LIGHT,rect.end.x-left-32,1)
		else:
			var dx=144 if help_page==1 or (help_page==2 and i==1) else 109
			label(entry[0],Vector2(x+dx,y),25,GOLD,111)
			for j in 2:label(entry[j+1],Vector2(x+218,y+(j-0.5)*31),23,LIGHT,w-244,1)
	label("전투 양상과 무장들의 초상화는 허구입니다.",Vector2(W/2,rect.end.y-143),23,PALE)
	label("실제 역사적 사실은 수업 시간에 배우세요.",Vector2(W/2,rect.end.y-113),23,PALE)
	button("back" if help_page else "close","이전" if help_page else "돌아가기",Vector2(W/2-144,rect.end.y-59),259,62)
	button("forward" if help_page<3 else "close","다음" if help_page<3 else "확인",Vector2(W/2+144,rect.end.y-59),259,62,true)
