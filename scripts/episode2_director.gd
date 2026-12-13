class_name Episode2Director
extends Node

const INTRO_TEXT := (
	"Nama saya Nadia. Waktu kejadian ini, umur saya 22 tahun.\n"
	+ "Itu malam akhir pekan panjang di awal tahun 2024. Hampir semua anak kost lantai 2 pulang kampung.\n\n"
	+ "Saya kira gerbang bawah sudah digembok rapat seperti biasa...\n"
	+ "Sampai terdengar tiga ketukan pelan di depan pintu Kamar 304."
)

var world: KostWorld
var player: PlayerController
var hud: HudManager
var sound: SoundManager

var intruder: NpcActor

var state := "IDLE"
var power_on := true
var flicker_active := false
var rescue_active := false
var room_door_open := false
var bath_door_open := false
var room_door_locked := false
var holding_food := false
var peephole_seen := 0

var interactables: Array[Dictionary] = []
var focused_interactable: Dictionary = {}

var _intro_chars := 0.0
var _intro_blip_acc := 0.0
var _sim_minutes := 23 * 60 + 40
var _sim_sec := 0.0

var messages: Array[Dictionary] = []
var active_replies: Array[String] = []
var unread_chat := false
var _reply_ctx := ""

var _stage_timer := 0.0
var _act3_elapsed := 0.0
var _patrol_idx := 0
var _patrol_pause := 0.0
var _breath_stamina := 1.0
var _unheld_danger := 0.0
var _jumpscare_timer := 0.0
var _caught_reason := ""

const PATROL_POINTS := [
	{"pos": Vector3(1.15, 0.0, 2.0), "pause": 1.6, "look": Vector3(0.0, 1.0, 0.0)},
	{"pos": Vector3(1.2, 0.0, -0.8), "pause": 2.1, "look": Vector3(2.4, 1.0, -1.1)},
	{"pos": Vector3(-0.4, 0.0, -1.2), "pause": 3.0, "look": Vector3(-2.3, 0.5, -1.25)},
	{"pos": Vector3(-0.5, 0.0, 1.45), "pause": 3.2, "look": Vector3(-2.4, 1.1, 1.48)},
	{"pos": Vector3(2.5, 0.0, 1.15), "pause": 2.4, "look": Vector3(4.3, 0.9, 1.8)},
]


func setup(p_world: KostWorld, p_player: PlayerController, p_hud: HudManager, p_sound: SoundManager) -> void:
	world = p_world
	player = p_player
	hud = p_hud
	sound = p_sound

	intruder = NpcActor.new()
	intruder.setup("intruder.glb", "face_intruder", "raincoat_dark", true, true)
	intruder.visible = false
	world.add_child(intruder)

	_register_interactables()


func _register_interactables() -> void:
	interactables = [
		{"id": "ep2_laptop", "pos": Vector3(2.42, 0.9, -1.15), "label": "Selesaikan Tugas di Laptop", "enabled": false, "dist": 2.4},
		{"id": "ep2_food_hall", "pos": Vector3(-6.68, 0.95, 3.55), "label": "Ambil Makanan & Amplop Cokelat", "enabled": false, "dist": 2.6},
		{"id": "ep2_food_desk", "pos": Vector3(2.38, 0.9, -1.68), "label": "Taruh Makanan di Meja Belajar", "enabled": false, "dist": 2.5},
		{"id": "ep2_room_door", "pos": Vector3(1.15, 1.2, 2.5), "label": "Buka Pintu Kamar 304", "enabled": true, "dist": 2.5},
		{"id": "ep2_bath_door", "pos": Vector3(3.0, 1.15, 1.05), "label": "Buka Pintu Kamar Mandi", "enabled": true, "dist": 2.4},
		{"id": "ep2_balcony_door", "pos": Vector3(0.0, 1.15, -2.5), "label": "Cek Pintu Balkon", "enabled": true, "dist": 2.4},
	]
	for spot in world.hiding_spots:
		interactables.append({
			"id": spot["id"],
			"pos": spot["interact_pos"],
			"label": "Sembunyi: " + spot["name"],
			"enabled": false,
			"dist": 2.5,
			"spot": spot,
		})


func _set_int(id: String, enabled: bool, new_label := "") -> void:
	for item in interactables:
		if item["id"] == id:
			item["enabled"] = enabled
			if new_label != "":
				item["label"] = new_label
			return


func start_episode() -> void:
	_reset_state()
	state = "INTRO"
	_intro_chars = 0.0
	player.controls_enabled = false
	player.set_spawn(Vector3(0.4, 0.0, -0.3), -PI * 0.5, -0.05)
	sound.start_ambience(false)
	hud.show_title(false)
	hud.show_intro("")


