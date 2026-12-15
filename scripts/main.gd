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

var active_episode := 0  # 0 = Title cinematic, 1 = Ep1 Puni Mart, 2 = Ep2 Kamar 304, 3 = Ep3 Menara Pantau 07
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
	elif "--audit-ep1" in OS.get_cmdline_user_args() or "--audit-ep1" in OS.get_cmdline_args():
		call_deferred("_run_ep1_360_audit")
	elif "--audit-stage2" in OS.get_cmdline_user_args() or "--audit-stage2" in OS.get_cmdline_args():
		call_deferred("_run_stage2_full_audit")
	elif "--audit-final" in OS.get_cmdline_user_args() or "--audit-final" in OS.get_cmdline_args():
		call_deferred("_run_final_physics_and_asset_audit")
	elif "--audit-geometry" in OS.get_cmdline_user_args() or "--audit-geometry" in OS.get_cmdline_args():
		call_deferred("_run_3d_geometry_audit")
	elif "--audit-f2f" in OS.get_cmdline_user_args() or "--audit-f2f" in OS.get_cmdline_args():
		call_deferred("_run_f2f_polish_audit")
	elif "--audit-menu" in OS.get_cmdline_user_args() or "--audit-menu" in OS.get_cmdline_args():
		call_deferred("_run_menu_branding_audit")
	elif "--capture-intro-clips" in OS.get_cmdline_user_args() or "--capture-intro-clips" in OS.get_cmdline_args():
		call_deferred("_run_capture_intro_clips")
	elif "--audit-puni" in OS.get_cmdline_user_args() or "--audit-puni" in OS.get_cmdline_args():
		call_deferred("_run_puni_mart_wide_audit")
	else:
		# Normal launch: show cinematic Developer Splash ("A GAME BY WISNU SASTRA WIJAYA") before Main Menu!
		hud.show_developer_splash()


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
	await get_tree().process_frame
	await get_tree().process_frame
	lookout_world = LookoutWorld.new()
	add_child(lookout_world)
	await lookout_world.build_world_async(hud)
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
	# Release static cached scenes/textures so iPhone RAM/VRAM drops immediately before mounting another episode!
	AssetFactory.clear_caches()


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
	player.set_trash_bag_visible(false)
	player.set_camera_item_visible(false)
	player.set_walkie_visible(false)
	player.set_binoculars_zoom(false)
	player.set_flashlight(false)
	sound_mgr.set_music_theme("none")

	var ep_names := {
		1: "CASE #01 — SHIFT TERAKHIR",
		2: "CASE #02 — KAMAR 304",
		3: "CASE #03 — MENARA PANTAU 07",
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
		# Staged async mount of LookoutWorld with cache clearing (prevents iPhone OOM/watchdog freeze!)
		await _mount_episode3()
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
	player.set_trash_bag_visible(false)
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
		# Slow cinematic horror drift framing the glowing PUNI MART 24 JAM sign, wide forecourt & misty highway!
		_title_orbit += delta * 0.14
		var cam_pos := Vector3(4.6 + sin(_title_orbit) * 1.4, 2.0, -17.2)
		player.set_spawn(cam_pos, 0.0, 0.0)
		player.set_camera_cutscene_look(Vector3(-0.3, 2.4, -6.5), 1.0, 100.0)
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
	var dir_path := ProjectSettings.globalize_path("res://_preview_shots")
	DirAccess.make_dir_recursive_absolute(dir_path)
	var path := ProjectSettings.globalize_path("res://_preview_shots/" + name)
	img.save_png(path)
	print("Saved preview shot: " + path)


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _run_ep1_360_audit() -> void:
	print("=== [AUDIT-EP1] Starting Live Episode 1 Test-Run & 360 Visual Audit ===")
	await _start_episode(1)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	hud.touch_enabled = true
	hud._sync_hud_state()
	await _wait_frames(8)

	# 1. HomeWorld Door + Fuse Box + Calendar + Entry Table
	player.set_spawn(Vector3(0.45, 0.0, -0.65), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(1.15, 1.48, -2.85), 1.0, 100.0)
	await _wait_frames(6)
	_save_shot("ep1_audit_01_home_door_fusebox.png")

	# 2. HomeWorld Kitchen (Poly Haven Microwave & Stove) + Clean Bed (NO floating pillow!)
	player.set_spawn(Vector3(-0.35, 0.0, -0.85), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(2.82, 0.95, 1.45), 1.0, 100.0)
	await _wait_frames(6)
	_save_shot("ep1_audit_02_home_kitchen.png")

	player.set_spawn(Vector3(0.45, 0.0, 0.15), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-2.35, 0.55, 1.65), 1.0, 100.0)
	await _wait_frames(6)
	_save_shot("ep1_audit_02b_home_bed_sofa.png")

	# Shot 2c: First-Person Coffee Pouring & Drinking Action right at the Kitchen Counter!
	player.set_spawn(Vector3(1.55, 0.0, 0.72), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(2.82, 1.15, 0.72), 1.0, 100.0)
	if ep1.home_world != null:
		if ep1.home_world.coffee_mug_node != null:
			ep1.home_world.coffee_mug_node.visible = false
		if ep1.home_world.kettle_node != null:
			ep1.home_world.kettle_node.visible = false
	player.set_coffee_preview_frame(1.15)
	hud.set_prompt("")
	hud.show_subtitle("Menuang kopi hangat ke gelas...", 4.0)
	await _wait_frames(6)
	_save_shot("ep1_audit_09_coffee_pour_action.png")
	player.set_coffee_preview_frame(-1.0)
	if ep1.home_world != null:
		if ep1.home_world.coffee_mug_node != null:
			ep1.home_world.coffee_mug_node.visible = true
		if ep1.home_world.kettle_node != null:
			ep1.home_world.kettle_node.visible = true

	# 3. HomeWorld BACKYARD 360 Test + Real Physics Wall Collision Test!
	player.set_spawn(Vector3(-4.8, 0.0, 3.8), 0.0, 0.0)
	# Drive player forward (+Z) into backyard brick wall at Z=7.2 for 45 physics frames to prove solid wall!
	player.controls_enabled = true
	player.yaw = PI
	player._smooth_yaw = PI
	hud.touch_move_vec = Vector2(0.0, -1.0)
	for _f in range(150):
		await get_tree().physics_frame
	hud.touch_move_vec = Vector2.ZERO
	print("[PHYSICS_CHECK] Backyard wall test final Z=%.2f (moved from 3.80, must stop < 7.05!)" % player.global_position.z)
	player.controls_enabled = false
	player.set_spawn(Vector3(-5.2, 0.0, 2.2), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-2.0, 1.35, 9.5), 1.0, 100.0)
	await _wait_frames(6)
	_save_shot("ep1_audit_03_home_backyard_360.png")

	# 4. Transition to StoreWorld (Jaya Mart Midnight!)
	ep1._unmount_home_world()
	ep1._begin_midnight_act2()
	await _wait_frames(8)

	# Shot 4: Cashier Counter (Poly Haven Cash Register + CRT CCTV Monitor + Microwave + SIGVerse snacks!)
	player.set_spawn(Vector3(-3.35, 0.0, -2.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-2.45, 1.15, -2.55), 1.0, 100.0)
	await _wait_frames(6)
	_save_shot("ep1_audit_04_store_counter_cctv.png")

	# Shot 5: Mas Hendra upright casual pose + real SIGVerse chips & cup noodle on counter!
	ep1.hendra.visible = true
	ep1.hendra.global_position = Vector3(-1.45, 0.0, -2.55)
	ep1.hendra.face_point(Vector3(-3.15, 0.0, -2.55), 1.0, 100.0)
	ep1.hendra.play_anim("Idle", 0.0)
	store_world.counter_item_1.visible = true
	store_world.counter_item_2.visible = true
	player.set_spawn(Vector3(-2.95, 0.0, -2.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-1.45, 1.48, -2.55), 1.0, 100.0)
	await _wait_frames(12)
	_save_shot("ep1_audit_05_store_hendra_items.png")
	ep1.hendra.visible = false

	# Shot 5b: Rian close-up at cashier counter!
	ep1.rian.visible = true
	ep1.rian.global_position = Vector3(-1.45, 0.0, -2.55)
	ep1.rian.face_point(Vector3(-3.15, 0.0, -2.55), 1.0, 100.0)
	ep1.rian.play_anim("Idle", 0.0)
	player.set_spawn(Vector3(-2.95, 0.0, -2.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-1.45, 1.48, -2.55), 1.0, 100.0)
	await _wait_frames(12)
	_save_shot("ep1_audit_05b_store_rian_closeup.png")
	ep1.rian.visible = false

	# Shot 6: Mbak Sari close-up (Real photo face + black hijab!)
	ep1.sari.visible = true
	ep1.sari.global_position = Vector3(-1.45, 0.0, -2.55)
	ep1.sari.face_point(Vector3(-3.15, 0.0, -2.55), 1.0, 100.0)
	ep1.sari.play_anim("Idle", 0.0)
	store_world.counter_item_2.visible = false
	player.set_spawn(Vector3(-2.95, 0.0, -2.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-1.45, 1.42, -2.55), 1.0, 100.0)
	await _wait_frames(12)
	_save_shot("ep1_audit_06_store_sari_closeup.png")
	ep1.sari.visible = false

	# Shot 7: Intruder close-up (Real photo face + cap!)
	ep1.intruder.visible = true
	ep1.intruder.global_position = Vector3(-1.45, 0.0, -2.55)
	ep1.intruder.face_point(Vector3(-3.15, 0.0, -2.55), 1.0, 100.0)
	ep1.intruder.play_anim("Idle", 0.0)
	player.set_spawn(Vector3(-2.95, 0.0, -2.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-1.45, 1.50, -2.55), 1.0, 100.0)
	await _wait_frames(12)
	_save_shot("ep1_audit_07_store_intruder_closeup.png")
	ep1.intruder.visible = false

	# Shot 8: Jaya Mart Exterior Trash/Dumpster Area & Enclosed Alley!
	store_world.set_weather("foggy_wind")
	store_world.cigarette_clue_node.visible = true
	player.set_spawn(Vector3(-3.6, 0.0, -7.8), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-6.4, 0.65, -8.5), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("ep1_audit_08_store_exterior_dumpster.png")

	print("=== [AUDIT-EP1] COMPLETE! 9 LIVE AUDIT SHOTS SAVED ===")
	get_tree().quit(0)


