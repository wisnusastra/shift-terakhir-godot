class_name Episode1Director
extends Node

const INTRO_TEXT := (
	"Berdasarkan kisah nyata pekerja shift malam di pinggir kota, November 2023.\n\n"
	+ "Sore itu jam 16:30 WIB, langit masih terang saat pesan Rian masuk minta tukar shift malam.\n"
	+ "Aku cuma berniat menyeduh kopi, ambil kunci motor, dan berangkat ke Jaya Mart seperti biasa...\n"
	+ "Andai aku tahu malam itu akan jadi shift terakhirku."
)

const COMMUTE_TEXT := (
	"18:45 WIB — PERJALANAN MENUJU JAYA MART\n\n"
	+ "Langit senja mulai gelap saat motor matic-ku melaju menyusuri jalan raya pinggir kota.\n"
	+ "Lampu neon biru-merah 'JAYA MART 24 JAM' sudah terlihat di ujung tikungan.\n"
	+ "Rian masih menunggu di meja kasir untuk serah terima shift..."
)

const MIDNIGHT_TEXT := (
	"00:30 WIB — TENGAH MALAM\n\n"
	+ "Rian sudah pulang sejak petang. Pelanggan makin jarang lewat dan jalan raya mulai lengang.\n"
	+ "Langit malam cerah berbintang — udara dingin masuk setiap kali pintu kaca terbuka.\n"
	+ "Waktunya beres-beres stok gudang dan mengecek pintu belakang..."
)

var world: StoreWorld
var home_world: HomeWorld
var player: PlayerController
var hud: HudManager
var sound: SoundManager

var rian: NpcActor
var hendra: NpcActor
var sari: NpcActor
var intruder: NpcActor

var in_home := false
var home_alarm_off := false
var home_drank_coffee := false
var home_took_key := false
var _interlude_next := ""

var state := "IDLE"
var power_on := true
var flicker_active := false
var police_active := false
var front_door_open := false
var front_door_locked := false
var backroom_door_open := false
var holding_box := false
var holding_trash := false
var cam4_dead := false

# Deep investigation / branching state
var evidence_count := 0
var read_logbook := false
var inspected_rear_door := false
var read_office_report := false
var took_spare_key := false
var inspected_cigarette := false
var inspected_scooter := false
var dialogue_step := 0

var interactables: Array[Dictionary] = []
var focused_interactable: Dictionary = {}

var _intro_chars := 0.0
var _intro_blip_acc := 0.0
var _sim_minutes := 0 * 60 + 30  # Starts 00:30 WIB (clear moonlit night!)
var _sim_sec := 0.0

var messages: Array[Dictionary] = []
var active_replies: Array[String] = []
var unread_chat := false
var _reply_context := ""
var _pending_doc_callback := ""

var _stage_timer := 0.0
var _micro_scare_stage := 0  # 0=armed, 1=silhouette passing front glass, 2=done
var _micro_scare_t := 0.0
var _act5_elapsed := 0.0
var _patrol_idx := 0
var _patrol_pause := 0.0
var _breath_stamina := 1.0
var _unheld_danger := 0.0
var _jumpscare_timer := 0.0
var _caught_reason := ""

const PATROL_POINTS := [
	{"pos": Vector3(1.8, 0.0, 4.2), "pause": 1.6, "look": Vector3(-2.5, 1.0, 4.7)},
	{"pos": Vector3(-1.4, 0.0, 3.8), "pause": 1.9, "look": Vector3(-4.2, 1.1, 4.8)},
	{"pos": Vector3(0.0, 0.0, 3.2), "pause": 0.25, "look": Vector3(0.0, 1.0, 1.0)},
	{"pos": Vector3(0.0, 0.0, 1.4), "pause": 1.4, "look": Vector3(1.4, 1.0, 1.5)},
	{"pos": Vector3(1.5, 0.0, 0.5), "pause": 2.3, "look": Vector3(1.5, 0.9, 1.7)},
	{"pos": Vector3(0.0, 0.0, -2.3), "pause": 0.25, "look": Vector3(-2.8, 0.9, -2.4)},
	{"pos": Vector3(-0.9, 0.0, -2.3), "pause": 3.2, "look": Vector3(-3.2, 0.8, -2.4)},
	{"pos": Vector3(0.0, 0.0, -3.9), "pause": 1.8, "look": Vector3(0.0, 1.0, -5.8)},
	{"pos": Vector3(0.0, 0.0, 1.4), "pause": 0.25, "look": Vector3(0.0, 1.0, 3.5)},
	{"pos": Vector3(0.0, 0.0, 3.3), "pause": 0.25, "look": Vector3(1.8, 1.0, 4.2)},
]


func setup(p_world: StoreWorld, p_player: PlayerController, p_hud: HudManager, p_sound: SoundManager) -> void:
	world = p_world
	player = p_player
	hud = p_hud
	sound = p_sound

	rian = NpcActor.new()
	rian.setup("mixamo:mixamo_rian.glb", "", "", false, false)
	rian.visible = false
	world.add_child(rian)

	hendra = NpcActor.new()
	hendra.setup("mixamo:mixamo_hendra.glb", "", "", false, false)
	hendra.visible = false
	world.add_child(hendra)

	sari = NpcActor.new()
	sari.setup("mixamo:mixamo_sari.glb", "", "", false, false)
	sari.visible = false
	world.add_child(sari)

	intruder = NpcActor.new()
	intruder.setup("mixamo:mixamo_stranger.glb", "", "", true, true)
	intruder.visible = false
	world.add_child(intruder)

	hud.bind_cctv_textures(world.cctv_textures)
	_register_interactables()


