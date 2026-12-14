extends Node3D

var sound_mgr: SoundManager
var hud: HudManager
var player: PlayerController

var store_world: StoreWorld
var kost_world: KostWorld
var lookout_world: LookoutWorld
var ep1: Episode1Director
var ep2: Episode2Director
var ep3: Episode3Director

var active_episode := 0  # 0 = Title cinematic, 1 = Ep1 Jaya Mart, 2 = Ep2 Kamar 304, 3 = Ep3 Menara Pantau 07
var paused := false
var _is_loading := false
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

	# Build lightweight Title backdrop (StoreWorld only, CCTV off, NO 4 Mixamo NPCs yet!) + clean Menu Music (ZERO static!)
	_mount_title_backdrop()
	sound_mgr.start_menu_music()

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
		elif active_episode == 3 and ep3 != null:
			ep3.close_document()
	)
	hud.settings_changed.connect(func(vol: float, sens: float, _vhs: bool, _touch: bool):
		sound_mgr.set_master_volume(vol)
		player.sensitivity = sens
	)
	hud.mic_detection_toggled.connect(func(enabled: bool):
		sound_mgr.set_mic_detection_enabled(enabled)
		if enabled:
			hud.show_subtitle("Deteksi Mikrofon Asli AKTIF — tetap diam saat bersembunyi!", 3.5)
	)

	# Automated visual verification screenshot mode (pass --capture-preview on desktop)
	if "--capture-preview" in OS.get_cmdline_user_args() or "--capture-preview" in OS.get_cmdline_args():
		_capture_mode = true
		_capture_step = 0
		_capture_timer = 0.6
	elif "--stress-test" in OS.get_cmdline_user_args() or "--stress-test" in OS.get_cmdline_args():
		call_deferred("_run_episode_stress_test")


func _mount_title_backdrop() -> void:
	_clear_worlds()
	store_world = StoreWorld.new()
	add_child(store_world)
	store_world.set_weather("clear_night")


func _mount_episode1() -> void:
	if store_world == null:
		_clear_worlds()
		store_world = StoreWorld.new()
		add_child(store_world)
	elif ep1 != null:
		return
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


func _mount_episode3() -> void:
	_clear_worlds()
	lookout_world = LookoutWorld.new()
	add_child(lookout_world)
	ep3 = Episode3Director.new()
	add_child(ep3)
	ep3.setup(lookout_world, player, hud, sound_mgr)


func _clear_worlds() -> void:
	if ep1 != null:
		if ep1.home_world != null:
			ep1.home_world.queue_free()
			ep1.home_world = null
		ep1.queue_free()
		ep1 = null
	if ep2 != null:
		ep2.queue_free()
		ep2 = null
	if ep3 != null:
		ep3.queue_free()
		ep3 = null
	if store_world != null:
		store_world.queue_free()
		store_world = null
	if kost_world != null:
		kost_world.queue_free()
		kost_world = null
	if lookout_world != null:
		lookout_world.queue_free()
		lookout_world = null


func _start_episode(ep: int) -> void:
	if _is_loading:
		return
	_is_loading = true
	paused = false
	hud.set_pause_visible(false)
	hud.set_driving_hud(false)
	hud.set_phone_button_label("HP" if ep != 3 else "RADIO")
	player.controls_enabled = false
	player.set_driving_mode(false)
	player.set_camera_item_visible(false)
	player.set_walkie_visible(false)
	player.set_binoculars_zoom(false)
	player.set_flashlight(false)
	sound_mgr.set_music_theme("none")

	var ep_names := {
		1: "EPISODE 1 — RUMAH & JAYA MART 24 JAM",
		2: "EPISODE 2 — KAMAR 304 KOST MELATI",
		3: "EPISODE 3 — MENARA PANTAU 07: HUTAN LARANGAN",
	}
	hud.show_loading("● MEMUAT %s..." % ep_names.get(ep, "EPISODE"))
	# Yield 1 frame so iOS paints the loading screen IMMEDIATELY (never looks frozen!)
	await get_tree().process_frame

	if ep == 1:
		# Reuse StoreWorld if already present on Title backdrop, just attach Episode1Director lazily!
		if store_world == null:
			_clear_worlds()
			await get_tree().process_frame
		_mount_episode1()
		await get_tree().process_frame
		active_episode = 1
		hud.hide_loading()
		ep1.start_episode()
	elif ep == 2:
		# Free StoreWorld completely across 2 frames BEFORE loading KostWorld (prevents iPhone OOM/freeze!)
		_clear_worlds()
		await get_tree().process_frame
		await get_tree().process_frame
		_mount_episode2()
		await get_tree().process_frame
		active_episode = 2
		hud.hide_loading()
		ep2.start_episode()
	else:
		# Free previous world completely across 2 frames BEFORE loading LookoutWorld!
		_clear_worlds()
		await get_tree().process_frame
		await get_tree().process_frame
		_mount_episode3()
		await get_tree().process_frame
		active_episode = 3
		hud.hide_loading()
		ep3.start_episode()
	_is_loading = false


