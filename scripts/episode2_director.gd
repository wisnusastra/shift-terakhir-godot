class_name Episode2Director
extends Node

const INTRO_TEXT := (
	"Nama saya Nadia. Waktu kejadian ini, umur saya 22 tahun.\n"
	+ "Sore itu pukul 18:10 WIB, saya baru pulang bimbingan skripsi dari kampus saat langit mulai senja.\n"
	+ "Hampir semua penghuni kost lantai 2 pulang kampung karena akhir pekan panjang.\n\n"
	+ "Saya cuma ingin menyeduh teh hangat, menyelesaikan revisi BAB IV, lalu tidur nyenyak...\n"
	+ "Sampai malam turun dan terdengar derit gerbang besi di halaman bawah."
)

const NIGHTFALL_TEXT := (
	"23:20 WIB — MALAM KEMARAU\n\n"
	+ "Teh di cangkir sudah dingin. Langit di luar balkon berubah gelap bertabur bintang.\n"
	+ "Lantai 2 benar-benar sunyi — hanya suara jangkrik dari halaman bawah.\n"
	+ "Revisi BAB IV tinggal satu bagian lagi di laptop..."
)

var world: KostWorld
var player: PlayerController
var hud: HudManager
var sound: SoundManager

var intruder: NpcActor
var _interlude_next := ""
var drank_evening_tea := false
var unlocked_evening_door := false

var state := "IDLE"
var power_on := true
var flicker_active := false
var rescue_active := false
var room_door_open := false
var bath_door_open := false
var balcony_door_open := false
var chain_locked := false
var holding_food := false
var peephole_stage := 0  # 0 = none, 1 = empty corridor + under-door note, 2 = intruder staring!

# Deep mystery & branching ending tracking
var evidence_count := 0
var called_pak_rt := false
var checked_balcony := false
var checked_vent := false
var read_envelope := false
var read_note2 := false
var _pending_doc_cb := ""

var interactables: Array[Dictionary] = []
var focused_interactable: Dictionary = {}

var _intro_chars := 0.0
var _intro_blip_acc := 0.0
var _sim_minutes := 23 * 60 + 20  # 23:20 WIB dry moonlit night!
var _sim_sec := 0.0

var messages: Array[Dictionary] = []
var active_replies: Array[String] = []
var unread_chat := false
var _reply_ctx := ""

var _stage_timer := 0.0
var _act5_elapsed := 0.0
var _grace_period := 5.5
var _patrol_idx := 0
var _patrol_pause := 0.0
var _breath_stamina := 1.0
var _unheld_danger := 0.0
var _jumpscare_timer := 0.0
var _caught_reason := ""
var _ep2_micro_scare_done := false
var _ep2_micro_timer := 0.0

const PATROL_POINTS := [
	{"pos": Vector3(1.15, 0.0, 2.0), "pause": 1.8, "look": Vector3(0.0, 1.0, 0.0)},
	{"pos": Vector3(1.2, 0.0, -0.8), "pause": 2.2, "look": Vector3(2.4, 1.0, -1.1)},
	{"pos": Vector3(-0.4, 0.0, -1.2), "pause": 3.2, "look": Vector3(-2.3, 0.5, -1.25)},
	{"pos": Vector3(-0.5, 0.0, 1.45), "pause": 3.4, "look": Vector3(-2.4, 1.1, 1.48)},
	{"pos": Vector3(2.5, 0.0, 1.15), "pause": 2.6, "look": Vector3(4.3, 0.9, 1.8)},
	{"pos": Vector3(0.2, 0.0, 0.3), "pause": 2.0, "look": Vector3(-2.2, 1.0, 1.3)},
]


func setup(p_world: KostWorld, p_player: PlayerController, p_hud: HudManager, p_sound: SoundManager) -> void:
	world = p_world
	player = p_player
	hud = p_hud
	sound = p_sound

	intruder = NpcActor.new()
	intruder.setup("mixamo:mixamo_stranger.glb", "", "", true, true)
	intruder.visible = false
	world.add_child(intruder)

	_register_interactables()


