extends Node3D

var sound_mgr: SoundManager
var hud: HudManager
var player: PlayerController

var store_world: StoreWorld
var kost_world: KostWorld
var ep1: Episode1Director
var ep2: Episode2Director

var active_episode := 0  # 0 = Title cinematic, 1 = Ep1 Jaya Mart, 2 = Ep2 Kamar 304
var paused := false
var _title_orbit := 0.0
var _capture_mode := false
var _capture_step := 0
var _capture_timer := 0.0


func _ready() -> void:
	sound_mgr = SoundManager.new()
	add_child(sound_mgr)

	hud = HudManager.new()
	add_child(hud)

	player = PlayerController.new()
	add_child(player)
	player.footstep_played.connect(_on_player_footstep)

	# Build Episode 1 world immediately in CLEAR MOONLIT NIGHT behind the Title Screen!
	_mount_episode1()
	store_world.set_weather("clear_night")
	sound_mgr.start_ambience(true, "clear_night")

	hud.episode_selected.connect(_start_episode)
	hud.intro_skipped.connect(_on_intro_skipped)
	hud.dialogue_chosen.connect(_on_dialogue_chosen)
	hud.phone_reply_chosen.connect(_on_phone_reply)
	hud.phone_toggled.connect(_on_phone_toggled)
	hud.interact_pressed.connect(_on_interact)
	hud.crouch_pressed.connect(func(): player.toggle_crouch())
	hud.pause_toggled.connect(_toggle_pause)
	hud.retry_checkpoint_pressed.connect(_on_retry_checkpoint)
	hud.return_title_pressed.connect(_return_to_title)
	hud.cctv_closed.connect(func():
		if ep1 != null:
			ep1.close_cctv()
	)
	hud.peephole_closed.connect(func():
		if ep2 != null:
			ep2.close_peephole()
	)
	hud.document_closed.connect(func():
		if active_episode == 1 and ep1 != null:
			ep1.close_document()
		elif active_episode == 2 and ep2 != null:
			ep2.close_document()
	)
	hud.settings_changed.connect(func(vol: float, sens: float, _vhs: bool, _touch: bool):
		sound_mgr.set_master_volume(vol)
		player.sensitivity = sens
	)

	# Automated visual verification screenshot mode (pass --capture-preview on desktop)
	if "--capture-preview" in OS.get_cmdline_user_args() or "--capture-preview" in OS.get_cmdline_args():
		_capture_mode = true
		_capture_step = 0
		_capture_timer = 0.6


func _mount_episode1() -> void:
	_clear_worlds()
	store_world = StoreWorld.new()
	add_child(store_world)
	ep1 = Episode1Director.new()
	add_child(ep1)
	ep1.setup(store_world, player, hud, sound_mgr)


func _mount_episode2() -> void:
	_clear_worlds()
	kost_world = KostWorld.new()
	add_child(kost_world)
	ep2 = Episode2Director.new()
	add_child(ep2)
	ep2.setup(kost_world, player, hud, sound_mgr)


func _clear_worlds() -> void:
	if ep1 != null:
		ep1.queue_free()
		ep1 = null
	if ep2 != null:
		ep2.queue_free()
		ep2 = null
	if store_world != null:
		store_world.queue_free()
		store_world = null
	if kost_world != null:
		kost_world.queue_free()
		kost_world = null


func _start_episode(ep: int) -> void:
	paused = false
	hud.set_pause_visible(false)
	active_episode = ep
	if ep == 1:
		if store_world == null:
			_mount_episode1()
		ep1.start_episode()
	else:
		_mount_episode2()
		ep2.start_episode()


func _return_to_title() -> void:
	paused = false
	active_episode = 0
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mount_episode1()
	store_world.set_weather("clear_night")
	hud.show_title(true)
	sound_mgr.start_ambience(true, "clear_night")