func _return_to_title() -> void:
	if _is_loading:
		return
	_is_loading = true
	paused = false
	active_episode = 0
	player.controls_enabled = false
	player.set_driving_mode(false)
	player.set_camera_item_visible(false)
	player.set_walkie_visible(false)
	player.set_binoculars_zoom(false)
	player.set_flashlight(false)
	hud.set_driving_hud(false)
	hud.set_phone_button_label("HP")
	hud.show_loading("● KEMBALI KE MENU UTAMA...")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().process_frame
	_clear_worlds()
	await get_tree().process_frame
	_mount_title_backdrop()
	await get_tree().process_frame
	hud.hide_loading()
	hud.show_title(true)
	sound_mgr.start_menu_music()
	_is_loading = false


func _run_episode_stress_test() -> void:
	print("[STRESS_TEST] Starting automated Title -> Ep1 -> Ep2 -> Ep3 transition test...")
	for ep in [1, 2, 3]:
		var t0 := Time.get_ticks_msec()
		await _start_episode(ep)
		var t1 := Time.get_ticks_msec()
		print("[STRESS_TEST] Episode %d loaded in %d ms | RAM=%.1f MB | intro_visible=%s" % [ep, t1 - t0, OS.get_static_memory_usage() / 1048576.0, str(hud.intro_overlay.visible)])
		hud._intro_lock_timer = 0.0
		_on_intro_skipped()
		await get_tree().process_frame
		await get_tree().process_frame
		print("[STRESS_TEST] Episode %d active gameplay | controls=%s | intro_visible=%s" % [ep, str(player.controls_enabled), str(hud.intro_overlay.visible)])
		await _return_to_title()
		print("[STRESS_TEST] Returned to Title cleanly | RAM=%.1f MB" % [OS.get_static_memory_usage() / 1048576.0])
	print("[STRESS_TEST] ALL 3 EPISODES PASSED WITH ZERO HANGS!")
	get_tree().quit(0)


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
	var sfx := "sfx_footstep_dry"
	if active_episode == 1 and ep1 != null:
		if ep1.in_home:
			sfx = "sfx_footstep_wood" if player.global_position.z > -3.0 else "sfx_footstep_dry"
		elif store_world != null and (player.global_position.z < -6.0 or player.global_position.z > 6.0) and store_world.current_weather in ["drizzle", "storm"]:
			sfx = "sfx_footstep_wet"
	elif active_episode == 2:
		# Room 304 has wooden planks; corridor & bathroom have tiles
		if player.global_position.x < 3.0 and player.global_position.z > -2.5 and player.global_position.z < 2.5:
			sfx = "sfx_footstep_wood"
	elif active_episode == 3:
		# Wooden footsteps on Menara 07 stairs & deck (y > 0.35m), dry forest needles/dirt on ground!
		sfx = "sfx_footstep_wood" if player.global_position.y > 0.35 else "sfx_footstep_dry"
	sound_mgr.play_2d(sfx, -5.0 if running else -10.5, 0.09)


func _on_intro_skipped() -> void:
	if active_episode == 1 and ep1 != null:
		ep1.skip_intro()
	elif active_episode == 2 and ep2 != null:
		ep2.skip_intro()
	elif active_episode == 3 and ep3 != null:
		ep3.skip_intro()