func _reset_state() -> void:
	power_on = true
	flicker_active = false
	rescue_active = false
	room_door_open = false
	bath_door_open = false
	room_door_locked = false
	holding_food = false
	peephole_seen = 0
	_sim_minutes = 23 * 60 + 40
	_sim_sec = 0.0
	_act3_elapsed = 0.0
	_breath_stamina = 1.0
	_unheld_danger = 0.0
	messages.clear()
	active_replies.clear()
	unread_chat = false

	world.set_power_on(true)
	world.set_room_door_open(false)
	world.set_bath_door_open(false)
	world.set_balcony_door_open(false)
	world.food_hallway_node.visible = false
	world.food_desk_node.visible = false

	intruder.visible = false
	intruder.set_flashlight_on(false)
	player.set_box_visible(false)
	player.set_phone_visible(false, false)
	hud.set_phone_open(false)
	hud.set_peephole_open(false)
	hud.hide_dialogue()
	hud.hide_ending()
	hud.set_hiding_ui(false, false, 1.0)
	hud.set_danger(0.0)
	sound.set_heartbeat(0.0)

	_set_int("ep2_laptop", false)
	_set_int("ep2_food_hall", false)
	_set_int("ep2_food_desk", false)
	_set_int("ep2_room_door", true, "Buka Pintu Kamar 304")
	_set_int("ep2_bath_door", true, "Buka Pintu Kamar Mandi")
	for spot in world.hiding_spots:
		_set_int(spot["id"], false)


func skip_intro() -> void:
	if state != "INTRO":
		return
	hud.hide_intro()
	_begin_act1()


func _begin_act1() -> void:
	state = "ACT1_LAPTOP"
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_int("ep2_laptop", true)
	hud.show_subtitle("Hampir tengah malam. Selesaikan tugas di laptop dulu sebelum tidur.", 4.2)
	hud.set_objective("Dekati Meja Belajar dan selesaikan tugas di Laptop [E].")
	_push_chat("them", "Nad, aku udah di kereta pulang kampung nih. Lantai 2 sepi banget ya? Jangan lupa kunci kamar ya!", ["Iya Din, tinggal aku doang di lantai 2.", "Aman Din, ini bentar lagi kelar tugas."], "ep2_dina1")


func _push_chat(sender: String, text: String, replies: Array[String] = [], ctx := "") -> void:
	messages.append({"sender": sender, "text": text})
	active_replies = replies
	_reply_ctx = ctx
	if sender != "me":
		unread_chat = true
		sound.play_2d("sfx_phone_notif", -3.0)
	hud.set_phone_unread(unread_chat, "Dina (Kamar 302)")
	hud.render_phone(messages, active_replies)


func toggle_phone() -> void:
	if state in ["IDLE", "INTRO", "CAUGHT_JUMPSCARE", "ENDED"] or hud.peephole_open or hud.dialogue_open:
		return
	var next_open := not hud.phone_open
	hud.set_phone_open(next_open)
	player.set_phone_visible(next_open, not power_on)
	if next_open:
		unread_chat = false
		hud.set_phone_unread(false, "Dina (Kamar 302)")
		hud.render_phone(messages, active_replies)
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func choose_phone_reply(idx: int) -> void:
	if idx < 0 or idx >= active_replies.size():
		return
	messages.append({"sender": "me", "text": active_replies[idx]})
	active_replies = []
	hud.render_phone(messages, active_replies)
	sound.play_2d("sfx_interact_click", -5.0)
	_reply_ctx = ""


func close_peephole() -> void:
	if not hud.peephole_open:
		return
	hud.set_peephole_open(false)
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if state == "ACT2_KNOCK" and peephole_seen >= 1:
		state = "ACT2_RATTLE"
		_stage_timer = 1.6
		sound.play_3d(world, Vector3(1.15, 1.1, 2.6), "sfx_door_rattle", 0.5, 14.0)
		hud.trigger_glitch(0.6)
		hud.show_subtitle("KRIEK-KLAK!! Gagang pintu dicoba diputar paksa dari luar!!", 4.5)
		_push_chat("them", "NAD!! Kata Ibu Kost gerbang bawah tadi lupa digembok!! JANGAN BUKA PINTU! Aku udah telpon Pak RT buat naik sekarang!!")