func _toggle_pause() -> void:
	if active_episode == 0:
		return
	paused = not paused
	hud.set_pause_visible(paused)
	player.controls_enabled = not paused and not hud.phone_open and not hud.dialogue_open and not hud.cctv_open and not hud.peephole_open and not hud.doc_open
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_player_footstep(running: bool) -> void:
	sound_mgr.play_2d("sfx_footstep_dry", -6.0 if running else -12.0, 0.08)


func _on_intro_skipped() -> void:
	if active_episode == 1 and ep1 != null:
		ep1.skip_intro()
	elif active_episode == 2 and ep2 != null:
		ep2.skip_intro()


func _on_dialogue_chosen(idx: int) -> void:
	if active_episode == 1 and ep1 != null:
		ep1.choose_dialogue(idx)


func _on_phone_reply(idx: int) -> void:
	if active_episode == 1 and ep1 != null:
		ep1.choose_phone_reply(idx)
	elif active_episode == 2 and ep2 != null:
		ep2.choose_phone_reply(idx)


func _on_phone_toggled() -> void:
	if active_episode == 1 and ep1 != null:
		ep1.toggle_phone()
	elif active_episode == 2 and ep2 != null:
		ep2.toggle_phone()


func _on_interact() -> void:
	if active_episode == 1 and ep1 != null:
		ep1.trigger_interact()
	elif active_episode == 2 and ep2 != null:
		ep2.trigger_interact()


func _on_retry_checkpoint() -> void:
	if active_episode == 1 and ep1 != null:
		ep1.retry_act3_checkpoint()
	elif active_episode == 2 and ep2 != null:
		ep2.retry_act3_checkpoint()


func _unhandled_input(event: InputEvent) -> void:
	if active_episode == 0:
		return
	if event.is_action_pressed("pause"):
		if hud.doc_open:
			if active_episode == 1 and ep1 != null:
				ep1.close_document()
			elif active_episode == 2 and ep2 != null:
				ep2.close_document()
		elif hud.cctv_open and ep1 != null:
			ep1.close_cctv()
		elif hud.peephole_open and ep2 != null:
			ep2.close_peephole()
		elif hud.phone_open:
			_on_phone_toggled()
		else:
			_toggle_pause()
	elif not paused:
		if event.is_action_pressed("interact"):
			_on_interact()
		elif event.is_action_pressed("phone"):
			_on_phone_toggled()


func _process(delta: float) -> void:
	if _capture_mode:
		_process_preview_capture(delta)
		return

	# Feed mobile touch inputs to PlayerController
	player.virtual_move = hud.touch_move_vec
	player.virtual_breath = hud.touch_holding_breath
	var t_look := hud.consume_touch_look()
	if t_look.length_squared() > 0.0001:
		player.apply_look_delta(t_look.x, t_look.y)

	if active_episode == 0:
		# Slow cinematic horror drift framing the glowing JAYA MART 24 JAM sign & rainy storefront!
		_title_orbit += delta * 0.14
		var cam_pos := Vector3(2.8 + sin(_title_orbit) * 0.9, 1.65, -14.2)
		player.set_spawn(cam_pos, 0.0, 0.0)
		player.set_camera_cutscene_look(Vector3(-0.3, 2.2, -6.2), 1.0, 100.0)
		if store_world != null:
			store_world.update_environment(delta, true, true, false)
		return

	if paused:
		return

	if active_episode == 1 and ep1 != null:
		ep1.update_episode(delta)
	elif active_episode == 2 and ep2 != null:
		ep2.update_episode(delta)


