extends SceneTree
var game
func snap(name):
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.save_png("res://.build/"+name+".png")
func _initialize():
	render.call_deferred()
func render():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.muted=true
	await snap("menu")
	game.action("help")
	await snap("help")
	game.start(0)
	game.update_game(8.0)
	await snap("game")
	game.update_game(4.8)
	await snap("warning")
	var m=game.battle.moves[0]
	game.try_move(m[0],m[1])
	await create_timer(0.32).timeout
	await snap("move")
	game.start(4)
	game.state[1]=1500
	game.state[0]=650
	game.event={"kind":4,"type":"match","power":0,"cells":[44,45,46],"chain":3,"overflow":false,"amount":585,"before_enemy":2085}
	game.elapsed=0.03
	game.duration=1.32
	await snap("salvo")
	root.size=Vector2i(480,900)
	game.start(4)
	game.update_game(5.0)
	await snap("phone")
	game.action("help")
	game.help_page=1
	await snap("guide")
	game.action("home")
	await snap("small")
	quit()