func trigger_interact() -> void:
	if state in ["IDLE", "INTRO", "CAUGHT_JUMPSCARE", "ENDED"]:
		return
	if hud.peephole_open:
		close_peephole()
		return
	if hud.phone_open or hud.dialogue_open:
		return

	if not player.active_hiding_spot.is_empty():
		player.exit_hiding_spot()
		sound.play_2d("sfx_interact_click", -4.0)
		hud.set_hiding_ui(false, false, _breath_stamina)
		return

	if focused_interactable.is_empty():
		return
	var id: String = focused_interactable["id"]

	if focused_interactable.has("spot"):
		player.enter_hiding_spot(focused_interactable["spot"])
		sound.play_2d("sfx_interact_click", -3.0)
		hud.show_subtitle("Kamu bersembunyi di " + focused_interactable["spot"]["name"] + ". Matikan HP & tahan SPASI saat dia dekat!", 4.0)
		return

	match id:
		"ep2_laptop":
			_set_int("ep2_laptop", false)
			sound.play_2d("sfx_interact_click", -3.0)
			world.food_hallway_node.visible = true
			_set_int("ep2_food_hall", true)
			state = "ACT1_FETCH_FOOD"
			_push_chat("them", "Oh ya Nad, tadi abang ojol ngechat katanya pesanan makananmu ditaruh di meja ujung kiri koridor dekat tangga!")
			hud.show_subtitle("Tugas tersimpan. Ambil makanan dulu di ujung kiri koridor lantai 2.", 4.2)
			hud.set_objective("Buka Pintu Kamar 304 dan ambil makanan di meja ujung kiri koridor.")

		"ep2_food_hall":
			holding_food = true
			world.food_hallway_node.visible = false
			player.set_box_visible(true)
			_set_int("ep2_food_hall", false)
			_set_int("ep2_food_desk", true)
			flicker_active = true
			sound.play_2d("sfx_interact_click", -3.0)
			hud.show_subtitle("Aneh... di samping plastik makanan ada amplop cokelat bertuliskan '304' tanpa nama pengirim.", 5.0)
			hud.set_objective("Kembali masuk ke Kamar 304 dan taruh makanan di Meja Belajar.")

		"ep2_food_desk":
			holding_food = false
			player.set_box_visible(false)
			world.food_desk_node.visible = true
			_set_int("ep2_food_desk", false)
			room_door_open = false
			world.set_room_door_open(false)
			state = "ACT2_KNOCK"
			_sim_minutes = 23 * 60 + 55
			# Place intruder right outside Room 304 staring into the peephole!
			intruder.visible = true
			intruder.global_position = Vector3(1.15, 0.0, 3.35)
			intruder.rotation_degrees.y = 180.0
			intruder.set_flashlight_on(false)
			intruder.play_anim("Idle", 0.0)
			sound.play_3d(world, Vector3(1.15, 1.4, 2.55), "sfx_door_knock", 1.0, 14.0)
			_set_int("ep2_room_door", true, "Intip Lewat Lubang Intip (Peephole)")
			hud.show_subtitle("TOK... TOK... TOK... Siapa yang mengetuk pintu Kamar 304 jam segini?!", 4.6)
			hud.set_objective("Dekati Pintu Kamar 304 dan intip lewat Lubang Intip [E]!")

		"ep2_room_door":
			if state == "ACT3_RESCUE_ARRIVED":
				world.set_room_door_open(true)
				sound.play_2d("sfx_interact_click", -2.0)
				_trigger_good_ending()
				return
			if state == "ACT2_KNOCK":
				peephole_seen += 1
				player.controls_enabled = false
				if not DisplayServer.is_touchscreen_available():
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				sound.play_2d("sfx_vhs_static", -6.0)
				hud.trigger_glitch(0.55)
				hud.set_peephole_open(true, world.peephole_texture, "Seseorang berjaket gelap berdiri diam menatap tepat ke arah lubang intip...")
				return
			room_door_open = not room_door_open
			world.set_room_door_open(room_door_open)
			sound.play_2d("sfx_interact_click", -4.0)
			_set_int("ep2_room_door", true, "Tutup Pintu Kamar 304" if room_door_open else "Buka Pintu Kamar 304")

		"ep2_bath_door":
			bath_door_open = not bath_door_open
			world.set_bath_door_open(bath_door_open)
			sound.play_2d("sfx_interact_click", -4.0)
			_set_int("ep2_bath_door", true, "Tutup Pintu Kamar Mandi" if bath_door_open else "Buka Pintu Kamar Mandi")

		"ep2_balcony_door":
			hud.show_subtitle("Hujan makin deras di luar balkon... sebaiknya tetap di dalam kamar.", 3.4)