func _on_dialogue_chosen(idx: int) -> void:
	if active_episode == 1 and ep1 != null:
		ep1.choose_dialogue(idx)
	elif active_episode == 3 and ep3 != null:
		ep3.choose_dialogue(idx)


func _on_phone_reply(idx: int) -> void:
	if active_episode == 1 and ep1 != null:
		ep1.choose_phone_reply(idx)
	elif active_episode == 2 and ep2 != null:
		ep2.choose_phone_reply(idx)
	elif active_episode == 3 and ep3 != null:
		ep3.choose_phone_reply(idx)


func _on_phone_toggled() -> void:
	if active_episode == 1 and ep1 != null:
		ep1.toggle_phone()
	elif active_episode == 2 and ep2 != null:
		ep2.toggle_phone()
	elif active_episode == 3 and ep3 != null:
		ep3.toggle_phone()


func _on_interact() -> void:
	if active_episode == 1 and ep1 != null:
		ep1.trigger_interact()
	elif active_episode == 2 and ep2 != null:
		ep2.trigger_interact()
	elif active_episode == 3 and ep3 != null:
		ep3.trigger_interact()


func _on_retry_checkpoint() -> void:
	if active_episode == 1 and ep1 != null:
		ep1.retry_act3_checkpoint()
	elif active_episode == 2 and ep2 != null:
		ep2.retry_act3_checkpoint()
	elif active_episode == 3 and ep3 != null:
		ep3.retry_act3_checkpoint()


func _unhandled_input(event: InputEvent) -> void:
	if active_episode == 0:
		return
	if event.is_action_pressed("pause"):
		if hud.doc_open:
			if active_episode == 1 and ep1 != null:
				ep1.close_document()
			elif active_episode == 2 and ep2 != null:
				ep2.close_document()
			elif active_episode == 3 and ep3 != null:
				ep3.close_document()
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

	# Feed mobile touch inputs (including auto-sprint!) to PlayerController
	player.virtual_move = hud.touch_move_vec
	player.virtual_sprint = hud.touch_sprint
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
	elif active_episode == 3 and ep3 != null:
		ep3.update_episode(delta)