func _register_interactables() -> void:
	interactables = [
		# Act 0 — Daily Life at Home (HomeWorld, 16:30 WIB Afternoon!)
		{"id": "home_alarm", "pos": Vector3(-1.42, 0.72, 2.38), "label": "Matikan Jam Alarm (16:30 WIB)", "enabled": false, "dist": 2.4},
		{"id": "home_coffee", "pos": Vector3(2.75, 0.92, 0.72), "label": "Seduh & Minum Kopi Sore", "enabled": false, "dist": 2.4},
		{"id": "home_key", "pos": Vector3(-1.42, 0.85, -2.00), "label": "Ambil Kunci Motor di Meja", "enabled": false, "dist": 2.4},
		{"id": "home_door", "pos": Vector3(0.0, 1.15, -3.0), "label": "Buka Pintu Depan Rumah", "enabled": false, "dist": 2.6},
		{"id": "home_scooter", "pos": Vector3(1.65, 0.8, -6.4), "label": "Naik Motor — Berangkat ke Jaya Mart", "enabled": false, "dist": 3.0},
		# Act 1 — Evening Handover with Rian (StoreWorld, 18:45 WIB)
		{"id": "rian_talk", "pos": Vector3(-1.4, 1.25, -2.5), "label": "Ngobrol Serah Terima Shift dengan Rian", "enabled": false, "dist": 2.8},
		# Acts 2-5 — Midnight Shift, Investigation & Horror Climax
		{"id": "logbook", "pos": Vector3(-2.58, 1.08, -1.62), "label": "Baca Buku Log Shift Malam", "enabled": false, "dist": 2.4},
		{"id": "store_coffee", "pos": Vector3(-1.85, 0.92, 5.05), "label": "Minum Kopi Hangat di Gudang", "enabled": false, "dist": 2.4},
		{"id": "box_backroom", "pos": Vector3(0.25, 0.4, 4.65), "label": "Ambil Kardus Minuman", "enabled": false, "dist": 2.4},
		{"id": "rear_door_check", "pos": Vector3(2.8, 1.0, 5.75), "label": "Periksa Pintu Belakang & Ember", "enabled": false, "dist": 2.6},
		{"id": "fridge_restock", "pos": Vector3(3.0, 1.1, 1.3), "label": "Taruh Kardus di Kulkas", "enabled": false, "dist": 2.6},
		{"id": "trash_indoor", "pos": Vector3(-4.25, 0.4, 0.95), "label": "Ambil Kantong Sampah", "enabled": false, "dist": 2.4},
		{"id": "dumpster_out", "pos": Vector3(-6.2, 0.7, -8.4), "label": "Buang Sampah ke Bak Luar", "enabled": false, "dist": 2.8},
		{"id": "cig_clue", "pos": Vector3(-5.1, 0.15, -7.2), "label": "Periksa Puntung Rokok Menyala", "enabled": false, "dist": 2.5},
		{"id": "office_report", "pos": Vector3(-2.68, 0.9, 5.22), "label": "Baca Berkas Laporan CCTV Cabang Timur", "enabled": false, "dist": 2.5},
		{"id": "spare_key", "pos": Vector3(-2.12, 0.9, 5.22), "label": "Ambil Kunci Cadangan Kasir", "enabled": false, "dist": 2.5},
		{"id": "cashier_scan", "pos": Vector3(-2.45, 1.15, -2.55), "label": "Scan Barang Pelanggan", "enabled": false, "dist": 2.6},
		{"id": "cctv_monitor", "pos": Vector3(-2.52, 1.2, -3.15), "label": "Cek Monitor CCTV 4-Channel", "enabled": true, "dist": 2.5},
		{"id": "front_door", "pos": Vector3(0.0, 1.2, -5.9), "label": "Buka Pintu Depan", "enabled": true, "dist": 2.6},
		{"id": "backroom_door", "pos": Vector3(0.0, 1.2, 2.2), "label": "Buka Pintu Gudang", "enabled": true, "dist": 2.6},
		{"id": "scooter_clue", "pos": Vector3(3.2, 0.8, -9.8), "label": "Periksa Motor Gelap di Parkiran", "enabled": false, "dist": 2.9},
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


func _set_weather(weather: String) -> void:
	world.set_weather(weather)
	sound.set_weather_audio(weather)


func start_episode() -> void:
	_reset_state()
	_mount_home_world()
	state = "INTRO"
	_interlude_next = "home_start"
	_intro_chars = 0.0
	player.controls_enabled = false
	player.set_spawn(Vector3(-1.45, 0.0, 1.35), 0.25, -0.05)
	sound.start_ambience(false, "clear_night", "indoor")
	hud.show_title(false)
	hud.show_intro("")


func _mount_home_world() -> void:
	in_home = true
	world.set_env_active(false)
	world.visible = false
	world.process_mode = Node.PROCESS_MODE_DISABLED
	if home_world != null:
		home_world.queue_free()
	home_world = HomeWorld.new()
	get_parent().add_child(home_world)


func _unmount_home_world() -> void:
	in_home = false
	for id in ["home_alarm", "home_coffee", "home_key", "home_door", "home_scooter"]:
		_set_int(id, false)
	if home_world != null:
		home_world.queue_free()
		home_world = null
	world.set_env_active(true)
	world.visible = true
	world.process_mode = Node.PROCESS_MODE_INHERIT


func _reset_state() -> void:
	_unmount_home_world()
	home_alarm_off = false
	home_drank_coffee = false
	home_took_key = false
	_interlude_next = ""
	power_on = true
	flicker_active = false
	police_active = false
	front_door_open = false
	front_door_locked = false
	backroom_door_open = false
	holding_box = false
	holding_trash = false
	cam4_dead = false
	evidence_count = 0
	read_logbook = false
	inspected_rear_door = false
	read_office_report = false
	took_spare_key = false
	inspected_cigarette = false
	inspected_scooter = false
	dialogue_step = 0
	_pending_doc_callback = ""

	_sim_minutes = 16 * 60 + 30  # Starts 16:30 WIB afternoon at Home!
	_sim_sec = 0.0
	_breath_stamina = 1.0
	_unheld_danger = 0.0
	_act5_elapsed = 0.0
	_micro_scare_stage = 0
	_micro_scare_t = 0.0
	messages.clear()
	active_replies.clear()
	unread_chat = false
	_reply_context = ""

	world.set_time_of_day("night")
	world.set_weather("clear_night")
	world.set_power_on(true)
	world.set_door_open("front", false)
	world.set_door_open("backroom", false)
	world.set_door_open("rear", false)
	world.set_front_locked(false)
	world.reset_rear_bucket()
	world.restock_box_backroom.visible = true
	world.restock_box_fridge.visible = false
	world.trash_bag_indoor.visible = true
	world.counter_item_1.visible = false
	world.counter_item_2.visible = false
	world.scooter_node.visible = false
	world.police_car_node.visible = false
	world.cigarette_clue_node.visible = false
	world.spare_key_node.visible = true

	rian.visible = false
	hendra.visible = false
	sari.visible = false
	intruder.visible = false
	intruder.set_sneak_mode(false)
	intruder.set_flashlight_on(false)

	player.set_box_visible(false)
	player.set_trash_bag_visible(false)
	player.set_phone_visible(false, false)
	hud.set_phone_open(false)
	hud.hide_dialogue()
	hud.hide_document()
	hud.set_cctv_open(false, false)
	hud.hide_ending()
	hud.set_hiding_ui(false, false, 1.0)
	hud.set_danger(0.0)
	sound.set_heartbeat(0.0)
	sound.set_police_siren(false)

	for id in ["home_alarm", "home_coffee", "home_key", "home_door", "home_scooter", "rian_talk", "logbook", "store_coffee", "box_backroom", "rear_door_check", "fridge_restock", "trash_indoor", "dumpster_out", "cig_clue", "office_report", "spare_key", "cashier_scan", "scooter_clue", "cctv_monitor", "front_door", "backroom_door"]:
		_set_int(id, false)
	for spot in world.hiding_spots:
		_set_int(spot["id"], false)


func _show_interlude(next_tag: String) -> void:
	_interlude_next = next_tag
	state = "INTRO"
	_intro_chars = 0.0
	player.controls_enabled = false
	hud.set_phone_open(false)
	hud.show_intro("")


func _current_intro_text() -> String:
	if _interlude_next == "commute_done":
		return COMMUTE_TEXT
	elif _interlude_next == "midnight_start":
		return MIDNIGHT_TEXT
	return INTRO_TEXT


func skip_intro() -> void:
	if state != "INTRO":
		return
	hud.hide_intro()
	match _interlude_next:
		"commute_done":
			_begin_evening_handover()
		"midnight_start":
			_begin_midnight_act2()
		_:
			_begin_home_act0()


func _begin_home_act0() -> void:
	state = "ACT0_HOME_ROUTINE"
	_sim_minutes = 16 * 60 + 30
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_int("home_alarm", true)
	_set_int("home_coffee", true)
	_set_int("home_key", true)
	_set_int("home_door", true, "Buka Pintu Depan Rumah")
	sound.play_3d(home_world, Vector3(-1.55, 0.72, 2.35), "sfx_alarm_clock", -2.0, 12.0)
	hud.show_subtitle("16:30 WIB... Alarm sore bunyi. Matikan alarm, seduh kopi dulu, dan cek HP.", 5.2)
	_push_chat("them", "Dik!! Sori banget mendadak, ibuku masuk UGD... bisa gantiin shift malamku di Jaya Mart nanti jam 7 nggak? Aku tunggu di toko buat serah terima ya.", ["Bisa Yan, tenang aja. Aku siap-siap & ngopi dulu di rumah.", "Waduh semoga cepat sembuh Yan! Aku langsung otw bentar lagi."], "home_chat")
	hud.set_objective("Babak 1 (Sore di Rumah): Matikan alarm, minum kopi sore, dan ambil Kunci Motor di meja depan [E].")


func _begin_evening_handover() -> void:
	_unmount_home_world()
	state = "ACT1_EVENING_HANDOVER"
	_sim_minutes = 18 * 60 + 45
	world.set_time_of_day("evening")
	world.set_weather("clear_night")
	sound.start_ambience(true, "clear_night", "indoor")
	player.set_spawn(Vector3(0.0, 0.0, -7.8), 0.0, -0.02)
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	for id in ["home_alarm", "home_coffee", "home_key", "home_door", "home_scooter"]:
		_set_int(id, false)
	_set_int("front_door", true, "Buka Pintu Depan")
	_set_int("backroom_door", true, "Buka Pintu Gudang")
	_set_int("cctv_monitor", true)
	_set_int("rian_talk", true)

	rian.visible = true
	rian.global_position = Vector3(-1.35, 0.0, -2.45)
	rian.face_point(Vector3(0.0, 0.0, -5.8), 1.0, 100.0)
	rian.play_anim("Idle", 0.0)
	hud.show_subtitle("Sampai di Jaya Mart. Langit senja masih jingga... Rian sudah menunggu di dekat kasir.", 4.8)
	hud.set_objective("Babak 2 (Senja 18:45 WIB): Masuk toko dan temui Rian di Meja Kasir untuk serah terima shift [E].")


func _begin_midnight_act2() -> void:
	state = "ACT1_LOGBOOK"
	_sim_minutes = 0 * 60 + 30
	world.set_time_of_day("night")
	world.set_weather("clear_night")
	sound.start_ambience(true, "clear_night", "indoor")
	sound.set_music_theme("ep1")
	player.set_spawn(Vector3(-3.35, 0.0, -2.55), -PI * 0.5, -0.04)
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	rian.visible = false
	world.set_door_open("front", false)
	front_door_open = false
	_set_int("rian_talk", false)
	_set_int("logbook", true)
	_set_int("store_coffee", true)
	hud.show_subtitle("00:30 WIB. Malam cerah berbintang, tapi jalan raya luar kota mulai sepi. Cek Buku Log merah di meja kasir dulu.", 5.2)
	_push_chat("them", "Dik, aku udah sampai rumah sakit nih. Jangan lupa baca Buku Log merah di meja kasir ya, sama cek ember penahan pintu gudang belakang.", ["Siap aman Yan, baru mau aku baca bukunya.", "Oke Yan, fokus jaga ibu aja. Toko aman."], "act1_start")
	hud.set_objective("Babak 3 (Malam Cerah): Baca Buku Log Shift Malam di meja kasir [E].")


func _open_doc(title: String, body: String, callback := "") -> void:
	_pending_doc_callback = callback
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

	var cb := _pending_doc_callback
	_pending_doc_callback = ""
	if cb == "after_logbook":
		_set_int("box_backroom", true)
		_set_int("rear_door_check", true)
		state = "ACT1_BACKROOM"
		hud.show_subtitle("Catatan aneh soal cabang Timur... Baiklah, ke Ruang Gudang dulu buat ambil kardus & cek pintu belakang.", 4.8)
		hud.set_objective("Masuk Ruang Gudang: periksa Pintu Belakang & ambil Kardus Minuman.")
	elif cb == "after_office_report":
		hud.show_subtitle("Plat motor pelaku cabang Timur: B 4192 K.. dan selalu tanya soal toilet gudang! Ambil juga kunci cadangan di meja ini.", 5.5)
		if took_spare_key:
			_advance_to_act3_intruder()


func _push_chat(sender: String, text: String, replies: Array[String] = [], ctx := "") -> void:
	messages.append({"sender": sender, "text": text})
	active_replies = replies
	_reply_context = ctx
	if sender != "me":
		unread_chat = true
		sound.play_2d("sfx_phone_notif", -3.0)
	hud.set_phone_unread(unread_chat, "Rian (Shift Sore)")
	hud.render_phone(messages, active_replies)


func toggle_phone() -> void:
	if state in ["IDLE", "INTRO", "CAUGHT_JUMPSCARE", "ENDED"] or hud.dialogue_open or hud.cctv_open or hud.doc_open:
		return
	var next_open := not hud.phone_open
	hud.set_phone_open(next_open)
	player.set_phone_visible(next_open, not power_on)
	if next_open:
		unread_chat = false
		hud.set_phone_unread(false, "Rian (Shift Sore)")
		hud.render_phone(messages, active_replies)
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func choose_phone_reply(idx: int) -> void:
	if idx < 0 or idx >= active_replies.size():
		return
	var chosen := active_replies[idx]
	messages.append({"sender": "me", "text": chosen})
	active_replies = []
	hud.render_phone(messages, active_replies)
	sound.play_2d("sfx_phone_sent", -4.0)
	if _reply_context == "scooter_report":
		evidence_count += 1
		hud.show_subtitle("Info motor & bukti sudah dikirim ke Rian! Sekarang kunci pintu depan dan cek Monitor CCTV!", 5.0)
		_push_chat("them", "GILA DIK!! Itu ciri pelaku cabang Timur!! Aku langsung telpon kantor polisi sektor! KUNCI PINTU DEPAN & CEK CCTV SEKARANG!!")
		sound.play_vo("vo_rian_warn", -0.5)
	elif _reply_context == "act4_warning":
		hud.show_subtitle("Cek Monitor CCTV di meja kasir sekarang juga!", 4.2)
	_reply_context = ""


func choose_dialogue(idx: int) -> void:
	sound.play_2d("sfx_interact_click", -5.0)

	# Multi-step rich Fears-to-Fathom dialogues — NPC NEVER leaves until final closing line is acknowledged!
	if state == "ACT1_RIAN_DIALOGUE":
		if dialogue_step == 0:
			dialogue_step = 1
			hud.show_dialogue(
				"Rian (Shift Sore)",
				"Oh iya Dik, pintu besi belakang agak macet jadi kuganjel pakai ember cat di gudang. Nanti kalau udah jam 12 ke atas, baca Buku Log merah ya — ada info dari cabang Timur.",
				["Siap Yan, nanti aku cek semuanya. Hati-hati di jalan!", "Emang ada apa di cabang Timur Yan?"]
			)
		elif dialogue_step == 1:
			dialogue_step = 2
			hud.show_dialogue(
				"Rian (Shift Sore)",
				"Nanti kebaca lengkap kok di Buku Log merah. Makasih banyak ya Dik udah mau gantiin! Aku pamit duluan ke rumah sakit ya!",
				["Hati-hati di jalan, Yan!"]
			)
		else:
			dialogue_step = 0
			hud.hide_dialogue()
			player.controls_enabled = true
			if not DisplayServer.is_touchscreen_available():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			state = "ACT1_RIAN_LEAVE"
			rian.set_path([Vector3(0.0, 0.0, -3.5), Vector3(0.0, 0.0, -6.2), Vector3(0.0, 0.0, -10.0)])
			world.set_door_open("front", true)
			sound.play_3d(world, Vector3(0.0, 2.4, -5.8), "sfx_door_chime", -1.5)
			hud.set_objective("Rian sedang keluar toko... tunggu sebentar sebelum shift malam dimulai.")
		return

	if state == "ACT1_HENDRA_TALK":
		if dialogue_step == 0:
			dialogue_step = 1
			if idx == 0:
				hud.show_dialogue("Mas Hendra (Driver Ojol)", "Iya Mas, malam ini anginnya kering banget tapi kabut mulai turun di simpang. Oh ya, hati-hati ya Mas, denger-denger minggu lalu minimarket 2 km dari sini disatronin orang.", ["Serius Mas? Pelakunya pakai ciri apa?", "Makasih infonya Mas, semoga malam ini aman."])
			else:
				hud.show_dialogue("Mas Hendra (Driver Ojol)", "Sama-sama Mas. Cuma mau ingetin aja, tadi di perempatan gelap ada motor matic hitam parkir matiin lampu. Hati-hati ya jaga sendirian.", ["Motor matic hitam? Plat nomornya kelihatan nggak Mas?", "Siap Mas, saya kunci pintu jam 2 nanti."])
			return
		elif dialogue_step == 1:
			dialogue_step = 2
			hud.show_dialogue("Mas Hendra (Driver Ojol)", "Katanya pelakunya pura-pura belanja terus ngecek pintu belakang. Hati-hati ya Mas, saya lanjut narik dulu.", ["Siap Mas Hendra, hati-hati di jalan!"])
			return
		dialogue_step = 0
		hud.hide_dialogue()
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		player.controls_enabled = true
		state = "ACT1_HENDRA_EXIT"
		hendra.set_path([Vector3(0.0, 0.0, -3.5), Vector3(0.0, 0.0, -6.2), Vector3(0.0, 0.0, -10.0)])
		world.counter_item_1.visible = false
		world.counter_item_2.visible = false
		world.set_door_open("front", true)
		return

	if state == "ACT2_SARI_TALK":
		if dialogue_step == 0:
			dialogue_step = 1
			hud.show_dialogue("Mbak Sari (Perawat Shift Malam)", "Tangan saya sampai gemeteran Mas... waktu saya belok ke sini, motor hitam itu ikut berhenti di seberang jalan, tapi pengendaranya nggak turun. Cuma ngeliatin toko ini.", ["Tenang Mbak, tunggu sebentar di dalam dulu sambil saya cek luar.", "Mbak langsung jalan cepat ke arah pos satpam kompleks ya, hati-hati."])
			return
		elif dialogue_step == 1:
			dialogue_step = 2
			if idx == 0:
				evidence_count += 1
				hud.show_dialogue("Mbak Sari (Perawat Shift Malam)", "Makasih banyak Mas... katanya di kantor gudang ada berkas foto CCTV dari cabang Timur. Coba Mas cek deh! Saya langsung jalan ke pos satpam sekarang.", ["Baik Mbak, langsung saya cek berkasnya."])
			else:
				hud.show_dialogue("Mbak Sari (Perawat Shift Malam)", "Iya Mas saya langsung jalan cepat pulang. Mas jangan lupa cek berkas peringatan di kantor gudang ya!", ["Siap Mbak, hati-hati di jalan!"])
			return
		dialogue_step = 0
		hud.hide_dialogue()
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		player.controls_enabled = true
		state = "ACT2_SARI_EXIT"
		sari.set_path([Vector3(0.0, 0.0, -3.5), Vector3(0.0, 0.0, -6.2), Vector3(0.0, 0.0, -10.0)])
		world.counter_item_1.visible = false
		world.set_door_open("front", true)
		return

	if state == "ACT3_INTRUDER_TALK":
		if dialogue_step == 0:
			dialogue_step = 1
			hud.trigger_glitch(0.25)
			hud.show_dialogue("Pria Berjaket Gelap", "Sepi ya malam ini... mulai gerimis juga. Kamera CCTV di belakang sana masih nyala nggak Mas? Saya boleh numpang ke toilet gudang belakang sebentar?", ["Maaf Pak, area belakang khusus karyawan dan CCTV 24 jam aktif.", "Toiletnya lagi rusak Pak, di depan 300 meter ada pom bensin."])
			return
		elif dialogue_step == 1:
			dialogue_step = 2
			var closing := "...24 jam aktif ya. Menarik. Ya udah, nggak jadi beli." if idx == 0 else "...Rusak ya. Padahal saya lihat pintunya nggak dikunci tadi. Nggak jadi beli."
			hud.show_dialogue("Pria Berjaket Gelap", closing, ["..."])
			return
		dialogue_step = 0
		hud.hide_dialogue()
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		player.controls_enabled = true
		intruder.play_anim("LookAround", 0.2)
		intruder.set_path([Vector3(0.0, 0.0, -3.6), Vector3(0.0, 0.0, -7.8), Vector3(-2.6, 0.0, -7.8)])
		state = "ACT3_INTRUDER_STARE"
		world.set_door_open("front", true)
		_stage_timer = 0.6


func close_cctv() -> void:
	if not hud.cctv_open:
		return
	world.set_cctv_active(false)
	hud.set_cctv_open(false, cam4_dead)
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if state == "ACT4_CCTV_REVEAL" and cam4_dead:
		_trigger_act5_blackout()


func trigger_interact() -> void:
	if state in ["IDLE", "INTRO", "CAUGHT_JUMPSCARE", "ENDED"]:
		return
	if hud.doc_open:
		close_document()
		return
	if hud.cctv_open:
		close_cctv()
		return
	if hud.dialogue_open or hud.phone_open:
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
		"home_alarm":
			home_alarm_off = true
			_set_int("home_alarm", false)
			sound.play_2d("sfx_interact_click", -2.0)
			hud.show_subtitle("Alarm dimatikan. Seduh kopi dulu di meja dapur sebelum ambil kunci motor.", 4.0)
			_check_home_ready()

		"home_coffee":
			home_drank_coffee = true
			_set_int("home_coffee", false)
			if home_world != null:
				if home_world.coffee_mug_node != null:
					home_world.coffee_mug_node.visible = false
				if home_world.kettle_node != null:
					home_world.kettle_node.visible = false
			sound.play_2d("sfx_coffee_pour", -2.0)
			hud.show_subtitle("Menuang kopi hangat ke gelas... Sruput, lumayan bikin melek buat begadang sampai subuh.", 4.8)
			player.play_coffee_sequence(func():
				if home_world != null:
					if home_world.coffee_mug_node != null:
						home_world.coffee_mug_node.visible = true
					if home_world.kettle_node != null:
						home_world.kettle_node.visible = true
			)
			_check_home_ready()

		"home_key":
			home_took_key = true
			if home_world != null and home_world.house_key_node != null:
				home_world.house_key_node.visible = false
			_set_int("home_key", false)
			sound.play_2d("sfx_keys_jingle", -2.0)
			hud.show_subtitle("Kunci motor sudah di kantong. Tinggal buka pintu rumah & berangkat!", 4.0)
			_check_home_ready()

		"home_door":
			if home_world != null:
				var nxt := not home_world.front_door_open
				home_world.set_front_door_open(nxt)
				sound.play_3d(home_world, Vector3(0, 1.2, -3.0), "sfx_door_open", -2.0)
				_set_int("home_door", true, "Tutup Pintu Rumah" if nxt else "Buka Pintu Depan Rumah")

		"home_scooter":
			sound.play_2d("sfx_scooter_engine", -2.0)
			_show_interlude("commute_done")

		"rian_talk":
			_set_int("rian_talk", false)
			state = "ACT1_RIAN_DIALOGUE"
			dialogue_step = 0
			player.controls_enabled = false
			if not DisplayServer.is_touchscreen_available():
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			hud.show_dialogue(
				"Rian (Shift Sore)",
				"Untung banget lu bisa datang cepet Dik! Laci kasir udah gue hitung pas, stok galon aman, cuma air mineral di kulkas tinggal dikit.",
				["Santai Yan, udah biasa jaga malam. Gimana kondisi ibumu?", "Oke siap, nanti habis jam 12 langsung aku beresin."]
			)

		"store_coffee":
			_set_int("store_coffee", false)
			if world.coffee_mug_node != null:
				world.coffee_mug_node.visible = false
			sound.play_2d("sfx_coffee_pour", -2.0)
			hud.show_subtitle("Menuang kopi panas di ruang gudang... jam 1 pagi rasanya sunyi sekali di sini.", 4.5)
			player.play_coffee_sequence(func():
				if world != null and world.coffee_mug_node != null:
					world.coffee_mug_node.visible = true
			)

		"logbook":
			read_logbook = true
			_set_int("logbook", false)
			_open_doc(
				"BUKU LOG SHIFT MALAM — JAYA MART",
				"Tanggal: 14 November 2023\nPetugas Shift Sore: Rian\n\n"
				+ "- Stok air mineral kulkas menipis, 1 kardus cadangan ada di Ruang Gudang.\n"
				+ "- CATATAN PENTING: Gerendel pintu belakang gudang patah sore tadi, sementara diganjel ember cat.\n"
				+ "- PERINGATAN PUSAT: Minggu lalu Jaya Mart Cabang Timur disusupi pria berjaket gelap yang berpura-pura meminjam toilet gudang. Jangan pernah izinkan orang asing masuk ruang belakang!\n"
				+ "- Berkas laporan detail CCTV cabang Timur disimpan di meja Kantor Gudang.",
				"after_logbook"
			)

		"rear_door_check":
			inspected_rear_door = true
			_set_int("rear_door_check", false)
			# Sudden backroom steel door bang jumpscare!
			sound.play_2d("sfx_window_bang", 0.5, 0.03, "Horror")
			sound.play_2d("sfx_horror_sting", -3.0, 0.03, "Horror")
			hud.trigger_jumpscare(0.70)
			player.trigger_shake(0.55)
			hud.show_subtitle("BRAK!! Ada yang menggedor pintu besi belakang dari luar?! Gerendelnya patah, cuma diganjel ember cat!", 5.4)
			if holding_box:
				hud.set_objective("Bawa kardus air mineral ke depan Kulkas Minuman Kaca.")

		"box_backroom":
			holding_box = true
			world.restock_box_backroom.visible = false
			player.set_box_visible(true)
			_set_int("box_backroom", false)
			_set_int("fridge_restock", true)
			sound.play_2d("sfx_interact_click", -3.0)
			hud.show_subtitle("Kardus terangkat. Taruh di depan kulkas minuman kaca.", 3.6)
			hud.set_objective("Bawa kardus ke depan Kulkas Minuman Kaca.")

		"fridge_restock":
			holding_box = false
			player.set_box_visible(false)
			world.restock_box_fridge.visible = true
			_set_int("fridge_restock", false)
			_set_int("rear_door_check", false)
			sound.play_2d("sfx_interact_click", -3.0)
			hud.show_subtitle("Restock beres. Lonceng pintu berbunyi — ada pelanggan pertama.", 3.6)
			_spawn_hendra()

		"backroom_door":
			backroom_door_open = not backroom_door_open
			world.set_door_open("backroom", backroom_door_open)
			sound.play_3d(world, Vector3(0.0, 1.2, 2.2), "sfx_door_open", -3.0)
			_set_int("backroom_door", true, "Tutup Pintu Gudang" if backroom_door_open else "Buka Pintu Gudang")

		"front_door":
			if state == "ACT5_POLICE_ARRIVED":
				world.set_door_open("front", true)
				sound.play_2d("sfx_door_chime", -2.0)
				_trigger_good_ending()
				return
			if state == "ACT4_CCTV_REVEAL" and not front_door_locked:
				front_door_locked = true
				front_door_open = false
				world.set_door_open("front", false)
				world.set_front_locked(true)
				player.play_key_unlock_sequence()
				sound.play_2d("sfx_keys_jingle", -3.0)
				hud.show_subtitle("Slot bawah pintu depan sudah dikunci rapat! Sekarang cek Monitor CCTV di kasir!", 4.0)
				_set_int("front_door", true, "Pintu Depan Terkunci")
				return
			if front_door_locked:
				hud.show_subtitle("Pintu depan terkunci rapat.", 2.4)
				return
			front_door_open = not front_door_open
			world.set_door_open("front", front_door_open)
			sound.play_2d("sfx_door_chime", -5.0)
			_set_int("front_door", true, "Tutup Pintu Depan" if front_door_open else "Buka Pintu Depan")

		"cashier_scan":
			sound.play_2d("sfx_barcode_beep", -2.0)
			if state in ["ACT1_HENDRA_WAIT", "ACT2_SARI_WAIT"]:
				player.play_scan_item_sequence()
			_set_int("cashier_scan", false)
			dialogue_step = 0
			player.controls_enabled = false
			if not DisplayServer.is_touchscreen_available():
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if state == "ACT1_HENDRA_WAIT":
				state = "ACT1_HENDRA_TALK"
				hud.show_dialogue("Mas Hendra (Driver Ojol)", "Malem Mas, kopi kaleng sama mie cup ya. Jalanan luar kota malam ini sepi banget nggak kayak biasa.", ["Rp 18.000 Mas. Iya, udara kering banget malam ini.", "Rp 18.000 Mas. Ada kejadian apa di luar?"])
			elif state == "ACT2_SARI_WAIT":
				state = "ACT2_SARI_TALK"
				hud.show_dialogue("Mbak Sari (Perawat Shift Malam)", "Mas... air mineral satu ya. Boleh saya numpang berdiri di sini sebentar? Saya merasa dibuntuti motor gelap dari simpang depan.", ["Boleh Mbak, tenang dulu. Memangnya motor apa?", "Sebentar Mbak saya scan dulu, di luar memang mulai berkabut."])
			elif state == "ACT3_INTRUDER_WAIT":
				state = "ACT3_INTRUDER_TALK"
				hud.show_dialogue("Pria Berjaket Gelap", "Sendirian aja jaga malam ini, Mas? Jam berapa shift pagi datang?", ["Jam 06:00 Pak. Ada yang mau dibeli lagi?", "Saya nggak sendiri kok Pak, teman saya di belakang."])

		"trash_indoor":
			holding_trash = true
			world.trash_bag_indoor.visible = false
			player.set_trash_bag_visible(true)
			_set_int("trash_indoor", false)
			_set_int("dumpster_out", true)
			world.cigarette_clue_node.visible = true
			sound.play_2d("sfx_interact_click", -3.0)
			hud.show_subtitle("Kabut mulai turun di luar... buang sampah ke bak luar sebelah kiri parkiran.", 4.2)
			hud.set_objective("Babak 2 (Kabut & Angin): Keluar dan buang sampah ke Bak Luar kiri parkiran.")

		"dumpster_out":
			holding_trash = false
			player.set_trash_bag_visible(false)
			_set_int("dumpster_out", false)
			_set_int("cig_clue", true)
			sound.play_2d("sfx_interact_click", -2.0)
			sound.play_2d("sfx_distant_dog", -10.0, 0.05, "Ambience")
			hud.show_subtitle("Tunggu... di tanah dekat tembok samping ada bara merah puntung rokok yang masih menyala!", 5.0)
			hud.set_objective("Periksa puntung rokok menyala di dekat bak sampah luar [E].")

		"cig_clue":
			inspected_cigarette = true
			evidence_count += 1
			world.cigarette_clue_node.visible = false
			_set_int("cig_clue", false)
			sound.play_2d("sfx_vhs_static", -8.0)
			hud.trigger_glitch(0.3)
			hud.show_subtitle("Baru saja dimatikan kurang dari 2 menit lalu... seseorang berdiri mengawasi toko dari sudut gelap ini!", 5.2)
			_spawn_sari()

		"office_report":
			read_office_report = true
			evidence_count += 1
			_set_int("office_report", false)
			_open_doc(
				"LAPORAN INSIDEN CCTV — CABANG TIMUR",
				"INTERNAL JAYA MART — RAHASIA\n\n"
				+ "Kronologi 7 November 2023 pukul 01:50 WIB:\n"
				+ "1. Pelaku datang memakai jaket gelap / mantel hujan & topi rendah.\n"
				+ "2. Mengendarai motor matic hitam dengan plat belakang ditutup lakban (terbaca sebagian: B 4192 K..).\n"
				+ "3. Bertanya soal toilet gudang dan menonaktifkan panel MCB listrik sebelum menyusup lewat pintu belakang.\n\n"
				+ "INSTRUKSI: Jika melihat motor atau ciri ini, segera foto/laporkan dan kunci semua akses!",
				"after_office_report"
			)

		"spare_key":
			took_spare_key = true
			world.spare_key_node.visible = false
			_set_int("spare_key", false)
			sound.play_2d("sfx_keys_jingle", -2.0)
			hud.show_subtitle("Kunci cadangan pintu depan & gudang diamankan.", 3.5)
			if read_office_report:
				_advance_to_act3_intruder()

		"scooter_clue":
			inspected_scooter = true
			_set_int("scooter_clue", false)
			sound.play_2d("sfx_vhs_static", -5.0)
			hud.trigger_glitch(0.55)
			if read_office_report:
				_push_chat(
					"them",
					"Dik, kamu keluar parkiran ya?! Hati-hati! Ada apa di luar?",
					["Kirim foto motor B 4192 K.. dilakban! Ini pelaku cabang Timur!!", "Motor pelaku masih di luar, mesinnya masih panas! Telpon polisi Yan!"],
					"scooter_report"
				)
				hud.show_subtitle("Plat belakang dilakban hitam, angka depannya B 4192... SAMA PERSIS dengan berkas kantor! Buka HP kirim ke Rian!", 5.6)
			else:
				hud.show_subtitle("Plat nomor motor ini ditutup lakban hitam dan mesinnya masih hangat! Segera kembali masuk & cek CCTV!", 5.0)
			hud.set_objective("Kembali masuk toko, kunci Pintu Depan, dan cek Monitor CCTV 4-Channel!")

		"cctv_monitor":
			player.controls_enabled = false
			if not DisplayServer.is_touchscreen_available():
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			sound.play_2d("sfx_interact_click", -3.0)
			world.set_cctv_active(true)
			hud.set_cctv_open(true, cam4_dead)
			if state == "ACT4_CCTV_REVEAL" and not cam4_dead:
				intruder.visible = true
				intruder.global_position = Vector3(2.8, 0.0, 6.9)
				intruder.rotation_degrees.y = 180.0
				intruder.play_anim("Idle", 0.0)
				hud.show_subtitle("CAM 04 (Gang Belakang)... DIA BERDIRI TEPAT DI DEPAN PINTU GUDANG MENATAP LENSA KAMERA!!", 4.8)
				get_tree().create_timer(2.8).timeout.connect(func():
					if state == "ACT4_CCTV_REVEAL" and not cam4_dead:
						cam4_dead = true
						hud.trigger_jumpscare(0.90)
						sound.play_2d("sfx_jumpscare_slam", 0.5, 0.0, "Horror")
						sound.play_2d("sfx_vhs_static", -1.0)
						hud.set_cctv_open(true, true)
						hud.show_subtitle("CAM 04 MATI (NO SIGNAL)!! Dia baru saja merusak kamera belakang — tutup monitor sekarang!", 4.4)
				)


func _spawn_hendra() -> void:
	state = "ACT1_HENDRA_ENTER"
	hendra.visible = true
	hendra.global_position = Vector3(0.0, 0.0, -9.2)
	hendra.set_path([Vector3(0.0, 0.0, -6.2), Vector3(0.0, 0.0, -3.5), Vector3(-1.3, 0.0, -2.55)])
	world.set_door_open("front", true)
	sound.play_3d(world, Vector3(0.0, 2.4, -5.8), "sfx_door_chime", -1.0)
	hud.set_objective("Kembali ke Meja Kasir untuk melayani Mas Hendra.")


func _spawn_sari() -> void:
	state = "ACT2_SARI_ENTER"
	sari.visible = true
	sari.global_position = Vector3(0.0, 0.0, -9.2)
	sari.set_path([Vector3(0.0, 0.0, -6.2), Vector3(0.0, 0.0, -3.5), Vector3(-1.3, 0.0, -2.55)])
	world.set_door_open("front", true)
	sound.play_3d(world, Vector3(0.0, 2.4, -5.8), "sfx_door_chime", -1.0)
	hud.set_objective("Masuk kembali ke toko dan layani Mbak Sari di Meja Kasir.")


func _advance_to_act3_intruder() -> void:
	state = "ACT3_WAIT_INTRUDER"
	_stage_timer = 2.4
	_sim_minutes = 1 * 60 + 38
	_set_weather("drizzle")
	hud.show_subtitle("Gerimis tipis mulai turun membasahi kaca depan... angin dingin makin kencang.", 4.4)
	hud.set_objective("Babak 3 (Gerimis): Kembali ke Meja Kasir.")


func _spawn_intruder_visit() -> void:
	state = "ACT3_INTRUDER_ENTER"
	flicker_active = true
	world.scooter_node.visible = true
	intruder.visible = true
	intruder.set_flashlight_on(false)
	intruder.global_position = Vector3(0.0, 0.0, -9.5)
	intruder.set_path([Vector3(0.0, 0.0, -6.2), Vector3(0.0, 0.0, -3.5), Vector3(-1.35, 0.0, -2.55)])
	world.set_door_open("front", true)
	sound.play_3d(world, Vector3(0.0, 2.4, -5.8), "sfx_door_chime", -1.0)
	hud.trigger_glitch(0.42)
	hud.show_subtitle("Lampu lorong berkedip... pria berjaket gelap basah baru saja masuk.", 4.6)
	hud.set_objective("Layani pria berjaket gelap di Meja Kasir dengan tenang.")


func _trigger_act5_blackout() -> void:
	state = "ACT5_HIDE_SURVIVE"
	power_on = false
	_sim_minutes = 2 * 60 + 10
	_set_weather("storm")
	_act5_elapsed = 0.0
	_patrol_idx = 0
	_patrol_pause = 0.0
	_breath_stamina = 1.0
	_unheld_danger = 0.0

	world.set_power_on(false)
	world.set_door_open("rear", true)
	world.set_door_open("backroom", true)
	world.knock_rear_bucket_physically()
	sound.set_power_state(false, true)
	sound.play_3d(world, Vector3(2.8, 0.5, 5.5), "sfx_bucket_crash", 0.5, 22.0)
	sound.play_3d(world, Vector3(4.8, 1.6, 3.15), "sfx_power_out", 1.0, 22.0)
	hud.trigger_glitch(1.0)
	player.trigger_shake(0.8)

	for spot in world.hiding_spots:
		_set_int(spot["id"], true)

	intruder.visible = true
	intruder.global_position = Vector3(2.8, 0.0, 6.2)
	intruder.set_sneak_mode(true)
	intruder.set_flashlight_on(true, 6.6)
	intruder.play_anim("Sneak", 0.15)

	var survival_hint := "55 detik" if evidence_count >= 2 else "65 detik"
	_push_chat("them", "DIK!! CCTV MATI SEMUA! Mobil patroli lagi ngebut ke Jaya Mart (" + survival_hint + ")! MATIIN HP, JONGKOK & SEMBUNYI SEKARANG!!")
	hud.show_subtitle("BRAK!! JEGLEK!! Badai & listrik padam! Dia menyusup lewat gudang — SEMBUNYI SEKARANG!", 5.5)
	hud.set_objective("Babak 5 (Klimaks): Matikan HP, jongkok [C], dan SEMBUNYI sampai patroli polisi tiba!")


func retry_act3_checkpoint() -> void:
	hud.hide_ending()
	player.set_spawn(Vector3(-2.0, 0.0, -2.1), -PI * 0.5, -0.04)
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
	sound.set_police_siren(false)
	hud.set_danger(0.0)

	if evidence_count >= 2:
		hud.show_ending(
			"TRUE ENDING — PELAKU TERTANGKAP",
			"Berkat bukti berkas CCTV Cabang Timur, foto motor berplat lakban, dan laporan cepatmu ke Rian,\n"
			+ "dua mobil patroli langsung menutup gang belakang sebelum pelaku sempat kabur.\n\n"
			+ "Polisi menemukan linggis kecil, lakban hitam, dan tali di bagasi motornya.\n"
			+ "Bukti Terkumpul: %d/4 — Kamu menghentikan teror shift malam di sepanjang jalan raya." % evidence_count,
			false,
			true
		)
	else:
		hud.show_ending(
			"SURVIVOR ENDING — SELAMAT, PELAKU LOLOS",
			"Kamu selamat hingga mobil patroli tiba di depan Jaya Mart.\n"
			+ "Namun karena polisi tidak sempat mengepung gang belakang, pria berjaket gelap itu melarikan diri menembus hujan.\n\n"
			+ "Bukti Terkumpul: %d/4 — Keesokan paginya aku langsung resign dan tidak pernah lagi ambil shift malam." % evidence_count,
			false,
			true
		)


func _check_home_ready() -> void:
	if home_took_key:
		_set_int("home_scooter", true)
		if home_alarm_off and home_drank_coffee:
			hud.set_objective("Buka pintu rumah & naik Motor Matic di halaman untuk berangkat ke Jaya Mart [E].")
		else:
			hud.set_objective("Kunci motor sudah diambil! Boleh minum kopi dulu atau langsung keluar naik Motor [E].")


func update_episode(delta: float) -> void:
	if in_home and home_world != null:
		home_world.update_environment(delta)
		sound.set_acoustic_zone("outdoor" if player.global_position.z < -3.0 else "indoor")
	else:
		world.update_environment(delta, power_on, flicker_active, police_active)
		# Real-time indoor/outdoor acoustic occlusion based on player room location!
		var pz: float = player.global_position.z
		if pz < -6.0 or pz > 6.0:
			sound.set_acoustic_zone("outdoor")
		elif pz > 2.2:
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
		if in_home:
			hud.set_clock("%02d:%02d WIB  |  RUMAH (SORE CERAH)" % [hh, mm])
		elif world.time_of_day == "evening":
			hud.set_clock("%02d:%02d WIB  |  JAYA MART (SENJA)" % [hh, mm])
		else:
			var w_tag: String = str({"clear_night": "CERAH", "foggy_wind": "BERKABUT", "drizzle": "GERIMIS", "storm": "BADAI"}.get(world.current_weather, ""))
			hud.set_clock("%02d:%02d WIB  |  JAYA MART (%s)  |  BUKTI %d/4" % [hh, mm, w_tag, evidence_count])

	if state == "INTRO":
		var txt := _current_intro_text()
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
				_caught_reason + "\n\nTips: Matikan layar HP, sembunyi, dan tahan SPASI saat detak jantung membesar.",
				true,
				false
			)
		return

	_update_focus()

	match state:
		"ACT1_EVENING_HANDOVER":
			rian.face_point(player.global_position, delta, 4.5)
			rian.play_anim("Idle", 0.25)

		"ACT1_RIAN_DIALOGUE":
			rian.face_point(player.global_position, delta, 6.0)
			rian.play_anim("Talk", 0.22)

		"ACT1_RIAN_LEAVE":
			if rian.follow_path(1.48, delta, sound, world):
				rian.visible = false
				world.set_door_open("front", false)
				_show_interlude("midnight_start")

		"ACT1_HENDRA_ENTER":
			if hendra.follow_path(1.45, delta, sound, world):
				hendra.face_point(Vector3(-3.0, 0.0, -2.55), delta, 12.0)
				world.counter_item_1.visible = true
				world.counter_item_2.visible = true
				world.set_door_open("front", false)
				_set_int("cashier_scan", true, "Layani Mas Hendra (Kasir)")
				state = "ACT1_HENDRA_WAIT"

		"ACT1_HENDRA_WAIT":
			hendra.face_point(player.global_position, delta, 5.5)
			hendra.play_anim("Idle", 0.25)

		"ACT1_HENDRA_TALK":
			hendra.face_point(player.global_position, delta, 6.0)
			hendra.play_anim("Talk", 0.22)

		"ACT1_HENDRA_EXIT":
			if hendra.follow_path(1.55, delta, sound, world):
				hendra.visible = false
				world.set_door_open("front", false)
				state = "ACT2_TRASH"
				_sim_minutes = 1 * 60 + 5
				_set_weather("foggy_wind")
				_set_int("trash_indoor", true)
				hud.show_subtitle("Kabut malam mulai turun di jalan raya, angin kering makin terasa. Buang sampah plastik di pojok dulu.", 4.6)
				hud.set_objective("Babak 2 (Kabut & Angin): Ambil Kantong Sampah di dekat kasir lalu buang ke Bak Luar.")

		"ACT2_SARI_ENTER":
			if sari.follow_path(1.48, delta, sound, world):
				sari.face_point(Vector3(-3.0, 0.0, -2.55), delta, 12.0)
				world.counter_item_1.visible = true
				world.set_door_open("front", false)
				_set_int("cashier_scan", true, "Layani Mbak Sari (Kasir)")
				state = "ACT2_SARI_WAIT"

		"ACT2_SARI_WAIT":
			sari.face_point(player.global_position, delta, 5.5)
			sari.play_anim("Idle", 0.25)

		"ACT2_SARI_TALK":
			sari.face_point(player.global_position, delta, 6.0)
			sari.play_anim("Talk", 0.22)

		"ACT2_SARI_EXIT":
			if sari.follow_path(1.6, delta, sound, world):
				sari.visible = false
				world.set_door_open("front", false)
				state = "ACT2_OFFICE_INVESTIGATION"
				_set_int("office_report", true)
				_set_int("spare_key", true)
				hud.set_objective("Masuk Ruang Kantor Gudang: baca Berkas CCTV Cabang Timur & ambil Kunci Cadangan.")

		"ACT3_WAIT_INTRUDER":
			if not hud.phone_open and not hud.doc_open and not hud.dialogue_open:
				# Slow-burn F2F micro-scare: dark silhouette drifts silently past the front glass window then vanishes!
				if _micro_scare_stage == 0 and _stage_timer < 4.5 and player.global_position.z > -5.5:
					_micro_scare_stage = 1
					_micro_scare_t = 0.0
					intruder.visible = true
					intruder.set_flashlight_on(false)
					intruder.global_position = Vector3(-5.2, 0.0, -8.5)
					intruder.play_anim("Walk", 0.1)
					hud.trigger_glitch(0.26)
					sound.play_2d("sfx_vhs_static", -12.0)
				elif _micro_scare_stage == 1:
					_micro_scare_t += delta
					var u_ms := clampf(_micro_scare_t / 2.6, 0.0, 1.0)
					intruder.global_position = Vector3(lerpf(-5.2, 5.4, u_ms), 0.0, -8.5)
					intruder.face_point(Vector3(6.5, 0.0, -8.5), delta, 10.0)
					intruder.play_anim("Walk", 0.15)
					if u_ms >= 1.0:
						_micro_scare_stage = 2
						intruder.visible = false
						hud.show_subtitle("Tunggu... barusan ada siluet orang melintas cepat di depan kaca toko?", 4.2)
				_stage_timer -= delta
				if _stage_timer <= 0.0:
					_micro_scare_stage = 2
					_spawn_intruder_visit()

		"ACT3_INTRUDER_ENTER":
			if intruder.follow_path(1.12, delta, sound, world):
				intruder.face_point(Vector3(-3.0, 0.0, -2.55), delta, 10.0)
				world.counter_item_1.visible = true
				world.set_door_open("front", false)
				_set_int("cashier_scan", true, "Bicara dengan Pria Berjaket Gelap")
				state = "ACT3_INTRUDER_WAIT"

		"ACT3_INTRUDER_WAIT":
			intruder.face_point(player.global_position, delta, 5.0)
			intruder.play_anim("Idle", 0.25)

		"ACT3_INTRUDER_TALK":
			intruder.face_point(player.global_position, delta, 5.5)
			intruder.play_anim("Idle", 0.25)

		"ACT3_INTRUDER_STARE":
			_stage_timer -= delta
			if _stage_timer <= 0.0:
				if intruder.follow_path(1.15, delta, sound, world):
					intruder.face_point(Vector3(-2.6, 0.0, -2.5), delta, 10.0)
					world.set_door_open("front", false)
					world.counter_item_1.visible = false
					sound.play_2d("sfx_window_bang", -1.5, 0.03, "Horror")
					hud.trigger_jumpscare(0.65)
					intruder.trigger_gesture("Knock", 1.1)
					hud.show_subtitle("DUK!! Dia mengetuk kaca depan dari luar dan menatap lurus ke arah kasir sebelum menghilang!", 5.2)
					_stage_timer = 3.2
					state = "ACT3_INTRUDER_VANISH"

		"ACT3_INTRUDER_VANISH":
			_stage_timer -= delta
			if _stage_timer <= 0.0:
				if intruder.move_towards(Vector3(4.5, 0.0, -9.8), 1.5, delta, sound, world):
					intruder.visible = false
					state = "ACT4_CCTV_REVEAL"
					_sim_minutes = 1 * 60 + 55
					_set_int("scooter_clue", true)
					_set_int("front_door", true, "Kunci Slot Pintu Depan")
					_push_chat(
						"them",
						"Dik! Kalau motornya masih parkir di luar, coba cek platnya kalau berani, atau langsung KUNCI pintu depan & pantau Monitor CCTV!",
						["Aku cek motornya dulu bentar lalu kunci pintu!", "Bahaya Yan, aku langsung kunci pintu & cek CCTV!"],
						"act4_warning"
					)
					hud.set_objective("Babak 4: Periksa Motor Gelap di parkiran (opsional bukti), kunci Pintu Depan, lalu cek Monitor CCTV!")

		"ACT5_HIDE_SURVIVE":
			_update_act5_stealth(delta)

		"ACT5_POLICE_ARRIVED":
			if intruder.visible:
				if intruder.follow_path(3.1, delta, sound, world):
					intruder.visible = false
					intruder.set_flashlight_on(false)