func _process_preview_capture(delta: float) -> void:
	_capture_timer -= delta
	if _capture_timer > 0.0:
		if store_world != null:
			store_world.update_environment(delta, ep1.power_on if ep1 else true, true, false)
		if kost_world != null:
			kost_world.update_environment(delta, true, true, false)
		return

	var out_dir := "res://_preview_shots/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	match _capture_step:
		0:
			# Shot 1: Title screen framing glowing JAYA MART 24 JAM neon sign under CLEAR MOONLIT NIGHT (no rain!)
			store_world.set_weather("clear_night")
			player.set_spawn(Vector3(2.8, 1.75, -14.2), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(-0.2, 2.35, -6.2), 1.0, 100.0)
			_capture_timer = 0.25
			_capture_step = 1
		1:
			_save_shot("shot1_title.png")
			# Shot 2: Episode 1 inside Jaya Mart during foggy wind/drizzle looking at stocked shelves + intruder
			store_world.set_weather("foggy_wind")
			hud.show_title(false)
			hud.set_clock("01:44 WIB  |  JAYA MART")
			hud.set_objective("Layani pria berjaket gelap di Meja Kasir.")
			hud.show_subtitle("Pria Berjaket: \"Sendirian aja ya Mas jaga malam ini?\"", 9.0)
			ep1.intruder.visible = true
			ep1.intruder.global_position = Vector3(-1.35, 0.0, -2.55)
			ep1.intruder.face_point(Vector3(-3.3, 0.0, -2.55), 1.0, 100.0)
			ep1.intruder.play_anim("Idle", 0.0)
			player.set_spawn(Vector3(-3.3, 0.0, -2.55), -PI * 0.5, -0.02)
			player.set_camera_cutscene_look(Vector3(0.4, 1.45, -2.55), 1.0, 100.0)
			_capture_timer = 0.25
			_capture_step = 2
		2:
			_save_shot("shot2_ep1_store_intruder.png")
			# Shot 3: Episode 1 Act 5 Storm Blackout with volumetric flashlight beam!
			store_world.set_weather("storm")
			store_world.set_power_on(false)
			ep1.power_on = false
			ep1.intruder.global_position = Vector3(1.5, 0.0, -0.4)
			ep1.intruder.rotation_degrees.y = -135.0
			ep1.intruder.set_flashlight_on(true, 7.0)
			ep1.intruder.play_anim("LookAround", 0.0)
			hud.set_danger(0.72)
			hud.show_subtitle("JEGLEK!! Listrik padam... sinar senternya menyapu lorong!", 9.0)
			player.set_spawn(Vector3(-2.6, 0.0, -3.5), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(1.5, 1.35, -0.4), 1.0, 100.0)
			_capture_timer = 0.25
			_capture_step = 3
		3:
			_save_shot("shot3_ep1_blackout_beam.png")
			# Shot 4: Episode 2 Kamar 304 framing Study Desk + Realistic Thesis/WA Laptop Screen + PSX Props
			_mount_episode2()
			hud.show_title(false)
			hud.set_danger(0.08)
			hud.set_clock("23:20 WIB  |  KAMAR 304 (KEMARAU)  |  BUKTI 0/3")
			hud.set_objective("Selesaikan Revisi Skripsi di Laptop [E].")
			hud.show_subtitle("Malam kemarau sunyi diterangi bulan. Revisi BAB IV tinggal sedikit lagi...", 9.0)
			player.set_spawn(Vector3(0.45, 0.0, -0.55), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(2.42, 0.96, -1.15), 1.0, 100.0)
			_capture_timer = 0.3
			_capture_step = 4
		4:
			_save_shot("shot4_ep2_kamar304.png")
			# Shot 5: Verify Touch HUD layout (zero overlaps across top-left, top-right, bottom joystick, buttons & subtitle!)
			hud.touch_enabled = true
			hud.set_phone_unread(true, "Dina")
			hud.set_hiding_ui(false, false, 1.0)
			hud._sync_hud_state()
			player.set_spawn(Vector3(-1.3, 0.0, -0.9), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(1.2, 1.25, 1.2), 1.0, 100.0)
			_capture_timer = 0.25
			_capture_step = 5
		5:
			_save_shot("shot5_mobile_ui_check.png")
			get_tree().quit(0)


func _save_shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://_preview_shots/" + name)
	img.save_png(path)
	print("Saved preview shot: " + path)