func _process_preview_capture(delta: float) -> void:
	_capture_timer -= delta
	if _capture_timer > 0.0:
		if store_world != null:
			store_world.update_environment(delta, ep1.power_on if ep1 else true, true, false)
		if kost_world != null:
			kost_world.update_environment(delta, true, true, false)
		if lookout_world != null:
			lookout_world.update_environment(delta)
		return

	var out_dir := "res://_preview_shots/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	match _capture_step:
		0:
			# Shot 1: Title screen framing Jaya Mart + Starry PSX Night Sky + Pine Forest + Highway!
			store_world.set_weather("clear_night")
			player.set_spawn(Vector3(3.2, 1.85, -14.5), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(-0.4, 2.2, -6.2), 1.0, 100.0)
			_capture_timer = 0.25
			_capture_step = 1
		1:
			_save_shot("shot1_title.png")
			# Shot 2: Episode 1 Act 1 Afternoon HomeWorld (16:30 WIB DAYSKY.hdr, Coffee, Brass Key, Neighborhood!)
			_mount_episode1()
			ep1._mount_home_world()
			hud.show_title(false)
			hud.set_clock("16:30 WIB  |  RUMAH (SORE CERAH)")
			hud.set_objective("Babak 1 (Sore di Rumah): Minum kopi sore & ambil Kunci Motor di meja depan [E].")
			hud.show_subtitle("Sore cerah jam 16:30 WIB... seduh kopi dulu sebelum berangkat ke Jaya Mart.", 9.0)
			ep1.home_world.set_front_door_open(true)
			player.set_spawn(Vector3(-0.2, 0.0, 0.8), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(-0.4, 1.05, -3.5), 1.0, 100.0)
			_capture_timer = 0.3
			_capture_step = 2
		2:
			_save_shot("shot2_ep1_home_afternoon.png")
			# Shot 3: Episode 1 Store with Rigged Animated PSX Intruder (Walk/Idle) + Detail Logbook + Fire Extinguisher!
			ep1._unmount_home_world()
			store_world.set_time_of_day("night")
			store_world.set_weather("clear_night")
			hud.set_clock("01:44 WIB  |  JAYA MART (CERAH)  |  BUKTI 2/4")
			hud.set_objective("Layani pria berjaket gelap di Meja Kasir.")
			hud.show_subtitle("Pria Berjaket: \"Sendirian aja ya Mas jaga malam ini?\"", 9.0)
			ep1.intruder.visible = true
			ep1.intruder.global_position = Vector3(-1.35, 0.0, -2.55)
			ep1.intruder.face_point(Vector3(-3.3, 0.0, -2.55), 1.0, 100.0)
			ep1.intruder.play_anim("Walk", 0.0)
			player.set_spawn(Vector3(-3.3, 0.0, -2.55), -PI * 0.5, -0.02)
			player.set_camera_cutscene_look(Vector3(0.4, 1.38, -2.55), 1.0, 100.0)
			_capture_timer = 0.35
			_capture_step = 3
		3:
			_save_shot("shot3_ep1_rigged_npc.png")
			# Shot 4: Exterior Real-World Highway, Houses Across Street, Consistent PSX Scooter + Police Car + Lit Cigarette!
			store_world.scooter_node.visible = true
			store_world.police_car_node.visible = true
			store_world.cigarette_clue_node.visible = true
			hud.set_clock("02:15 WIB  |  JAYA MART (CERAH)  |  BUKTI 4/4")
			hud.set_objective("Periksa parkiran depan & jalan raya — mobil patroli & motor PSX seragam!")
			hud.show_subtitle("Jalan raya seberang penuh rumah & lampu jalan. Motor hitam pelaku masih terparkir di kanan!", 9.0)
			player.set_spawn(Vector3(-4.5, 0.0, -6.6), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(1.5, 1.2, -16.5), 1.0, 100.0)
			_capture_timer = 0.3
			_capture_step = 4
		4:
			_save_shot("shot4_ep1_realworld_vehicles.png")
			# Shot 5: Episode 2 Kamar 304 Balcony overlooking Real PSX Neighborhood Courtyard (Houses, Car, Scooter, Trees)!
			_mount_episode2()
			kost_world.set_time_of_day("night")
			kost_world.set_balcony_door_open(true)
			kost_world.balcony_shadow_node.visible = true
			hud.show_title(false)
			hud.set_clock("23:28 WIB  |  KAMAR 304 (KEMARAU)  |  BUKTI 1/3")
			hud.set_objective("Tengok halaman bawah dari Balkon — ada sosok berdiri dekat gerbang!")
			hud.show_subtitle("Rumah tetangga gelap, cuma lampu teras & bulan purnama. Siapa di halaman bawah itu?!", 9.0)
			player.set_spawn(Vector3(0.0, 0.0, -3.55), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(-1.2, -1.6, -15.0), 1.0, 100.0)
			_capture_timer = 0.3
			_capture_step = 5
		5:
			_save_shot("shot5_ep2_balcony_neighborhood.png")
			# Shot 6: Episode 2 Room Desk (Thesis Laptop + Coffee Mug + Backpack) + Touch UI Zero Overlap!
			hud.touch_enabled = true
			hud.set_phone_unread(true, "Dina")
			hud._sync_hud_state()
			hud.set_clock("23:20 WIB  |  KAMAR 304 (KEMARAU)  |  BUKTI 0/3")
			hud.set_objective("Selesaikan Revisi Skripsi di Laptop [E].")
			hud.show_subtitle("Teh hangat, laptop skripsi & malam kemarau yang sunyi...", 9.0)
			player.set_spawn(Vector3(0.45, 0.0, -0.55), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(2.42, 0.96, -1.15), 1.0, 100.0)
			_capture_timer = 0.25
			_capture_step = 6
		6:
			_save_shot("shot6_ep2_laptop_touch_ui.png")
			# Shot 7: Episode 3 Dusk Forest — Menara Pantau 07 Fire Tower + Ranger 4x4 Pickup + New Ergonomic Large Circular Joystick!
			_mount_episode3()
			lookout_world.set_time_of_day("dusk")
			hud.show_title(false)
			hud.touch_enabled = true
			hud.set_phone_button_label("RADIO")
			hud.set_phone_unread(true, "VHF Ch.07 — Bima (Menara 08)")
			hud._sync_hud_state()
			hud.set_clock("17:15 WIB  |  MENARA 07  |  BUKTI 1/3")
			hud.set_objective("Babak 1: Naik tangga kayu Menara Pantau 07 & cek Radio VHF.")
			hud.show_subtitle("Senja di Cagar Hutan Gunung Rangga... Menara Pantau 07 berdiri di tengah pinus.", 9.0)
			player.set_spawn(Vector3(1.8, 0.0, 17.8), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(0.4, 4.4, 0.0), 1.0, 100.0)
			_capture_timer = 0.35
			_capture_step = 7
		7:
			_save_shot("shot7_ep3_lookout_tower_dusk.png")
			# Shot 8: Episode 3 Midnight Ritual from Menara 07 Cabin — Fire Finder, 35mm Camera, Deer Skull Altar & 4 Robed Cultists!
			lookout_world.set_time_of_day("ritual")
			lookout_world.ritual_group.visible = true
			lookout_world.skull_omen_group.visible = true
			hud.touch_enabled = false
			hud._sync_hud_state()
			hud.set_clock("01:20 WIB  |  MENARA 07  |  BUKTI 3/3")
			hud.set_objective("Babak 4: Lihat ke Jendela Utara Menara 07 & POTRET RITUAL [E]!")
			hud.show_subtitle("Empat sosok berjubah bertopeng tulang rusa mengelilingi altar api di Bukit Tua Utara!!", 9.0)
			player.set_camera_item_visible(true)
			player.set_spawn(Vector3(0.0, 6.0, -0.7), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(0.0, 1.3, -29.0), 1.0, 100.0)
			_capture_timer = 0.35
			_capture_step = 8
		8:
			_save_shot("shot8_ep3_ritual_cultists.png")
			# Shot 9: Episode 3 Close-Up of Abandoned Campfire + Deer Skull Omen & Cultist Ritual Altar!
			player.set_camera_item_visible(false)
			player.set_flashlight(true, 4.8)
			hud.set_clock("01:25 WIB  |  ALTAR BUKIT TUA  |  BUKTI 3/3")
			hud.set_objective("Jangan mendekat! Mereka menyadari kilat kameramu!")
			hud.show_subtitle("Empat pengikut berjubah menoleh serentak ke arah Menara Pantau 07...", 9.0)
			lookout_world.snap_cultists_toward_tower()
			player.set_spawn(Vector3(0.0, 0.0, -22.2), 0.0, 0.0)
			player.set_camera_cutscene_look(Vector3(0.0, 1.4, -29.6), 1.0, 100.0)
			_capture_timer = 0.35
			_capture_step = 9
		9:
			_save_shot("shot9_ep3_cultist_closeup.png")
			# Shot 10: Episode 3 Playable 4x4 Ranger Driving Cockpit on Dusk Pine/Broadleaf/Fern Forest Highway!
			lookout_world.set_time_of_day("dusk")
			lookout_world.ritual_group.visible = false
			if lookout_world.warung_truck_node != null:
				lookout_world.warung_truck_node.visible = false
			hud.touch_enabled = true
			hud._sync_hud_state()
			hud.set_driving_hud(true, 42.0, 18.0)
			hud.set_clock("17:04 WIB  |  JALUR HUTAN RANGGA  |  BUKTI 0/3")
			hud.set_objective("Prolog: Kemudikan Mobil 4x4 lurus menyusuri jalan hutan menuju Pos Gerbang Selatan!")
			hud.show_subtitle("Lampu depan menembus pepohonan rimbun dan pakis hutan... Pos Gerbang Selatan di depan.", 9.0)
			player.set_spawn(Vector3(0.0, 0.0, 47.0), 0.0, -0.02)
			player.set_driving_mode(true)
			_capture_timer = 0.35
			_capture_step = 10
		10:
			_save_shot("shot10_ep3_warung_driving.png")
			get_tree().quit(0)


func _save_shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://_preview_shots/" + name)
	img.save_png(path)
	print("Saved preview shot: " + path)