func _trigger_act3_blackout() -> void:
	state = "ACT3_HIDE_SURVIVE"
	power_on = false
	_sim_minutes = 0 * 60 + 8
	_act3_elapsed = 0.0
	_patrol_idx = 0
	_patrol_pause = 0.0
	_breath_stamina = 1.0
	_unheld_danger = 0.0

	world.set_power_on(false)
	world.set_room_door_open(true)
	sound.set_power_state(false, false)
	sound.play_3d(world, Vector3(1.15, 1.4, 2.5), "sfx_power_out", 1.0, 16.0)
	sound.play_3d(world, Vector3(1.15, 1.2, 2.5), "sfx_bucket_crash", 0.5, 16.0)
	hud.trigger_glitch(1.0)
	player.trigger_shake(0.8)

	for spot in world.hiding_spots:
		_set_int(spot["id"], true)

	intruder.visible = true
	intruder.global_position = Vector3(1.15, 0.0, 3.25)
	intruder.set_flashlight_on(true, 6.2)
	intruder.play_anim("Walk", 0.1)

	hud.show_subtitle("JEGLEK!! Listrik kostan mati dan pintu kamar berhasil didobrak! SEMBUNYI SEKARANG!", 5.2)
	hud.set_objective("Jongkok [C], matikan HP, dan SEMBUNYI (Lemari / Kolong Kasur / Kamar Mandi)!")


func retry_act3_checkpoint() -> void:
	hud.hide_ending()
	player.set_spawn(Vector3(0.0, 0.0, -0.5), 0.0, -0.05)
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.set_phone_open(false)
	player.set_phone_visible(false, true)
	_trigger_act3_blackout()


func _trigger_caught(reason: String) -> void:
	state = "CAUGHT_JUMPSCARE"
	_caught_reason = reason
	_jumpscare_timer = 1.65
	player.controls_enabled = false
	if not player.active_hiding_spot.is_empty():
		player.exit_hiding_spot()
	hud.set_hiding_ui(false, false, 0.0)
	hud.set_phone_open(false)
	player.set_phone_visible(false, true)

	var fwd := Vector3(-sin(player.yaw), 0.0, -cos(player.yaw))
	intruder.global_position = player.global_position + fwd * 1.12
	intruder.face_point(player.global_position, 1.0, 100.0)
	intruder.set_flashlight_on(true, 11.0)
	intruder.play_anim("CaughtReach", 0.05)

	sound.play_2d("sfx_caught_stinger", 1.5, 0.0, "Horror")
	sound.set_heartbeat(0.0)
	hud.trigger_glitch(1.0)
	player.trigger_shake(1.0)
	player.set_target_fov(50.0)


func _trigger_good_ending() -> void:
	state = "ENDED"
	player.controls_enabled = false
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sound.set_heartbeat(0.0)
	hud.set_danger(0.0)
	hud.show_ending(
		"EPISODE 2 SELESAI — SELAMAT",
		"Pak RT dan beberapa warga naik ke lantai 2 sambil membawa senter.\nPria berjaket gelap itu melompat turun lewat tangga belakang dan menghilang di gang hujan.\n\nMinggu berikutnya aku langsung pindah kost dan memasang rantai pengaman ganda.",
		false,
		true
	)


func update_episode(delta: float) -> void:
	world.update_environment(delta, power_on, flicker_active, rescue_active)

	if state != "IDLE" and state != "INTRO" and state != "ENDED":
		_sim_sec += delta * 2.5
		if _sim_sec >= 60.0:
			_sim_sec -= 60.0
			_sim_minutes += 1
		var hh := (_sim_minutes / 60) % 24
		var mm := _sim_minutes % 60
		hud.set_clock("%02d:%02d WIB  |  KAMAR 304" % [hh, mm])

	if state == "INTRO":
		_intro_chars += delta * 36.0
		_intro_blip_acc += delta
		var count := mini(int(_intro_chars), INTRO_TEXT.length())
		hud.show_intro(INTRO_TEXT.substr(0, count))
		if count < INTRO_TEXT.length() and _intro_blip_acc >= 0.085:
			_intro_blip_acc = 0.0
			sound.play_2d("sfx_text_blip", -10.0, 0.08)
		if _intro_chars > INTRO_TEXT.length() + 90.0:
			skip_intro()
		return

	if state == "CAUGHT_JUMPSCARE":
		player.set_camera_cutscene_look(intruder.get_head_world_pos(), delta, 14.0)
		_jumpscare_timer -= delta
		if _jumpscare_timer <= 0.0:
			state = "ENDED"
			if not DisplayServer.is_touchscreen_available():
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			hud.show_ending(
				"TERTANGKAP",
				_caught_reason + "\n\nTips: Matikan layar HP, sembunyi di Lemari / Kolong Kasur / Kamar Mandi, dan tahan SPASI saat dia melintas dekat.",
				true,
				false
			)
		return

	_update_focus()

	if state == "ACT2_RATTLE":
		_stage_timer -= delta
		if _stage_timer <= 0.0:
			_trigger_act3_blackout()
	elif state == "ACT3_HIDE_SURVIVE":
		_update_act3_stealth(delta)
	elif state == "ACT3_RESCUE_ARRIVED":
		if intruder.visible:
			if intruder.move_towards(Vector3(-5.8, 0.0, 3.6), 3.0, delta, sound, world):
				intruder.visible = false
				intruder.set_flashlight_on(false)