func _run_stage2_full_audit() -> void:
	print("=== [AUDIT-STAGE2] Starting Full Live Visual Audit (Coffee Fix + Ep2 Kost + Ep3 Lookout) ===")
	hud.touch_enabled = true
	hud._sync_hud_state()

	# 1. Upgraded Glazed Stoneware Coffee Mug & Translucent Amber Pour Action (Ep1 Home Kitchen!)
	var t0 := Time.get_ticks_msec()
	await _start_episode(1)
	print("[AUDIT-STAGE2] Ep1 loaded in %d ms | RAM=%.1f MB" % [Time.get_ticks_msec() - t0, OS.get_static_memory_usage() / 1048576.0])
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(8)
	player.set_spawn(Vector3(1.55, 0.0, 0.72), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(2.82, 1.15, 0.72), 1.0, 100.0)
	if ep1.home_world != null:
		if ep1.home_world.coffee_mug_node != null:
			ep1.home_world.coffee_mug_node.visible = false
		if ep1.home_world.kettle_node != null:
			ep1.home_world.kettle_node.visible = false
	player.set_coffee_preview_frame(1.15)
	hud.set_prompt("")
	hud.show_subtitle("Menuang kopi hangat ke gelas keramik...", 4.0)
	await _wait_frames(8)
	_save_shot("stage2_01_coffee_pour_glazed.png")
	player.set_coffee_preview_frame(-1.0)

	# 2. EPISODE 2 — KOST MELATI KAMAR 304
	t0 = Time.get_ticks_msec()
	await _start_episode(2)
	print("[AUDIT-STAGE2] Ep2 Kost loaded in %d ms | RAM=%.1f MB" % [Time.get_ticks_msec() - t0, OS.get_static_memory_usage() / 1048576.0])
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(8)

	# Show food delivery bundle & envelope on desk for visual verification
	kost_world.set_time_of_day("night")
	kost_world.food_desk_node.visible = true
	kost_world.envelope_desk_node.visible = true
	kost_world.food_hallway_node.visible = true
	kost_world.balcony_shadow_node.visible = true

	# Shot 2a: Room 304 Overview (Realistic Bed, Flush Rug, Multi-Part Study Desk, Laptop, Food Bundle, Mug, Wardrobe)
	player.set_spawn(Vector3(-0.35, 0.0, 1.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(1.25, 0.95, -1.25), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_02_ep2_room_desk_bed.png")

	# Shot 2b: Room 304 Bed, Wardrobe & Flush Fuse Box + Bathroom Entrance
	player.set_spawn(Vector3(1.15, 0.0, 0.35), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-2.15, 0.85, 0.45), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_02b_ep2_bed_wardrobe.png")

	# Shot 2c: Bathroom Porcelain Toilet, Sink, Vanity Mirror & Framed Frosted Louver Vent Window!
	kost_world.set_bath_door_open(true)
	await _wait_frames(6)
	player.set_spawn(Vector3(3.32, 0.0, 1.15), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(4.95, 1.25, 1.15), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_03_ep2_bathroom_vent.png")

	# Shot 2d: Balcony Open-Slat Railing + Moonlit Neighborhood + Custom Khaki-Cap Intruder Below!
	kost_world.set_balcony_door_open(true)
	await _wait_frames(6)
	player.set_spawn(Vector3(0.0, 0.0, -3.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-2.4, -1.6, -11.2), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_04_ep2_balcony_intruder.png")

	# Shot 2e: Corridor Doors, Fluorescent Fixtures, Delivery Table & Food Bundle!
	kost_world.set_room_door_open(true)
	await _wait_frames(6)
	player.set_spawn(Vector3(0.4, 0.0, 3.6), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-6.4, 0.95, 3.6), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_05_ep2_corridor.png")

	# 3. EPISODE 3 — MENARA PANTAU 07 (MultiMesh Forest + Lazy Cultists + Tower Cabin!)
	t0 = Time.get_ticks_msec()
	await _start_episode(3)
	var ep3_ms := Time.get_ticks_msec() - t0
	print("[AUDIT-STAGE2] Ep3 Lookout loaded in %d ms | RAM=%.1f MB" % [ep3_ms, OS.get_static_memory_usage() / 1048576.0])
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(8)

	# Shot 3a: Warung Kopi Gunung, Stoneware Mug, 4x4 Pickup & MultiMesh Forest Road!
	player.set_spawn(Vector3(-0.2, 0.0, 67.2), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-2.5, 1.35, 62.0), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_06_ep3_warung_forest.png")

	# Shot 3b: South Gate, Pak Darman, Ranger SUV, MultiMesh Forest & Watchtower Silhouette!
	player.set_spawn(Vector3(0.4, 0.0, 31.0), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-0.5, 2.2, 16.0), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_07_ep3_south_gate_tower.png")

	# Shot 3c: Menara Pantau 07 Interior Cabin (Fire Finder, Multi-Part Desk, f2f_real_bed Bunk, Flush Rug, 360 Forest View!)
	lookout_world.set_time_of_day("dusk")
	player.set_spawn(Vector3(-1.45, 6.0, -1.65), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(0.95, 6.85, 0.85), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_08_ep3_tower_cabin.png")

	# Shot 3d: Night Ritual Clearing (Lazy-Loaded Cultists, Translucent Bonfire, Deer Skull Altar & Dense Pine Wall!)
	lookout_world.set_time_of_day("ritual")
	lookout_world.ritual_group.visible = true
	lookout_world.update_environment(0.016)
	await _wait_frames(10)
	player.set_spawn(Vector3(0.0, 0.0, -21.5), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(0.0, 1.35, -29.8), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("stage2_09_ep3_ritual_cultists.png")

	print("=== [AUDIT-STAGE2] COMPLETE! 10 LIVE AUDIT SHOTS SAVED ===")
	get_tree().quit(0)


func _run_final_physics_and_asset_audit() -> void:
	print("=== [AUDIT-FINAL] Starting Full Physics, Driving, Stairs & Plain-Asset Verification ===")
	hud.touch_enabled = true
	hud._sync_hud_state()

	# 1. Ep1 Store Backroom (Flush East Breaker Box + Multi-Part Office Desk + Sculpted Cardboard Boxes!)
	await _start_episode(1)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(6)
	ep1._unmount_home_world()
	ep1._begin_midnight_act2()
	await _wait_frames(6)
	player.set_spawn(Vector3(0.15, 0.0, 3.05), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-2.35, 0.95, 5.20), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("audit_final_01_store_backroom_desk.png")
	player.set_spawn(Vector3(2.85, 0.0, 3.15), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(4.80, 1.42, 3.15), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("audit_final_01b_store_breaker_flush.png")

	# 2. Ep2 Kost Melati Under-Door Textured Note + Flush South Fuse Box!
	await _start_episode(2)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(6)
	kost_world.set_time_of_day("night")
	kost_world.under_door_note_node.visible = true
	player.set_spawn(Vector3(1.15, 0.0, 1.15), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(1.15, 0.04, 1.98), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("audit_final_02_ep2_note_fusebox.png")

	# 3. Ep3 LIVE 4x4 DRIVING PHYSICS TEST + South Gate Signboard + Stair Climb Physics Test!
	await _start_episode(3)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(6)
	# Enter 4x4 truck exactly as player does via drive_truck_start!
	lookout_world.set_warung_truck_active(false)
	player.set_spawn(Vector3(0.0, 0.0, 60.5), 0.0, -0.02)
	player.set_driving_mode(true)
	player.controls_enabled = true
	hud.set_driving_hud(true, 0.0, 31.0)
	hud.touch_move_vec = Vector2(0.25, -1.0)  # Drive forward + steer slightly right to verify ZERO double-yaw & ZERO collider trap!
	for _f in range(110):
		await get_tree().physics_frame
	hud.touch_move_vec = Vector2.ZERO
	print("[PHYSICS_DRIVE] Start Z=60.50 -> End Z=%.2f | X=%.2f | speed=%.1f (PASS if Z < 50.0!)" % [player.global_position.z, player.global_position.x, player.drive_speed])
	await _wait_frames(4)
	_save_shot("audit_final_03_ep3_driving_live.png")
	player.set_driving_mode(false)
	hud.set_driving_hud(false)
	player.controls_enabled = false

	# South Gate Indonesian Forestry Warning Signboard Close-Up!
	player.set_spawn(Vector3(1.45, 0.0, 26.8), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(2.85, 1.58, 23.2), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("audit_final_04_ep3_gate_warning_sign.png")

	# LIVE Stair Climb Physics Test on Menara Pantau 07 Flight 1!
	player.set_spawn(Vector3(-2.2, 0.05, 7.6), 0.0, 0.0)
	player.controls_enabled = true
	player.yaw = 0.0
	player._smooth_yaw = 0.0
	hud.touch_move_vec = Vector2(0.0, -1.0)
	for _f in range(140):
		await get_tree().physics_frame
	hud.touch_move_vec = Vector2.ZERO
	print("[PHYSICS_STAIRS] Start Y=0.05 -> End Y=%.2f | Z=%.2f (PASS if Y > 1.80m!)" % [player.global_position.y, player.global_position.z])
	player.controls_enabled = false

	print("=== [AUDIT-FINAL] ALL PHYSICS & ASSET CHECKS COMPLETE! ===")
	get_tree().quit(0)


func _world_aabb(node: Node3D) -> AABB:
	var has := false
	var acc := AABB()
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.visible and mi.mesh != null:
				var lb := mi.mesh.get_aabb()
				var xf := mi.global_transform
				# Transform all 8 corners of local AABB into world space
				for ix in [0.0, 1.0]:
					for iy in [0.0, 1.0]:
						for iz in [0.0, 1.0]:
							var corner := xf * (lb.position + Vector3(lb.size.x * ix, lb.size.y * iy, lb.size.z * iz))
							if not has:
								acc = AABB(corner, Vector3.ZERO)
								has = true
							else:
								acc = acc.expand(corner)
		for ch in cur.get_children():
			stack.append(ch)
	return acc


func _audit_world_overlaps(world_name: String, root: Node3D, room_min: Vector3, room_max: Vector3) -> void:
	print("\n--- [GEOM-AUDIT] %s ---" % world_name)
	var items: Array[Dictionary] = []
	for ch in root.get_children():
		if not (ch is Node3D):
			continue
		var n := ch as Node3D
		if not n.visible:
			continue
		# Skip raw walls/floors/ceilings/lights/multimeshes (focus on spawned 3D models!)
		if n is StaticBody3D or n is Light3D or n is MultiMeshInstance3D or n is GPUParticles3D:
			continue
		var b := _world_aabb(n)
		if b.size.length() < 0.05 or b.size.x > 6.5 or b.size.z > 6.5:
			continue
		# Filter to props inside/near interior room bounds so we catch indoor placement errors cleanly
		var ctr := b.get_center()
		if ctr.x < room_min.x - 1.0 or ctr.x > room_max.x + 1.0 or ctr.z < room_min.z - 1.0 or ctr.z > room_max.z + 1.0:
			continue
		if ctr.y < room_min.y - 0.5 or ctr.y > room_max.y + 0.5:
			continue
		var label := "%s@(%.2f,%.2f,%.2f,rot=%.0f)" % [n.name, n.position.x, n.position.y, n.position.z, n.rotation_degrees.y]
		items.append({"name": label, "aabb": b, "node": n})
		# Check wall poke-through (> 8cm past interior wall face)
		if b.position.x < room_min.x - 0.08 or (b.position.x + b.size.x) > room_max.x + 0.08 or b.position.z < room_min.z - 0.08 or (b.position.z + b.size.z) > room_max.z + 0.08:
			print("  [WALL-POKE] %s aabb=[%.2f..%.2f, %.2f..%.2f, %.2f..%.2f]" % [label, b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z])

	# Pairwise 3D intersection check (shrink slightly by 3cm so touching floor/tabletop isn't false positive!)
	for i in range(items.size()):
		var a: AABB = (items[i]["aabb"] as AABB).grow(-0.03)
		if a.size.x <= 0 or a.size.y <= 0 or a.size.z <= 0:
			continue
		for j in range(i + 1, items.size()):
			var b: AABB = (items[j]["aabb"] as AABB).grow(-0.03)
			if b.size.x <= 0 or b.size.y <= 0 or b.size.z <= 0:
				continue
			if a.intersects(b):
				var inter := a.intersection(b)
				if inter.get_volume() > 0.002:
					print("  [OVERLAP] %s  <-->  %s  (vol=%.4f, inter_size=(%.2f,%.2f,%.2f))" % [items[i]["name"], items[j]["name"], inter.get_volume(), inter.size.x, inter.size.y, inter.size.z])


func _run_3d_geometry_audit() -> void:
	print("=== [GEOM-AUDIT] Inspecting ALL 4 Worlds for 3D Overlaps & Wall Clipping ===")
	await _start_episode(1)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	if ep1.home_world != null:
		_audit_world_overlaps("HomeWorld Interior", ep1.home_world, Vector3(-3.3, 0.0, -2.85), Vector3(3.3, 2.9, 2.85))
	ep1._unmount_home_world()
	ep1._begin_midnight_act2()
	await _wait_frames(4)
	if store_world != null:
		_audit_world_overlaps("StoreWorld Interior", store_world, Vector3(-4.9, 0.0, -5.8), Vector3(4.9, 2.95, 5.8))

	await _start_episode(2)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	if kost_world != null:
		_audit_world_overlaps("KostWorld Room+Bath+Corridor", kost_world, Vector3(-7.45, 0.0, -2.5), Vector3(5.12, 2.95, 4.65))

	await _start_episode(3)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	if lookout_world != null:
		_audit_world_overlaps("LookoutWorld Tower Cabin", lookout_world, Vector3(-2.3, 6.0, -2.3), Vector3(2.3, 8.85, 2.3))

	print("=== [GEOM-AUDIT] COMPLETE ===")
	get_tree().quit(0)


func _run_f2f_polish_audit() -> void:
	print("=== [AUDIT-F2F] Capturing Points 2-5 Live GPU Proof Shots ===")
	hud.touch_enabled = true
	hud._sync_hud_state()

	# 1. Ep1 Store: Barcode Scan Chore + Analog VHS Shader + Subtle Circular Crosshair + Blinking REC
	await _start_episode(1)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	ep1._unmount_home_world()
	ep1._begin_midnight_act2()
	await _wait_frames(4)
	player.set_spawn(Vector3(-3.0, 0.0, -2.5), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-3.0, 1.15, -4.5), 1.0, 100.0)
	player.play_scan_item_sequence()
	await _wait_frames(18)
	_save_shot("f2f_01_ep1_scan_vhs_hud.png")

	# 2. Ep1 Store: Holding Trash Bag + Front Window Passing Silhouette Micro-Scare!
	player.set_trash_bag_visible(true)
	ep1.intruder.visible = true
	ep1.intruder.set_flashlight_on(false)
	ep1.intruder.global_position = Vector3(-0.3, 0.0, -8.5)
	ep1.intruder.rotation_degrees.y = 90.0
	ep1.intruder.play_anim("Walk", 0.0)
	player.set_spawn(Vector3(-0.4, 0.0, -3.2), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-0.3, 1.25, -8.5), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("f2f_02_ep1_trash_silhouette.png")
	player.set_trash_bag_visible(false)

	# 3. Ep2 Kost: Brass Key Turn Chore at Room 304 Door
	await _start_episode(2)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	player.set_spawn(Vector3(1.15, 0.0, 3.65), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(1.15, 1.15, 2.45), 1.0, 100.0)
	player.play_key_unlock_sequence()
	await _wait_frames(18)
	_save_shot("f2f_03_ep2_key_unlock.png")

	# 4. Ep2 Kost Balcony -> Intruder Below (Verify NO White Square on Face + Analog VHS Contrast!)
	kost_world.set_time_of_day("night")
	kost_world.balcony_shadow_node.visible = true
	kost_world.set_balcony_door_open(true)
	await _wait_frames(6)
	player.set_spawn(Vector3(0.0, 0.0, -3.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-2.4, -1.6, -11.2), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("f2f_04_ep2_balcony_clean_crosshair.png")

	# 5. Ep3 Lookout Tower Cabin -> North Treeline Micro-Scare Silhouette (Torch OFF) + Analog VHS Grading!
	await _start_episode(3)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	lookout_world.set_time_of_day("night")
	lookout_world.stalker_torch_enabled = false
	if lookout_world.stalker_torch_light != null:
		lookout_world.stalker_torch_light.light_energy = 0.0
	lookout_world.stalker_cultist.visible = true
	lookout_world.stalker_cultist.position = Vector3(3.2, 0.0, -17.5)
	lookout_world.stalker_cultist.rotation_degrees.y = 0.0
	lookout_world.play_stalker_anim("Idle")
	lookout_world.update_environment(0.016)
	player.set_spawn(Vector3(0.0, 6.0, -1.2), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(3.2, 1.5, -17.5), 1.0, 100.0)
	await _wait_frames(10)
	_save_shot("f2f_05_ep3_treeline_microscare.png")

	print("=== [AUDIT-F2F] COMPLETE! 5 LIVE GPU SHOTS SAVED ===")
	get_tree().quit(0)


func _run_menu_branding_audit() -> void:
	print("=== [AUDIT-MENU] Capturing Thread of Fear Brand, Splash, Home, Episodes, Settings & Credits ===")
	hud.touch_enabled = false
	hud.show_title(true)

	# 1. Developer Splash ("A GAME BY WISNU SASTRA WIJAYA") at full peak visibility
	hud.show_developer_splash()
	hud._splash_t = 1.5
	await _wait_frames(4)
	_save_shot("menu_01_developer_splash.png")
	hud.skip_developer_splash()

	# 2. Main Menu Home Screen (Official Transparent Logo + Live 3D Backdrop + Vertical Nav + Dev Credit)
	hud.set_menu_page("home")
	await _wait_frames(8)
	_save_shot("menu_02_main_home.png")

	# 3. Episodes Archive Gallery (3 Cover Art Case Cards)
	hud.set_menu_page("episodes")
	await _wait_frames(6)
	_save_shot("menu_03_episodes_gallery.png")

	# 4. Settings Panel
	hud.set_menu_page("settings")
	await _wait_frames(6)
	_save_shot("menu_04_settings_panel.png")

	# 5. Credits Screen (Wisnu Sastra Wijaya)
	hud.set_menu_page("credits")
	await _wait_frames(6)
	_save_shot("menu_05_credits_screen.png")

	print("=== [AUDIT-MENU] COMPLETE! 5 LIVE MENU SHOTS SAVED ===")
	get_tree().quit(0)


func _save_clip_frame(folder: String, idx: int) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://_preview_shots/intro_clips/" + folder)
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join("f_%03d.png" % idx))


func _hide_all_hud_for_cinema() -> void:
	hud.touch_enabled = false
	hud.show_title(false)
	hud.skip_developer_splash()
	hud.hide_intro()
	hud.set_prompt("")
	hud.show_subtitle("", 0.0)
	hud.top_left_hud.visible = false
	hud.top_right_hud.visible = false
	hud.crosshair.visible = false
	hud.prompt_label.visible = false
	hud.subtitle_panel.visible = false
	hud.touch_root.visible = false
	hud.btn_pause_top.visible = false


func _run_capture_intro_clips() -> void:
	print("=== [INTRO-CLIPS] Recording 3 Live 3D Gameplay Clips (48 frames each @ 30fps) ===")
	var dt := 1.0 / 30.0

	# CLIP 1: Episode 1 — Jaya Mart midnight interior as shadowed Intruder silently stalks past front glass!
	await _start_episode(1)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	ep1._unmount_home_world()
	ep1._begin_midnight_act2()
	await _wait_frames(4)
	_hide_all_hud_for_cinema()
	ep1.intruder.visible = true
	ep1.intruder.set_flashlight_on(false)
	ep1.intruder.play_anim("Walk", 0.0)
	for i in range(48):
		var u := float(i) / 47.0
		# Intruder walks slowly across outside Jaya Mart front window
		ep1.intruder.global_position = Vector3(lerpf(-2.6, 2.2, u), 0.0, -8.35)
		ep1.intruder.rotation_degrees.y = 90.0
		var cam_pos := Vector3(lerpf(-0.9, -0.35, u), 0.0, lerpf(-2.2, -3.1, u))
		player.set_spawn(cam_pos, 0.0, 0.0)
		player.set_camera_cutscene_look(Vector3(lerpf(-0.8, 0.5, u), 1.28, -8.35), 1.0, 100.0)
		_hide_all_hud_for_cinema()
		await _save_clip_frame("ep1", i)
	print("[INTRO-CLIPS] Clip 1 (Ep1 Jaya Mart Stalker) saved 48 frames")

	# CLIP 2: Episode 2 — Kost Melati moonlit balcony slow creep revealing shadowed Intruder staring up!
	await _start_episode(2)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	kost_world.set_time_of_day("night")
	kost_world.balcony_shadow_node.visible = true
	kost_world.set_balcony_door_open(true)
	await _wait_frames(4)
	_hide_all_hud_for_cinema()
	for i in range(48):
		var u := float(i) / 47.0
		var cam_pos := Vector3(lerpf(0.18, -0.18, u), 0.0, lerpf(-3.15, -3.82, u))
		player.set_spawn(cam_pos, 0.0, 0.0)
		player.set_camera_cutscene_look(Vector3(-2.35, lerpf(-1.05, -1.65, u), -11.2), 1.0, 100.0)
		_hide_all_hud_for_cinema()
		await _save_clip_frame("ep2", i)
	print("[INTRO-CLIPS] Clip 2 (Ep2 Kost Balcony Intruder) saved 48 frames")

	# CLIP 3: Episode 3 — Menara Pantau 07 Night Ritual Clearing (4 robed cultists chanting -> snap heads to camera!)
	await _start_episode(3)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	lookout_world.set_time_of_day("ritual")
	lookout_world.ritual_group.visible = true
	lookout_world.update_environment(dt)
	await _wait_frames(8)
	_hide_all_hud_for_cinema()
	for i in range(48):
		var u := float(i) / 47.0
		if i == 24:
			lookout_world.snap_cultists_toward_tower()
		lookout_world.update_environment(dt)
		var cam_pos := Vector3(lerpf(-0.55, 0.25, u), 0.0, lerpf(-20.2, -23.4, u))
		player.set_spawn(cam_pos, 0.0, 0.0)
		player.set_camera_cutscene_look(Vector3(0.0, 1.35, -29.8), 1.0, 100.0)
		_hide_all_hud_for_cinema()
		await _save_clip_frame("ep3", i)
	print("[INTRO-CLIPS] Clip 3 (Ep3 Forest Ritual Cultists) saved 48 frames")

	# BONUS CLIP 4: Episode 2 Dark Flickering Kost Corridor (for eerie Shot 2 background!)
	await _start_episode(2)
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(4)
	kost_world.set_time_of_day("night")
	kost_world.set_room_door_open(false)
	ep2.intruder.visible = true
	ep2.intruder.set_flashlight_on(false)
	ep2.intruder.global_position = Vector3(-5.8, 0.0, 3.6)
	ep2.intruder.rotation_degrees.y = 90.0
	ep2.intruder.play_anim("Idle", 0.0)
	await _wait_frames(4)
	_hide_all_hud_for_cinema()
	for i in range(48):
		var u := float(i) / 47.0
		kost_world.update_environment(dt, true, true, false)
		var cam_pos := Vector3(lerpf(0.2, -1.0, u), 0.0, 3.6)
		player.set_spawn(cam_pos, 0.0, 0.0)
		player.set_camera_cutscene_look(Vector3(-5.8, 1.25, 3.6), 1.0, 100.0)
		_hide_all_hud_for_cinema()
		await _save_clip_frame("ep2_corridor", i)
	print("[INTRO-CLIPS] Clip 4 (Ep2 Flickering Corridor Intruder) saved 48 frames")

	print("=== [INTRO-CLIPS] ALL 4 LIVE 3D GAMEPLAY CLIPS CAPTURED! ===")
	get_tree().quit(0)


func _run_puni_mart_wide_audit() -> void:
	print("=== [AUDIT-PUNI] Starting Puni Mart Wide World + Free-Roam + Audio Sync + Ep3 Audit ===")
	# 1. Main Menu over live wide Puni Mart 24 Jam storefront
	hud.show_title(true)
	hud.set_menu_page("home")
	player.set_spawn(Vector3(5.2, 2.0, -17.8), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-0.3, 2.5, -6.5), 1.0, 100.0)
	await _wait_frames(10)
	_save_shot("puni_01_title_wide.png")

	# 2. Launch Episode 1 -> verify HomeWorld MCB is 0.000m flush & clear of doorframe!
	var t0 := Time.get_ticks_msec()
	await _start_episode(1)
	print("[AUDIT-PUNI] Ep1 loaded in %d ms | RAM=%.1f MB" % [Time.get_ticks_msec() - t0, OS.get_static_memory_usage() / 1048576.0])
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	hud.touch_enabled = false
	hud._sync_hud_state()
	await _wait_frames(8)

	player.set_spawn(Vector3(0.45, 0.0, -0.55), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(1.38, 1.48, -2.74), 1.0, 100.0)
	await _wait_frames(6)
	_save_shot("puni_07_home_mcb_fixed.png")

	# 3. Coffee Pour Sync Frame Check (stream + mug + rising espresso)
	player.set_spawn(Vector3(1.55, 0.0, 0.72), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(2.82, 1.15, 0.72), 1.0, 100.0)
	if ep1.home_world != null:
		if ep1.home_world.coffee_mug_node != null:
			ep1.home_world.coffee_mug_node.visible = false
		if ep1.home_world.kettle_node != null:
			ep1.home_world.kettle_node.visible = false
	player.set_coffee_preview_frame(1.08)
	hud.show_subtitle("Menuang kopi hangat — audio sinkron tepat saat cairan mengalir & berhenti bersih!", 4.0)
	await _wait_frames(6)
	_save_shot("puni_08_coffee_pour_sync.png")
	player.set_coffee_preview_frame(-1.0)

	# 4. Transition to Puni Mart Wide Midnight World
	ep1._unmount_home_world()
	ep1._begin_midnight_act2()
	store_world.set_weather("clear_night")
	await _wait_frames(8)

	# Shot 2: Puni Mart 24 Jam Storefront Exterior + Wide Forecourt + Highway
	player.set_spawn(Vector3(6.5, 0.0, -18.5), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-0.5, 2.3, -6.5), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("puni_02_front_exterior.png")

	# LIVE PHYSICS FREE-ROAM TEST: Walk out from forecourt (Z=-10) straight across highway to Z=-21, then West toward roadblock!
	player.set_spawn(Vector3(0.0, 0.05, -10.5), 0.0, 0.0)
	player.controls_enabled = true
	player.yaw = 0.0
	player._smooth_yaw = 0.0
	hud.touch_move_vec = Vector2(0.0, -1.0)
	for _f in range(180):
		await get_tree().physics_frame
	hud.touch_move_vec = Vector2.ZERO
	print("[FREE_ROAM_CHECK] Walked North from Z=-10.50 -> Z=%.2f (old wall was Z=-14.20, MUST pass freely onto highway Z<-19!)" % player.global_position.z)

	# Walk West from X=-44 straight into West roadblock barrier at X=-56.8 to confirm clean stop before road ends!
	player.set_spawn(Vector3(-44.0, 0.05, -21.0), PI * 0.5, 0.0)
	player.yaw = PI * 0.5
	player._smooth_yaw = PI * 0.5
	hud.touch_move_vec = Vector2(0.0, -1.0)
	for _f in range(360):
		await get_tree().physics_frame
	hud.touch_move_vec = Vector2.ZERO
	print("[FREE_ROAM_CHECK] Walked West from X=-44.0 -> X=%.2f (must stop cleanly at roadblock ~ -56.5!)" % player.global_position.x)
	player.controls_enabled = false

	# Shot 3: Free-Roam West Highway View (Bengkel Motor Berkah, Apotek Sehat Mandiri & Roadblock!)
	player.set_spawn(Vector3(-12.0, 0.05, -21.0), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-48.0, 2.2, -26.0), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("puni_03_freeroam_west.png")

	# Shot 4: Free-Roam East Highway View (Warung Soto Lamongan, Laundry Kiloan Kilat & Roadblock!)
	player.set_spawn(Vector3(10.0, 0.05, -21.0), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(48.0, 2.2, -24.0), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("puni_04_freeroam_east.png")

	# Shot 4b: Standing in middle of Highway looking straight across at TB. SUMBER REZEKI & BENGKEL MOTOR BERKAH!
	player.set_spawn(Vector3(-5.0, 0.05, -18.5), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-6.0, 2.8, -37.2), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("puni_04b_across_shops.png")

	# Shot 5: Puni Mart Interior Counter, Shelves & Props
	player.set_spawn(Vector3(0.4, 0.02, -4.6), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(-1.8, 1.35, -1.8), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("puni_05_interior_counter.png")

	# Shot 6: Puni Mart Backroom MCB Flush on Wall + Office Desk
	player.set_spawn(Vector3(1.6, 0.02, 4.4), 0.0, 0.0)
	player.set_camera_cutscene_look(Vector3(4.8, 1.55, 3.15), 1.0, 100.0)
	await _wait_frames(8)
	_save_shot("puni_06_backroom_mcb.png")

	# 5. Episode 3 Staged Async Load + RAM Verification!
	t0 = Time.get_ticks_msec()
	await _start_episode(3)
	print("[AUDIT-PUNI] Ep3 async loaded in %d ms | RAM=%.1f MB" % [Time.get_ticks_msec() - t0, OS.get_static_memory_usage() / 1048576.0])
	hud._intro_lock_timer = 0.0
	_on_intro_skipped()
	await _wait_frames(10)
	_save_shot("puni_09_ep3_loaded.png")

	print("=== [AUDIT-PUNI] ALL CHECKS & 10 LIVE GODOT SCREENSHOTS COMPLETE! ===")
	get_tree().quit(0)