func _update_act5_stealth(delta: float) -> void:
	_act5_elapsed += delta
	var hiding := not player.active_hiding_spot.is_empty()
	var dist := intruder.global_position.distance_to(player.global_position)
	var danger := clampf(1.0 - (dist - 1.4) / 6.8, 0.0, 1.0)
	hud.set_danger(danger)
	sound.set_heartbeat(danger)
	player.set_target_fov(lerpf(68.0, 57.0, danger))

	# Intruder sweeps store + backroom relentlessly (faster on wave 2 after 30s!)
	var patrol_speed := 1.55 if _act5_elapsed > 30.0 else 1.28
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

	if _act5_elapsed > 5.5:
		if not hiding:
			if dist < 3.7 or (hud.phone_open and dist < 6.8) or (player.noise_level > 0.7 and dist < 6.2):
				_trigger_caught("Kamu ketahuan di luar tempat persembunyian oleh penyusup!")
				return
		else:
			if hud.phone_open and dist < 5.0:
				_trigger_caught("Cahaya layar HP-mu membocorkan tempat persembunyian!")
				return
			var near := dist < 3.2
			var mic_on := sound.is_mic_detection_enabled()
			var mic_lvl := sound.get_mic_noise_level() if mic_on else 0.0
			if near:
				if mic_on and mic_lvl > 0.34:
					_unheld_danger += delta * 2.2
					if _unheld_danger > 1.85:
						_trigger_caught("Mikrofon menangkap suaramu saat penyusup lewat tepat di depanmu!")
						return
				elif player.is_holding_breath() and _breath_stamina > 0.04:
					_breath_stamina = maxf(0.0, _breath_stamina - delta * 0.21)
					_unheld_danger = maxf(0.0, _unheld_danger - delta * 1.4)
				else:
					_unheld_danger += delta
					if _unheld_danger > 1.85:
						_trigger_caught("Suara napasmu terdengar saat dia berhenti tepat di depanmu!")
						return
			else:
				_breath_stamina = minf(1.0, _breath_stamina + delta * 0.35)
				_unheld_danger = maxf(0.0, _unheld_danger - delta * 2.0)
			hud.set_hiding_ui(true, near, _breath_stamina, mic_on, mic_lvl)
	else:
		hud.set_hiding_ui(hiding, false, _breath_stamina)

	var target_survive := 54.0 if evidence_count >= 2 else 64.0
	if _act5_elapsed >= target_survive:
		state = "ACT5_POLICE_ARRIVED"
		police_active = true
		world.police_car_node.visible = true
		intruder.set_path([Vector3(0.0, 0.0, 1.4), Vector3(0.0, 0.0, 3.4), Vector3(2.8, 0.0, 4.8), Vector3(2.8, 0.0, 7.8)])
		sound.set_police_siren(true)
		sound.set_heartbeat(0.0)
		hud.set_danger(0.0)
		hud.set_hiding_ui(not player.active_hiding_spot.is_empty(), false, 1.0)
		front_door_locked = false
		_set_int("front_door", true, "Buka Pintu Depan — Temui Polisi Patroli")
		hud.show_subtitle("Cahaya rotator biru-merah menyapu kaca depan! Penyusup panik dan lari ke belakang!", 5.5)
		hud.set_objective("Keluar dari persembunyian dan buka Pintu Depan untuk menemui Polisi!")


func _update_focus() -> void:
	focused_interactable = {}
	if not player.active_hiding_spot.is_empty():
		hud.set_prompt("[E] Keluar dari " + player.active_hiding_spot["name"])
		return
	if hud.phone_open or hud.dialogue_open or hud.cctv_open or hud.doc_open:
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
