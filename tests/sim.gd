extends SceneTree
const Battle=preload("res://src/battle.gd")
func _init():
	for strategy in [0,1,2]:
		for level in 5:
			var wins=0
			var total=0
			var su=0
			var left=0
			var r=RandomNumberGenerator.new()
			r.seed=123456
			for seed_value in range(1,151):
				var battle=Battle.new(level,seed_value)
				while battle.hp and battle.enemy:
					battle.advance_time(2.5)
					if not battle.hp:break
					var action=battle.moves[r.randi()%battle.moves.size()]
					if r.randf()<strategy*0.45:
						for m in battle.moves:
							if m[2]>action[2]:action=m
					battle.play(action[0],action[1])
					var animation=0.0
					for e in battle.events:
						match e.type:
							"swap":animation+=0.18
							"match":animation+=1.32 if e.kind==4 else (0.39 if e.power else 0.3)
							"drop":animation+=0.23
							"gather":animation+=0.34
							"shuffle":animation+=0.5
					battle.events.clear()
					battle.advance_time(animation)
				total+=battle.turns
				su+=battle.stats[2]
				left+=battle.hp
				if not battle.enemy:wins+=1
			print(strategy," / ",level+1,": ",wins*100/150,"% turns ",total/150.0," salvos ",su/150.0," hp ",left/150)
	quit()
