extends SceneTree

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.12, 0.07)
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	for i in HandVariant.SKIN_TONES.size():
		var hand := HandRig3D.new()
		var profile: HandProfile = load("res://data/hands/generico.tres").duplicate()
		profile.vary = false
		profile.skin_look = HandVariant.SKIN_TONES[i]
		hand.profile = profile
		hand.position = Vector2(640, 420)
		hand.scale = Vector2.ONE * 0.75
		root.add_child(hand)
		hand.set_lamps([{"at": Vector2(640, 150), "radius": 1400.0, "strength": 0.9}])
		await create_timer(1.4).timeout
		root.get_texture().get_image().save_png("user://tom_%d.png" % i)
		hand.queue_free()
		await process_frame
	quit()