func _register_interactables() -> void:
	interactables = [
		{"id": "ep2_tea", "pos": Vector3(2.26, 0.88, -1.52), "label": "Seduh & Minum Teh Hangat Sore", "enabled": false, "dist": 2.4},
		{"id": "ep2_laptop", "pos": Vector3(2.42, 0.9, -1.15), "label": "Selesaikan Revisi Skripsi di Laptop", "enabled": false, "dist": 2.4},
		{"id": "ep2_balcony_door", "pos": Vector3(0.0, 1.15, -2.5), "label": "Buka Pintu Balkon", "enabled": true, "dist": 2.5},
		{"id": "ep2_balcony_check", "pos": Vector3(0.0, 1.1, -4.1), "label": "Tengok Halaman Bawah dari Balkon", "enabled": false, "dist": 2.6},
		{"id": "ep2_food_hall", "pos": Vector3(-6.15, 0.72, 2.95), "label": "Ambil Makanan & Amplop Cokelat", "enabled": false, "dist": 2.6},
		{"id": "ep2_food_desk", "pos": Vector3(2.38, 0.9, -1.68), "label": "Taruh Makanan di Meja Belajar", "enabled": false, "dist": 2.5},
		{"id": "ep2_envelope", "pos": Vector3(2.32, 0.85, -0.68), "label": "Buka Amplop Cokelat '304'", "enabled": false, "dist": 2.5},
		{"id": "ep2_vent_check", "pos": Vector3(4.95, 1.9, 1.15), "label": "Periksa Jendela Ventilasi Kamar Mandi", "enabled": false, "dist": 2.6},
		{"id": "ep2_under_note", "pos": Vector3(1.15, 0.15, 2.15), "label": "Ambil Kertas Catatan di Bawah Pintu", "enabled": false, "dist": 2.5},
		{"id": "ep2_room_door", "pos": Vector3(1.15, 1.2, 2.5), "label": "Buka Pintu Kamar 304", "enabled": true, "dist": 2.5},
		{"id": "ep2_bath_door", "pos": Vector3(3.0, 1.15, 1.05), "label": "Buka Pintu Kamar Mandi", "enabled": true, "dist": 2.4},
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
	_interlude_next = "evening_return"
	_intro_chars = 0.0
	player.controls_enabled = false
	# Start at far end of 2nd-floor corridor just returning from campus at 18:10 WIB!
	world.set_time_of_day("evening")
	player.set_spawn(Vector3(-5.6, 0.0, 3.6), -PI * 0.5, -0.02)
	sound.start_ambience(false, "clear_night", "indoor")
	hud.show_title(false)
	hud.show_intro("")


func _reset_state() -> void:
	_interlude_next = ""
	drank_evening_tea = false
	unlocked_evening_door = false
	power_on = true
	flicker_active = false
	rescue_active = false
	room_door_open = false
	bath_door_open = false
	balcony_door_open = false
	chain_locked = false
	holding_food = false
	peephole_stage = 0
	evidence_count = 0
	called_pak_rt = false
	checked_balcony = false
	checked_vent = false
	read_envelope = false
	read_note2 = false
	_pending_doc_cb = ""

	_sim_minutes = 18 * 60 + 10
	_sim_sec = 0.0
	_act5_elapsed = 0.0
	_breath_stamina = 1.0
	_unheld_danger = 0.0
	_ep2_micro_scare_done = false
	_ep2_micro_timer = 0.0
	messages.clear()
	active_replies.clear()
	unread_chat = false

	world.set_time_of_day("evening")
	world.set_power_on(true)
	world.set_room_door_open(false)
	world.set_bath_door_open(false)
	world.set_balcony_door_open(false)
	world.set_chain_locked(false)
	world.food_hallway_node.visible = false
	world.food_desk_node.visible = false
	world.envelope_desk_node.visible = false
	world.under_door_note_node.visible = false
	world.balcony_shadow_node.visible = false

	intruder.visible = false
	intruder.set_sneak_mode(false)
	intruder.set_flashlight_on(false)
	player.set_box_visible(false)
	player.set_trash_bag_visible(false)
	player.set_phone_visible(false, false)
	hud.set_phone_open(false)
	hud.set_peephole_open(false)
	hud.hide_dialogue()
	hud.hide_document()
	hud.hide_ending()
	hud.set_hiding_ui(false, false, 1.0)
	hud.set_danger(0.0)
	sound.set_heartbeat(0.0)

	for id in ["ep2_tea", "ep2_laptop", "ep2_balcony_check", "ep2_food_hall", "ep2_food_desk", "ep2_envelope", "ep2_vent_check", "ep2_under_note"]:
		_set_int(id, false)
	_set_int("ep2_room_door", true, "Buka Kunci & Masuk Kamar 304")
	_set_int("ep2_bath_door", true, "Buka Pintu Kamar Mandi")
	_set_int("ep2_balcony_door", true, "Buka Pintu Balkon")
	for spot in world.hiding_spots:
		_set_int(spot["id"], false)


func skip_intro() -> void:
	if state != "INTRO":
		return
	hud.hide_intro()
	if _interlude_next == "nightfall":
		_begin_act1()
	else:
		_begin_evening_act0()


func _begin_evening_act0() -> void:
	state = "ACT0_EVENING_RETURN"
	_sim_minutes = 18 * 60 + 10
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_int("ep2_tea", true)
	hud.show_subtitle("Baru pulang dari kampus... koridor lantai 2 sepi banget sore ini. Masuk Kamar 304 & seduh teh hangat dulu.", 5.2)
	hud.set_objective("Babak 1 (Senja 18:10 WIB): Jalan ke ujung koridor, buka pintu Kamar 304, lalu minum teh hangat di meja belajar [E].")


func _begin_act1() -> void:
	state = "ACT1_LAPTOP"
	_sim_minutes = 23 * 60 + 20
	world.set_time_of_day("night")
	sound.set_music_theme("ep2")
	room_door_open = false
	world.set_room_door_open(false)
	_set_int("ep2_room_door", true, "Buka Pintu Kamar 304")
	player.set_spawn(Vector3(0.55, 0.0, -0.55), -PI * 0.5, -0.05)
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_int("ep2_laptop", true)
	hud.show_subtitle("23:20 WIB. Malam kemarau sunyi sekali... cuma suara jangkrik di luar. Selesaikan revisi BAB IV di laptop dulu.", 4.8)
	hud.set_objective("Babak 2 (Malam Kemarau): Selesaikan revisi skripsi di Laptop [E].")
	_push_chat("them", "Nad, aku udah di kereta pulang kampung nih. Lantai 2 beneran cuma kamu sendirian ya malam ini? Udara lagi panas kering banget.", ["Iya Din, lantai 2 kosong melompong.", "Iya nih, aku lagi nyelesain revisi dulu."], "ep2_dina1")


func _open_doc(title: String, body: String, cb := "") -> void:
	_pending_doc_cb = cb
	player.controls_enabled = false
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sound.play_2d("sfx_paper_rustle", -2.0)
	hud.show_document(title, body)


func close_document() -> void:
	if not hud.doc_open:
		return
	hud.hide_document()
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	var cb := _pending_doc_cb
	_pending_doc_cb = ""
	if cb == "after_envelope":
		state = "ACT3_VENT_AND_LOCK"
		_sim_minutes = 23 * 60 + 50
		sound.set_weather_audio("foggy_wind")
		sound.play_2d("sfx_window_bang", 0.0, 0.03, "Horror")
		sound.play_2d("sfx_horror_sting", -3.5, 0.03, "Horror")
		hud.trigger_jumpscare(0.68)
		player.trigger_shake(0.45)
		_set_int("ep2_vent_check", true)
		_set_int("ep2_room_door", true, "Pasang Grendel Rantai Pintu 304")
		hud.show_subtitle("BRAK!! Foto pintu kamarku diambil 10 menit lalu?! Dan barusan ada gedakan keras dari ventilasi Kamar Mandi!", 5.2)
		hud.set_objective("Babak 3: Cek Ventilasi Kamar Mandi & pasang Grendel Rantai Pintu Kamar 304!")
	elif cb == "after_note2":
		state = "ACT4_WAIT_REPLY"
		_push_chat(
			"them",
			"NAD!! Barusan Ibu Kost nelpon balik, katanya gerbang bawah LUPA DIGEMBOK!! Aku harus hubungin siapa sekarang?!",
			["Telpon Pak RT & Satpam Kompleks SEKARANG Din! Suruh bawa senter!", "Coba suruh Ibu Kost naik ngecek lantai 2 dulu Din!"],
			"ep2_help_choice"
		)
		sound.play_vo("vo_dina_warn", -0.5)
		hud.show_subtitle("Buka HP [TAB/P] dan balas Dina sekarang!!", 4.5)
		hud.set_objective("Buka HP [TAB/P] — pilih siapa yang harus segera dihubungi Dina!")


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
	if state in ["IDLE", "INTRO", "CAUGHT_JUMPSCARE", "ENDED"] or hud.peephole_open or hud.dialogue_open or hud.doc_open:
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
	sound.play_2d("sfx_phone_sent", -4.0)

	if _reply_ctx == "ep2_help_choice":
		called_pak_rt = (idx == 0)
		if called_pak_rt:
			evidence_count += 1
			_push_chat("them", "OKE!! Pak RT sama 2 satpam kompleks langsung lari ke kostan sekarang! Jangan buka pintu dulu Nad!")
		else:
			_push_chat("them", "Ibu Kost nggak angkat-angkat!! Aku telpon Pak RT aja ya, tahan sebentar Nad!!")
		# Trigger Second Knock + Intruder staring straight into Peephole!
		state = "ACT4_KNOCK_2"
		_stage_timer = 2.4
	_reply_ctx = ""


func close_peephole() -> void:
	if not hud.peephole_open:
		return
	world.set_peephole_active(false)
	hud.set_peephole_open(false)
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if state == "ACT4_KNOCK_1" and peephole_stage == 1:
		# Corridor empty, but second paper note just slipped under the door!
		world.under_door_note_node.visible = true
		_set_int("ep2_under_note", true)
		sound.play_3d(world, Vector3(1.15, 0.1, 2.2), "sfx_paper_rustle", 0.5, 10.0)
		hud.show_subtitle("Koridor kosong... tapi ada kertas putih baru saja diselipkan di bawah pintu!!", 4.8)
		hud.set_objective("Ambil dan baca Kertas Catatan di bawah pintu Kamar 304 [E].")
	elif state == "ACT4_KNOCK_2" and peephole_stage == 2:
		state = "ACT4_RATTLE"
		_stage_timer = 3.2 if chain_locked else 1.5
		sound.play_3d(world, Vector3(1.15, 1.1, 2.6), "sfx_door_rattle", 1.0, 14.0)
		hud.trigger_glitch(0.75)
		if chain_locked:
			hud.show_subtitle("KRIEK-KLAK!! Gagang pintu dipaksa! Untung grendel rantai terpasang — dia mundur sebentar ke panel MCB!!", 5.0)
		else:
			hud.show_subtitle("KRIEK-KLAK!! Gagang pintu diputar keras dari luar!!", 4.5)


func trigger_interact() -> void:
	if state in ["IDLE", "INTRO", "CAUGHT_JUMPSCARE", "ENDED"]:
		return
	if hud.doc_open:
		close_document()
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
		hud.show_subtitle("Kamu masuk ke " + focused_interactable["spot"]["name"] + ". Matikan HP & tahan SPASI saat dia dekat!", 4.0)
		return

	match id:
		"ep2_tea":
			drank_evening_tea = true
			_set_int("ep2_tea", false)
			if world.coffee_mug_node != null:
				world.coffee_mug_node.visible = false
			sound.play_2d("sfx_coffee_pour", -2.0)
			hud.show_subtitle("Menuang teh hangat ke gelas... Sruput, capek bimbingan agak reda.", 3.6)
			player.controls_enabled = false
			player.play_coffee_sequence(func():
				if world != null and world.coffee_mug_node != null:
					world.coffee_mug_node.visible = true
				_interlude_next = "nightfall"
				state = "INTRO"
				_intro_chars = 0.0
				hud.show_intro("")
			)

		"ep2_laptop":
			_set_int("ep2_laptop", false)
			sound.play_2d("sfx_interact_click", -3.0)
			sound.play_2d("sfx_distant_dog", -12.0, 0.05, "Ambience")
			world.balcony_shadow_node.visible = true
			_set_int("ep2_balcony_check", true)
			state = "ACT1_BALCONY"
			hud.show_subtitle("Revisi selesai. Tunggu... barusan kayak suara gerbang besi bawah dibuka? Coba cek ke Balkon.", 4.8)
			hud.set_objective("Buka Pintu Balkon dan tengok ke halaman bawah [E].")

		"ep2_balcony_door":
			balcony_door_open = not balcony_door_open
			world.set_balcony_door_open(balcony_door_open)
			sound.play_2d("sfx_interact_click", -4.0)
			_set_int("ep2_balcony_door", true, "Tutup Pintu Balkon" if balcony_door_open else "Buka Pintu Balkon")

		"ep2_balcony_check":
			checked_balcony = true
			_set_int("ep2_balcony_check", false)
			world.balcony_shadow_node.visible = false
			hud.trigger_glitch(0.35)
			sound.play_2d("sfx_vhs_static", -9.0)
			world.food_hallway_node.visible = true
			_set_int("ep2_food_hall", true)
			state = "ACT2_FETCH_FOOD"
			_sim_minutes = 23 * 60 + 38
			_push_chat("them", "Oh ya Nad, abang ojol tadi ngechat katanya makananmu ditaruh di meja ujung kiri koridor dekat tangga ya!")
			hud.show_subtitle("Di bawah cahaya bulan tadi... ada bayangan orang berjalan ke arah tangga belakang. Mungkin ojol? Ambil makanan di koridor dulu.", 5.6)
			hud.set_objective("Babak 2: Tutup balkon, buka Pintu Kamar 304, dan ambil makanan di ujung kiri koridor.")

		"ep2_food_hall":
			holding_food = true
			world.food_hallway_node.visible = false
			player.set_box_visible(true)
			_set_int("ep2_food_hall", false)
			_set_int("ep2_food_desk", true)
			flicker_active = true
			sound.play_2d("sfx_interact_click", -3.0)
			hud.show_subtitle("Lampu koridor berkedip... di samping plastik makanan ada Amplop Cokelat bertuliskan '304'!", 5.0)
			hud.set_objective("Segera kembali masuk ke Kamar 304 dan taruh makanan di Meja Belajar.")

		"ep2_food_desk":
			holding_food = false
			player.set_box_visible(false)
			world.food_desk_node.visible = true
			world.envelope_desk_node.visible = true
			_set_int("ep2_food_desk", false)
			_set_int("ep2_envelope", true)
			room_door_open = false
			world.set_room_door_open(false)
			sound.play_2d("sfx_interact_click", -3.0)
			player.play_eat_snack_sequence()
			hud.show_subtitle("Makanan ditaruh & sempat mencicipi sebentar... tapi tunggu, buka Amplop Cokelat aneh di samping laptop itu sekarang.", 4.6)
			hud.set_objective("Buka dan baca isi Amplop Cokelat '304' di Meja Belajar [E].")

		"ep2_envelope":
			read_envelope = true
			evidence_count += 1
			_set_int("ep2_envelope", false)
			_open_doc(
				"AMPLOP COKELAT — 'UNTUK KAMAR 304'",
				"[Di dalamnya terdapat selembar foto buram pintu Kamar 304 yang diambil dari lorong koridor — "
				+ "terlihat cahaya lampu masih menyala dari celah bawah pintu]\n\n"
				+ "Tertulis di balik foto dengan spidol hitam:\n\n"
				+ "\"Lantai 2 sepi banget malam ini.\nLampu kamarmu masih nyala ya, Nad?\"",
				"after_envelope"
			)

		"ep2_vent_check":
			checked_vent = true
			_set_int("ep2_vent_check", false)
			sound.play_2d("sfx_interact_click", -3.0)
			hud.show_subtitle("Jendela ventilasi terkunci rapat. Cuma suara angin malam kering... sekarang pastikan pintu kamar digrendel!", 4.8)
			_check_ready_for_knock1()

		"ep2_under_note":
			read_note2 = true
			evidence_count += 1
			world.under_door_note_node.visible = false
			_set_int("ep2_under_note", false)
			_open_doc(
				"KERTAS CATATAN DI BAWAH PINTU",
				"[Kertas sobekan buku tulis, tinta masih sedikit basah]\n\n"
				+ "\"Jangan pura-pura tidur.\nAku dengar suara langkahmu di dalam.\nBuka pintunya sebentar saja.\"",
				"after_note2"
			)

		"ep2_room_door":
			if state == "ACT0_EVENING_RETURN" and not unlocked_evening_door:
				unlocked_evening_door = true
				room_door_open = true
				world.set_room_door_open(true)
				sound.play_2d("sfx_keys_jingle", -2.5)
				sound.play_3d(world, Vector3(1.15, 1.2, 2.5), "sfx_door_open", -2.0)
				player.play_key_unlock_sequence()
				_set_int("ep2_room_door", true, "Tutup Pintu Kamar 304")
				hud.show_subtitle("Akhirnya sampai kamar... langsung seduh teh hangat di meja belajar dulu.", 4.2)
				return
			if state == "ACT5_RESCUE_ARRIVED":
				world.set_room_door_open(true)
				sound.play_2d("sfx_interact_click", -2.0)
				_trigger_good_ending()
				return
			if state == "ACT3_VENT_AND_LOCK" and not chain_locked:
				chain_locked = true
				room_door_open = false
				world.set_room_door_open(false)
				world.set_chain_locked(true)
				sound.play_2d("sfx_keys_jingle", -2.0)
				player.play_key_unlock_sequence()
				hud.show_subtitle("Grendel rantai pintu Kamar 304 sudah terpasang kuat!", 3.6)
				_set_int("ep2_room_door", true, "Pintu Terkunci Rantai")
				_check_ready_for_knock1()
				return
			if state == "ACT4_KNOCK_1":
				peephole_stage = 1
				player.controls_enabled = false
				if not DisplayServer.is_touchscreen_available():
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				sound.play_2d("sfx_vhs_static", -8.0)
				world.set_peephole_active(true)
				hud.set_peephole_open(true, world.peephole_texture, "Koridor lantai 2 kosong... lampu ujung terus berkedip pelan.")
				return
			if state == "ACT4_KNOCK_2":
				peephole_stage = 2
				player.controls_enabled = false
				if not DisplayServer.is_touchscreen_available():
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				sound.play_2d("sfx_jumpscare_slam", 1.0, 0.0, "Horror")
				sound.play_2d("sfx_vhs_static", -2.0)
				hud.trigger_jumpscare(0.95)
				player.trigger_shake(0.65)
				intruder.trigger_gesture("Knock", 1.3)
				world.set_peephole_active(true)
				hud.set_peephole_open(true, world.peephole_texture, "DIA BERDIRI TEPAT DI DEPAN PINTU MENATAP LURUS KE LUBANG INTIP!!")
				return
			if chain_locked:
				hud.show_subtitle("Grendel rantai sedang terpasang demi keamanan.", 2.6)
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


func _check_ready_for_knock1() -> void:
	if checked_vent and chain_locked and state == "ACT3_VENT_AND_LOCK":
		state = "ACT4_KNOCK_1"
		_sim_minutes = 0 * 60 + 5
		sound.play_3d(world, Vector3(1.15, 1.4, 2.55), "sfx_door_knock", 1.5, 14.0)
		_set_int("ep2_room_door", true, "Intip Lewat Lubang Intip (Peephole)")
		hud.show_subtitle("TOK... TOK... TOK... Tiga ketukan pelan tepat di depan pintu Kamar 304!", 4.8)
		hud.set_objective("Babak 4: Intip siapa yang mengetuk lewat Lubang Intip Pintu [E]!")


func _trigger_act5_blackout() -> void:
	state = "ACT5_HIDE_SURVIVE"
	power_on = false
	_sim_minutes = 0 * 60 + 15
	_act5_elapsed = 0.0
	_grace_period = 8.5 if chain_locked else 5.0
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
	intruder.global_position = Vector3(1.15, 0.0, 3.45)
	intruder.set_sneak_mode(true)
	intruder.set_flashlight_on(true, 6.4)
	intruder.play_anim("Sneak", 0.15)

	hud.show_subtitle("JEGLEK!! MCB lantai 2 dimatikan dan pintu berhasil didobrak! SEMBUNYI SEKARANG!", 5.5)
	hud.set_objective("Babak 5 (Klimaks): Matikan HP, jongkok [C], dan SEMBUNYI (Lemari / Kolong Kasur / Kamar Mandi)!")


func retry_act3_checkpoint() -> void:
	hud.hide_ending()
	player.set_spawn(Vector3(0.0, 0.0, -0.5), 0.0, -0.05)
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.set_phone_open(false)
	player.set_phone_visible(false, true)
	_trigger_act5_blackout()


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
	intruder.set_flashlight_on(true, 11.5)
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

	if evidence_count >= 3 and called_pak_rt:
		hud.show_ending(
			"TRUE ENDING — PELAKU DIBEKUK WARGA",
			"Pak RT dan dua satpam kompleks mengepung tangga depan dan tangga belakang secara bersamaan.\n"
			+ "Pria berjaket gelap itu tidak punya jalan kabur dan langsung diamankan ke pos keamanan.\n\n"
			+ "Amplop foto 304 dan catatan bawah pintu yang kamu simpan menjadi bukti kuat bagi polisi.\n"
			+ "Bukti Terkumpul: %d/3 — Malam sunyi Kamar 304 akhirnya berakhir." % evidence_count,
			false,
			true
		)
	else:
		hud.show_ending(
			"SURVIVOR ENDING — SELAMAT, PELAKU KABUR",
			"Pak RT dan warga naik membawa senter. Pria berjaket gelap itu langsung melompat turun lewat tangga belakang dan menghilang di gang gelap.\n\n"
			+ "Bukti Terkumpul: %d/3 — Minggu berikutnya aku langsung pindah kost dan memasang rantai pengaman ganda." % evidence_count,
			false,
			true
		)


func update_episode(delta: float) -> void:
	world.update_environment(delta, power_on, flicker_active, rescue_active)

	# Real-time room acoustic occlusion (open balcony vs indoor room/corridor vs bathroom)
	if player.global_position.z < -2.5:
		sound.set_acoustic_zone("outdoor")
	elif player.global_position.x > 3.0:
		sound.set_acoustic_zone("backroom")
	else:
		sound.set_acoustic_zone("indoor")

	if state != "IDLE" and state != "INTRO" and state != "ENDED":
		_sim_sec += delta * 2.0
		if _sim_sec >= 60.0:
			_sim_sec -= 60.0
			_sim_minutes += 1
		var hh := (_sim_minutes / 60) % 24
		var mm := _sim_minutes % 60
		hud.set_clock("%02d:%02d WIB  |  KAMAR 304 (KEMARAU)  |  BUKTI %d/3" % [hh, mm, evidence_count])

	if state == "INTRO":
		var txt := NIGHTFALL_TEXT if _interlude_next == "nightfall" else INTRO_TEXT
		_intro_chars += delta * 38.0
		_intro_blip_acc += delta
		var count := mini(int(_intro_chars), txt.length())
		hud.show_intro(txt.substr(0, count))
		if count < txt.length() and _intro_blip_acc >= 0.085:
			_intro_blip_acc = 0.0
			sound.play_2d("sfx_text_blip", -10.0, 0.08)
		if _intro_chars > txt.length() + 90.0:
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
				_caught_reason + "\n\nTips: Matikan layar HP, sembunyi di Lemari / Kolong Kasur / Kamar Mandi, dan tahan SPASI saat dia dekat.",
				true,
				false
			)
		return

	_update_focus()

	# Slow-burn micro-scare during Act 3: subtle doorknob rattle & hallway light flicker before knocks begin!
	if state == "ACT3_VENT_AND_LOCK" and not _ep2_micro_scare_done:
		if not hud.phone_open and not hud.doc_open and not hud.dialogue_open:
			_ep2_micro_timer += delta
			if _ep2_micro_timer >= 4.2:
				_ep2_micro_scare_done = true
				flicker_active = true
				sound.play_3d(world, Vector3(1.15, 1.15, 2.55), "sfx_door_rattle", -7.5, 14.0)
				hud.trigger_glitch(0.24)
				hud.show_subtitle("Krek... gagang pintu depan barusan bergerak pelan sekali dari luar. Padahal koridor sepi.", 4.8)

	# Pause story knock timers while player is still reading Phone/Document so Dina's chat finishes naturally!
	if state == "ACT4_KNOCK_2" and _stage_timer > 0.0:
		if not hud.phone_open and not hud.doc_open and not hud.dialogue_open:
			_stage_timer -= delta
			if _stage_timer <= 0.0:
				intruder.visible = true
				intruder.global_position = Vector3(1.15, 0.0, 3.32)
				intruder.rotation_degrees.y = 180.0
				intruder.set_flashlight_on(false)
				intruder.play_anim("Idle", 0.0)
				intruder.trigger_gesture("Knock", 1.1)
				sound.play_3d(world, Vector3(1.15, 1.4, 2.55), "sfx_door_knock", 2.0, 14.0)
				_set_int("ep2_room_door", true, "Intip Lagi Lewat Lubang Intip!")
				hud.show_subtitle("TOK!! TOK!! TOK!! Ketukan makin keras... seseorang berdiri tepat di balik pintu!", 4.8)
				hud.set_objective("Intip Pintu Kamar 304 sekali lagi [E]!")
	elif state == "ACT4_RATTLE":
		if not hud.phone_open and not hud.peephole_open:
			_stage_timer -= delta
			if _stage_timer <= 0.0:
				_trigger_act5_blackout()
	elif state == "ACT5_HIDE_SURVIVE":
		_update_act5_stealth(delta)
	elif state == "ACT5_RESCUE_ARRIVED":
		if intruder.visible:
			if intruder.follow_path(3.0, delta, sound, world):
				intruder.visible = false
				intruder.set_flashlight_on(false)


