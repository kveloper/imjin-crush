extends SceneTree
const Battle = preload("res://src/battle.gd")
var game
var checked={}
var inputs=0
func _initialize():
	run.call_deferred()

func pointer(p,pressed,touch):
	var e
	if touch:
		e=InputEventScreenTouch.new()
		e.index=0
	else:
		e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=pressed
	e.position=p*game.scale
	game._input(e)
func move(a,b,touch,drag):
	var p=game.cell(a)
	var q=game.cell(b)
	pointer(p,true,touch)
	if drag:
		var e=InputEventScreenDrag.new() if touch else InputEventMouseMotion.new()
		if touch:e.index=0
		e.position=q*game.scale
		game._input(e)
	else:
		pointer(p,false,touch)
		pointer(q,true,touch)
	pointer(q,false,touch)
	inputs+=1
	while game.event:
		var ev=game.event
		checked[ev.type]=true
		if ev.type=="match":
			checked[ev.kind]=true
			if ev.power:checked["skill"]=true
			if ev.overflow:checked["overflow"]=true
		game.update_game(game.duration)
	assert(game.state==game.battle.state())
	assert(game.board==game.battle.board)

func test_clock():
	for level in 5:
		game.start(level)
		var b=game.battle
		var period=b.interval
		game.update_game(period-0.125)
		assert(b.hp==1000 and b.turns==0)
		for panel in ["pause","help"]:
			game.action(panel)
			game.update_game(60)
			assert(is_equal_approx(b.remaining,0.125))
			game.action("close")
		game.update_game(0.25)
		assert(b.turns==0 and b.hp==1000-b.damage())
		assert(is_equal_approx(b.remaining,period-0.125))
		assert(game.impact_left>0)
		if level==2:assert(b.locks.size()==5)
		if level==4:assert(b.guard==Battle.GUN)
		game.update_game(period*2)
		assert(b.hp==1000-3*b.damage())
		game.update_game(period*3)
		game.update_game(1)
		assert(game.overlay=="lost" and b.turns==0)
		game.action("retry")
		assert(game.battle.remaining==period and game.battle.hp==1000)
	# Force a hit during a swap, then finish all animations.
	game.start(0)
	game.battle=Battle.new(0,123)
	var b=game.battle
	game.board=b.board.duplicate()
	var m=b.moves[0]
	game.try_move(m[0],m[1])
	var hp=b.hp
	b.remaining=0.02
	game.update_game(0.03)
	assert(game.event.type=="swap" and game.state[0]==hp-b.damage())
	while game.event:game.update_game(game.duration)
	assert(game.state==b.state())
	assert(b.hp==hp-b.damage())
	checked["enemy"]=true
	print("PASS clock, pause, help, timeout, retry and concurrent attack")

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.muted=true
	test_clock()
	var failed=false
	for level in 5:
		var victory=false
		for attempt in range(1,13):
			game.start(level)
			game.battle=Battle.new(level,attempt)
			var b=game.battle
			game.board=b.board.duplicate()
			game.state=b.state()
			var invalid=false
			for i in 6:
				if b.score_at(i)==0:
					b.exchange(i,i+1)
					invalid=b.matches().is_empty()
					b.exchange(i,i+1)
					if invalid:
						var copy=b.board.duplicate()
						move(i,i+1,true,true)
						assert(b.turns==0 and b.board==copy)
						break
			while b.hp>0 and b.enemy>0:
				game.update_game(2.5)
				if b.hp<=0:
					game.update_game(1.0)
					break
				assert(not b.matches() and b.moves.size()>0)
				var m=b.moves[0]
				var last=b.turns
				move(m[0],m[1],last%2==0,last%4<2)
				assert(b.turns==last+1)
			if b.enemy==0:
				assert(game.overlay=="won")
				victory=true
			else:
				assert(game.overlay=="lost")
				failed=true
			if victory and attempt>=4:break
		assert(victory)
	assert(failed)
	for key in ["miss","swap","enemy","match","drop","gather","skill","overflow",0,1,2,3,4]:
		assert(key in checked,str(key))
	print("PASS ",inputs," exchanges with touch, mouse, drag, tap, win and defeat ",checked)
	quit()
