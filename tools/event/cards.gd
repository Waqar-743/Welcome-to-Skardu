extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	await process_frame
	var race=load("res://race/race.tscn").instantiate()
	root.add_child(race)
	race.testing=true
	race.path="user://event_cards.sar"
	race.handle(KEY_ENTER)
	race.path="user://event_cards.sar"
	race.tick(.05)
	race.tick(2)
	race.handle(KEY_ESCAPE)
	await capture("pause")
	race.handle(KEY_ESCAPE)
	race.tick(3)
	for n in 2:
		for i in range(1,1001):
			race.advance(i*5,0,.22-.004*n)
		await capture("result"+str(n))
		race.handle(KEY_ENTER)
		race.tick(3)
	race.audio.shutdown()
	await create_timer(.3).timeout
	quit()

func capture(page):
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/content/"+page+".jpg",.92)