func _update_act5_stealth(delta: float) -> void:
	_act5_elapsed += delta
	var hiding := not player.active_hiding_spot.is_empty()
	var dist := intruder.global_position.distance_to(player.global_position)
	var danger := clampf(1.0 - (dist - 1.2) / 5.8, 0.0, 1.0)
	hud.set_danger(danger)
	sound.set_heartbeat(danger)
	player.set_target_fov(lerpf(68.0, 57.0, danger))

	var patrol_speed := 1.48 if _act5_elapsed > 26.0 else 1.20
	var wp: Dictionary = PATROL_POINTS[_patrol_idx]
	if _patrol_pause > 0.0:
		_patrol_pause -= delta
		intruder.play_anim("LookAround", 0.22)
		intruder.face_point(wp["look"], delta, 3.4)
		if _patrol_pause <= 0.0:
			_patrol_idx = (_patrol_idx + 1) % PATROL_POINTS.size()
	else:
		if intruder.move_towards(wp["pos"], patrol_speed, delta, sound, world):
			_patrol_pause = wp["pause"]

	if _act5_elapsed > _grace_period:
		if not hiding:
			if dist < 3.5 or (hud.phone_open and dist < 5.6) or (player.noise_level > 0.7 and dist < 5.2):
				_trigger_caught("Penyusup melihatmu langsung di dalam Kamar 304!")
				return
		else:
			if hud.phone_open and dist < 4.5:
				_trigger_caught("Cahaya layar HP membuatmu ketahuan di tempat persembunyian!")
				return
			var near := dist < 3.0
			var mic_on := sound.is_mic_detection_enabled()
			var mic_lvl := sound.get_mic_noise_level() if mic_on else 0.0
			if near:
				if mic_on and mic_lvl > 0.34:
					_unheld_danger += delta * 2.2
					if _unheld_danger > 1.85:
						_trigger_caught("Mikrofon menangkap suaramu di keheningan Kamar 304!")
						return
				elif player.is_holding_breath() and _breath_stamina > 0.04:
					_breath_stamina = maxf(0.0, _breath_stamina - delta * 0.21)
					_unheld_danger = maxf(0.0, _unheld_danger - delta * 1.4)
				else:
					_unheld_danger += delta
					if _unheld_danger > 1.85:
						_trigger_caught("Dia mendengar napasmu di keheningan kamar!")
						return
			else:
				_breath_stamina = minf(1.0, _breath_stamina + delta * 0.35)
				_unheld_danger = maxf(0.0, _unheld_danger - delta * 2.0)
			hud.set_hiding_ui(true, near, _breath_stamina, mic_on, mic_lvl)
	else:
		hud.set_hiding_ui(hiding, false, _breath_stamina)

	var target_survive := 48.0 if called_pak_rt else 56.0
	if _act5_elapsed >= target_survive:
		state = "ACT5_RESCUE_ARRIVED"
		rescue_active = true
		intruder.set_path([Vector3(1.15, 0.0, 2.0), Vector3(1.15, 0.0, 3.6), Vector3(-5.8, 0.0, 3.6)])
		sound.set_heartbeat(0.0)
		hud.set_danger(0.0)
		hud.set_hiding_ui(not player.active_hiding_spot.is_empty(), false, 1.0)
		_set_int("ep2_room_door", true, "Keluar Temui Pak RT & Satpam di Koridor")
		hud.show_subtitle("Terdengar suara teriakan Pak RT & langkah satpam naik tangga! Penyusup langsung kabur!", 5.2)
		hud.set_objective("Keluar dari persembunyian dan temui Pak RT di Pintu Kamar 304!")


func _update_focus() -> void:
	focused_interactable = {}
	if not player.active_hiding_spot.is_empty():
		hud.set_prompt("[E] Keluar dari " + player.active_hiding_spot["name"])
		return
	if hud.phone_open or hud.dialogue_open or hud.peephole_open or hud.doc_open:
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