func _update_act3_stealth(delta: float) -> void:
	_act3_elapsed += delta
	var hiding := not player.active_hiding_spot.is_empty()
	var dist := intruder.global_position.distance_to(player.global_position)
	var danger := clampf(1.0 - (dist - 1.2) / 5.5, 0.0, 1.0)
	hud.set_danger(danger)
	sound.set_heartbeat(danger)
	player.set_target_fov(lerpf(68.0, 58.0, danger))

	var wp: Dictionary = PATROL_POINTS[_patrol_idx]
	if _patrol_pause > 0.0:
		_patrol_pause -= delta
		intruder.play_anim("LookAround", 0.22)
		intruder.face_point(wp["look"], delta, 3.4)
		if _patrol_pause <= 0.0:
			_patrol_idx = (_patrol_idx + 1) % PATROL_POINTS.size()
	else:
		if intruder.move_towards(wp["pos"], 1.25, delta, sound, world):
			_patrol_pause = wp["pause"]

	if _act3_elapsed > 4.8:
		if not hiding:
			if dist < 3.4 or (hud.phone_open and dist < 5.5) or (player.noise_level > 0.7 and dist < 5.2):
				_trigger_caught("Penyusup melihatmu langsung di dalam Kamar 304!")
				return
		else:
			if hud.phone_open and dist < 4.5:
				_trigger_caught("Cahaya layar HP membuatmu ketahuan di tempat persembunyian!")
				return
			var near := dist < 2.9
			if near:
				if player.is_holding_breath() and _breath_stamina > 0.04:
					_breath_stamina = maxf(0.0, _breath_stamina - delta * 0.22)
					_unheld_danger = maxf(0.0, _unheld_danger - delta * 1.4)
				else:
					_unheld_danger += delta
					if _unheld_danger > 1.85:
						_trigger_caught("Dia mendengar napasmu di kegelapan kamar!")
						return
			else:
				_breath_stamina = minf(1.0, _breath_stamina + delta * 0.35)
				_unheld_danger = maxf(0.0, _unheld_danger - delta * 2.0)
			hud.set_hiding_ui(true, near, _breath_stamina)
	else:
		hud.set_hiding_ui(hiding, false, _breath_stamina)

	if _act3_elapsed >= 38.0:
		state = "ACT3_RESCUE_ARRIVED"
		rescue_active = true
		sound.set_heartbeat(0.0)
		hud.set_danger(0.0)
		hud.set_hiding_ui(not player.active_hiding_spot.is_empty(), false, 1.0)
		_set_int("ep2_room_door", true, "Keluar Temui Pak RT & Warga di Koridor")
		hud.show_subtitle("Terdengar suara teriakan Pak RT dan langkah warga naik tangga! Penyusup langsung kabur!", 5.2)
		hud.set_objective("Keluar dari persembunyian dan temui Pak RT di Pintu Kamar 304!")


func _update_focus() -> void:
	focused_interactable = {}
	if not player.active_hiding_spot.is_empty():
		hud.set_prompt("[E] Keluar dari " + player.active_hiding_spot["name"])
		return
	if hud.phone_open or hud.dialogue_open or hud.peephole_open:
		hud.set_prompt("")
		return

	var cam_pos := player.camera.global_position
	var cam_fwd := -player.camera.global_transform.basis.z
	var best_score := -1.0
	for item in interactables:
		if not item["enabled"]:
			continue
		var to_item: Vector3 = item["pos"] - cam_pos
		var d := to_item.length()
		if d > item["dist"]:
			continue
		var dot := cam_fwd.dot(to_item.normalized())
		if dot > 0.72 and dot > best_score:
			best_score = dot
			focused_interactable = item

	if not focused_interactable.is_empty():
		hud.set_prompt("[E] " + focused_interactable["label"])
	else:
		hud.set_prompt("")
