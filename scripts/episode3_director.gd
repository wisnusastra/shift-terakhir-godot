class_name Episode3Director
extends Node

# Episode 3: MENARA PANTAU 07 — HUTAN LARANGAN
# Original 5-act psychological forest lookout horror inspired by fire-lookout anthology lore.

var world: LookoutWorld
var player: PlayerController
var hud: HudManager
var sound: SoundManager

var phase := "intro"
var clock_text := "17:15 WIB"
var clues_found := 0
var has_tower_key := false
var has_camera := false
var generator_fixed := false
var camp_checked := false
var skull_checked := false
var ritual_photographed := false
var door_open := false
var flashlight_on := false

# Radio VHF conversation state (uses HUD Phone/Radio panel!)
var radio_messages: Array = []
var radio_replies: Array = []
var _radio_context := ""
var _dialogue_context := ""

# Act 5 climax state
var _climax_stage := 0  # 0=none, 1=climbing_stairs, 2=searching_cabin, 3=patrol_west_escape_window
var _climax_timer := 0.0
var _breath_stamina := 1.0
var _step_snd_timer := 0.0
var _whistle_cd := 0.0
var _ended := false
var _ep3_unlocked_tower := false
var _ep3_treeline_stage := 0  # 0=idle, 1=watching_from_treeline, 2=vanished
var _ep3_treeline_t := 0.0

var interactables: Array = []
var focused_interactable: Dictionary = {}

var spot_under_bed: Dictionary = {
	"id": "under_bed",
	"enter_pos": Vector3(1.48, 6.0, 1.25),
	"exit_pos": Vector3(0.45, 6.0, 1.25),
	"look_yaw": 1.48,
	"look_pitch": -0.04,
	"max_yaw": 0.55,
	"eye_height": 0.42,
}


func setup(w: LookoutWorld, p: PlayerController, h: HudManager, s: SoundManager) -> void:
	world = w
	player = p
	hud = h
	sound = s
	_init_interactables()


func _init_interactables() -> void:
	interactables = [
		{"id": "warung_coffee", "pos": Vector3(-3.35, 1.02, 64.2), "label": "Minum Kopi Hangat di Warung Gunung", "enabled": true, "dist": 2.8},
		{"id": "drive_truck_start", "pos": Vector3(0.2, 1.15, 61.5), "label": "Masuk Mobil 4x4 & Berkendara ke Gerbang Hutan", "enabled": true, "dist": 4.2},
		{"id": "darman_talk", "pos": Vector3(-1.55, 1.35, 25.3), "label": "Bicara dengan Pak Darman (Penjaga Gerbang)", "enabled": true, "dist": 3.2},
		{"id": "missing_poster", "pos": Vector3(-2.25, 1.55, 25.5), "label": "Baca Poster Pendaki Hilang", "enabled": true, "dist": 2.6},
		{"id": "tower_door", "pos": Vector3(2.3, 7.1, -1.0), "label": "Buka / Tutup Pintu Menara 07", "enabled": true, "dist": 2.8},
		{"id": "fire_finder_radio", "pos": Vector3(0.25, 7.05, 0.0), "label": "Cek Radio VHF & Peta Menara 07", "enabled": true, "dist": 2.6},
		{"id": "camera_pickup", "pos": Vector3(-1.62, 6.85, -0.25), "label": "Ambil Kamera 35mm (Kilat)", "enabled": false, "dist": 2.6},
		{"id": "generator_box", "pos": Vector3(-6.8, 0.65, 6.5), "label": "Nyalakan Ulang Generator Diesel", "enabled": false, "dist": 3.0},
		{"id": "camp_logbook", "pos": Vector3(0.45, 0.25, -19.4), "label": "Periksa Buku Catatan di Api Unggun", "enabled": false, "dist": 3.0},
		{"id": "skull_omen", "pos": Vector3(-0.3, 0.65, 5.2), "label": "Periksa Tengkorak Rusa & Lilin", "enabled": false, "dist": 3.0},
		{"id": "photo_ritual", "pos": Vector3(0.0, 7.2, -2.35), "label": "POTRET RITUAL DI UTARA (Kamera Kilat)", "enabled": false, "dist": 3.6},
		{"id": "hide_bed", "pos": Vector3(1.25, 6.55, 1.28), "label": "Sembunyi di Bawah Ranjang", "enabled": false, "dist": 2.8},
		{"id": "escape_pickup", "pos": Vector3(5.4, 1.1, 12.2), "label": "Masuk Mobil 4x4 & KABUR!", "enabled": false, "dist": 4.4},
	]


func start_episode() -> void:
	_ended = false
	phase = "intro"
	clues_found = 0
	has_tower_key = false
	has_camera = false
	generator_fixed = false
	camp_checked = false
	skull_checked = false
	ritual_photographed = false
	door_open = false
	flashlight_on = false
	_climax_stage = 0
	_climax_timer = 0.0
	_breath_stamina = 1.0
	_ep3_unlocked_tower = false
	_ep3_treeline_stage = 0
	_ep3_treeline_t = 0.0
	radio_messages.clear()
	radio_replies.clear()
	_radio_context = ""

	world.set_time_of_day("dusk")
	world.set_power_state(true)
	world.set_tower_door_open(false)
	world.set_pickup_headlights(false)
	world.skull_omen_group.visible = false
	world.ritual_group.visible = false
	world.stalker_cultist.visible = false
	world.stalker_torch_enabled = true
	world.camera_pickup_node.visible = true
	world.set_warung_truck_active(true)

	_init_interactables()
	player.controls_enabled = false
	player.set_driving_mode(false)
	player.set_phone_visible(false, false)
	player.set_box_visible(false)
	player.set_trash_bag_visible(false)
	player.set_camera_item_visible(false)
	player.set_flashlight(false)
	player.set_spawn(Vector3(-1.4, 0.0, 65.2), 0.72, -0.02)

	hud.show_title(false)
	hud.hide_ending()
	hud.set_driving_hud(false)
	hud.set_phone_button_label("RADIO")
	hud.set_phone_open(false)
	hud.set_phone_unread(false, "VHF Ch.07 — Bima (Menara 08)")
	hud.set_hiding_ui(false, false, 1.0)
	hud.set_danger(0.0)
	hud.show_intro(
		"EPISODE 3 — MENARA PANTAU 07: HUTAN LARANGAN\n\n" +
		"Agustus 2024 • Cagar Hutan Gunung Rangga.\n\n" +
		"Sejak era 1930-an, belasan menara pantau kayu berdiri mengawasi bekas permukiman Sungai Emas yang lenyap tanpa jejak.\n" +
		"Semua rimbawan tahu 3 aturan tak tertulis di hutan ini:\n" +
		"1. Jangan bersiul setelah matahari terbenam.\n" +
		"2. Jangan menyahut panggilan dari luar cahaya api.\n" +
		"3. Jangan melangkah lebih dari 800 meter ke Sektor Utara.\n\n" +
		"Malam ini giliranmu menjaga Menara Pantau 07..."
	)
	sound.set_music_theme("none")
	sound.start_ambience(false, "clear_night", "outdoor")
	sound.set_forest_audio(-26.0, -80.0, -80.0, -24.0)


func skip_intro() -> void:
	if phase != "intro":
		return
	hud.hide_intro()
	phase = "act0_warung"
	clock_text = "16:50 WIB"
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_hud_clock()
	hud.set_objective("Prolog (Warung Kopi Gunung): Minum kopi hangat lalu naik Mobil 4x4 menuju Pos Gerbang Selatan.")
	hud.show_subtitle("16:50 WIB — Singgah sebentar di Warung Kopi Gunung sebelum menyetir masuk ke Hutan Rangga.", 5.5)


func _update_hud_clock() -> void:
	hud.set_clock("%s  |  MENARA 07  |  BUKTI %d/3" % [clock_text, clues_found])


func _set_int(id: String, enabled: bool) -> void:
	for it in interactables:
		if it["id"] == id:
			it["enabled"] = enabled
			return


func _push_radio(sender: String, text: String, replies: Array = [], context := "") -> void:
	radio_messages.append({"sender": sender, "text": text})
	if replies.size() > 0:
		radio_replies = replies
		_radio_context = context
	elif context != "":
		radio_replies = []
		_radio_context = ""
	hud.render_phone(radio_messages, radio_replies)
	if sender == "them":
		sound.play_2d("sfx_radio_squelch", -5.5, 0.04)
		if not hud.phone_open:
			hud.set_phone_unread(true, "VHF Ch.07 — Bima (Menara 08)")


func toggle_phone() -> void:
	if phase == "intro" or _ended or hud.dialogue_open or hud.doc_open:
		return
	var will_open := not hud.phone_open
	hud.set_phone_open(will_open)
	if will_open:
		hud.set_phone_unread(false, "VHF Ch.07 — Bima (Menara 08)")
		hud.render_phone(radio_messages, radio_replies)
		sound.play_2d("sfx_radio_squelch", -8.0, 0.05)
	player.set_walkie_visible(will_open)
	player.controls_enabled = not will_open
	if will_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func choose_phone_reply(idx: int) -> void:
	if idx < 0 or idx >= radio_replies.size():
		return
	var chosen: String = radio_replies[idx]
	radio_replies = []
	_push_radio("me", chosen)
	sound.play_2d("sfx_radio_squelch", -7.5, 0.04)
	var ctx := _radio_context
	_radio_context = ""

	if ctx == "bima_checkin":
		_push_radio("them", "Mantap Dim! Kalau butuh dokumen titik api, ambil kamera 35mm di meja barat kabin. Santai dulu sampai gelap — ganti.")
		_set_int("camera_pickup", true)
		hud.set_objective("Babak 1: Ambil Kamera 35mm (Kilat) di meja barat dalam kabin Menara 07.")
	elif ctx == "bima_smoke":
		_push_radio("them", "Hati-hati di bawah Dim! Senter otomatis nyala kalau keluar kabin. Nyalakan generator dulu baru cek api unggun di Sektor Utara — ganti.")
		hud.set_objective("Babak 2: Turun ke Gudang Generator (Barat Menara) lalu periksa Api Unggun Sektor Utara.")
	elif ctx == "bima_ritual":
		_push_radio("them", "Jangan turun!! Ambil foto mereka dari jendela Utara Menara 07 sebagai bukti buat Pos Induk! Pelan-pelan — ganti.")
		_set_int("photo_ritual", true)
		hud.set_objective("Babak 4: Arahkan kamera ke Jendela Utara Menara 07 & POTRET RITUAL [E]!")


func choose_dialogue(idx: int) -> void:
	if _dialogue_context == "darman":
		_dialogue_context = "darman_close"
		has_tower_key = true
		sound.play_2d("sfx_keys_jingle", -5.0, 0.05)
		sound.play_vo("vo_darman_warn", -0.5)
		_set_int("darman_talk", false)
		var reply := "Bagus. Ingat 3 aturan hutan: jangan bersiul malam, jangan sahuti suara di luar cahaya api, dan jangan lewat 800 meter ke Sektor Utara!" if idx == 0 else "Dua pendaki hilang bulan lalu karena penasaran ke Sungai Emas. Ingat 3 aturan hutan — langsung naik ke Menara 07 sebelum gelap!"
		hud.show_dialogue("Pak Darman (Penjaga Gerbang Selatan)", reply, ["Siap Pak Darman, saya langsung ke Menara 07."])
		return
	elif _dialogue_context == "darman_close":
		_dialogue_context = ""
		hud.hide_dialogue()
		player.controls_enabled = true
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hud.set_objective("Babak 1: Jalan ke Menara Pantau 07, naik tangga ke kabin, lalu cek Radio VHF.")
		hud.show_subtitle("Kunci Menara 07 di tangan. Jalan lurus mengikuti jalur tanah menuju Menara Pantau 07.", 4.5)
		return
	hud.hide_dialogue()
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func close_document() -> void:
	if not hud.doc_open:
		return
	hud.hide_document()
	player.controls_enabled = true
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if phase == "act2_camp_read":
		# Spine-chilling whistle + sudden cultist flash jumpscare right after reading the camper's journal!
		phase = "act3_return_tower"
		clock_text = "00:55 WIB"
		_update_hud_clock()
		sound.play_2d("sfx_forest_whistle", -1.5, 0.02)
		sound.play_2d("sfx_jumpscare_slam", -1.0, 0.02, "Horror")
		sound.play_vo("vo_bima_whistle", 0.0)
		hud.trigger_jumpscare(0.88)
		player.trigger_shake(0.55)
		world.skull_omen_group.visible = true
		_set_int("skull_omen", true)
		_push_radio("them", "DIMAS!! AKU DENGER SIULAN ITU DI RADIO! JANGAN DIJAWAB! LARI BALIK KE MENARA 07 SEKARANG!!")
		hud.set_objective("Babak 3: Ada yang bersiul di hutan! Lari kembali ke Menara Pantau 07!")
		hud.show_subtitle("Siulan 3 nada menggema dari balik pepohonan Utara... aku harus kembali ke Menara 07 SEKARANG!", 6.0)


func trigger_interact() -> void:
	if phase == "intro" or _ended or hud.phone_open or hud.dialogue_open or hud.doc_open:
		return

	# Exiting under-bed hiding spot during escape window!
	if not player.active_hiding_spot.is_empty():
		if _climax_stage == 2:
			hud.show_subtitle("Jangan keluar dulu! Sosok berjubah itu masih berdiri tepat di dalam kabin!", 3.2)
			return
		player.exit_hiding_spot()
		hud.set_hiding_ui(false, false, 1.0)
		hud.show_subtitle("Dia keluar ke balkon! Lari turun tangga ke Mobil 4x4 SEKARANG!", 4.5)
		return

	if focused_interactable.is_empty():
		return

	var id: String = focused_interactable["id"]
	match id:
		"warung_coffee":
			_set_int("warung_coffee", false)
			sound.play_2d("sfx_coffee_pour", -2.0)
			player.play_coffee_sequence()
			hud.show_subtitle("Menuang kopi tubruk hangat... Penjaga warung tadi berbisik soal 2 pendaki yang belum turun dari Sektor Utara.", 5.6)
			hud.set_objective("Prolog: Naik Mobil 4x4 Ranger di depan warung & berkendara ke Pos Gerbang Selatan [E].")

		"drive_truck_start":
			_set_int("drive_truck_start", false)
			_set_int("warung_coffee", false)
			phase = "act0_driving"
			world.set_warung_truck_active(false)
			player.set_spawn(Vector3(0.0, 0.0, 60.5), 0.0, -0.02)
			player.set_driving_mode(true)
			sound.set_truck_engine(true, 1.0)
			hud.set_driving_hud(true, 0.0, 31.0)
			hud.set_objective("Prolog: Kemudikan Mobil 4x4 lurus menyusuri jalan hutan menuju Pos Gerbang Selatan!")
			hud.show_subtitle("Mesin 4x4 menyala... tekan W / dorong Joystick Kiri maju untuk berkendara ke Pos Gerbang Selatan.", 5.5)

		"darman_talk":
			_dialogue_context = "darman"
			player.controls_enabled = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			hud.show_dialogue(
				"Pak Darman (Penjaga Gerbang Selatan)",
				"Sore, Mas Dimas. Ini kunci Menara Pantau 07. Mobil 4x4-mu sudah kuparkir di pinggir jalur dekat menara. Satu pesan penting: jangan pernah melangkah ke Sektor Utara lewat bekas kemah Sungai Emas setelah gelap.",
				[
					"Siap Pak Darman, saya patuhi aturan hutan.",
					"Memangnya kenapa dengan bekas kemah Sungai Emas, Pak?"
				]
			)

		"missing_poster":
			sound.play_2d("sfx_paper_rustle", -5.0, 0.05)
			clues_found = mini(3, clues_found + 1)
			_set_int("missing_poster", false)
			_update_hud_clock()
			player.controls_enabled = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			hud.show_document(
				"ORANG HILANG — SEKTOR UTARA GUNUNG RANGGA",
				"DICARI: Raka Pratama (23) & Nadia Putri (21)\nTerakhir terlihat: 14 Juli 2024 menuju jalur Sungai Emas.\n\n" +
				"Tenda ditemukan berdiri dengan api unggun masih hangat dan selimut tertinggal, namun keduanya lenyap tanpa jejak.\n" +
				"Warga sekitar melaporkan cahaya obor dan suara siulan berulang dari arah Bukit Tua setiap tengah malam."
			)

		"tower_door":
			if not has_tower_key:
				sound.play_2d("sfx_door_rattle", -4.0, 0.04)
				hud.show_subtitle("Pintu Menara 07 terkunci! Ambil kunci dulu dari Pak Darman di Pos Gerbang Selatan.", 4.5)
				return
			if not _ep3_unlocked_tower:
				_ep3_unlocked_tower = true
				sound.play_2d("sfx_keys_jingle", -2.5, 0.04)
				player.play_key_unlock_sequence()
			door_open = not door_open
			world.set_tower_door_open(door_open)
			sound.play_2d("sfx_door_open", -5.0, 0.05)
			if phase == "act3_return_tower" and not door_open and player.global_position.y > 5.0 and player.global_position.length() < 3.2:
				_trigger_act4_ritual()

		"fire_finder_radio":
			sound.play_2d("sfx_radio_squelch", -5.0, 0.04)
			if phase == "act1_gate":
				phase = "act1_radio_done"
				_push_radio(
					"them",
					"Menara 08 ke Menara 07, masuk Dimas! Gimana posisi di atas? Angin sore ini tenang banget ya.",
					[
						"Monitor Bima, aku sudah di atas Menara 07. Aman terkendali.",
						"Baru sampai Bim. Pak Darman tadi cerita soal pendaki hilang di Utara..."
					],
					"bima_checkin"
				)
				hud.show_subtitle("Panggilan Radio VHF dari Bima (Menara 08)! Buka RADIO [TAB / P / Tombol RADIO] untuk membalas.", 5.5)
			elif phase == "act3_return_tower":
				_trigger_act4_ritual()
			else:
				toggle_phone()

		"camera_pickup":
			has_camera = true
			world.camera_pickup_node.visible = false
			_set_int("camera_pickup", false)
			player.set_camera_item_visible(true)
			sound.play_2d("sfx_interact_click", -5.0, 0.05)
			# Transition smoothly into Night + Generator Failure + Smoke in North Sector!
			phase = "act2_night_outage"
			clock_text = "21:40 WIB"
			world.set_time_of_day("night")
			world.set_power_state(false)
			flashlight_on = true
			player.set_flashlight(true, 4.4)
			sound.play_2d("sfx_power_out", -3.0, 0.03)
			sound.set_weather_audio("foggy_wind")
			sound.set_forest_audio(-18.0, -80.0, -24.0, -80.0)
			hud.trigger_glitch(0.45)
			_update_hud_clock()
			_set_int("generator_box", true)
			_set_int("camp_logbook", true)
			_push_radio(
				"them",
				"Dimas!! Lampu menaramu mati mendadak?! Sekalian, sensor asapku deteksi api unggun di Sektor Utara — Sungai Emas! Tolong turun nyalakan generator lalu cek perkemahan Utara.",
				[
					"Oke Bim, aku turun nyalakan generator dulu terus cek ke Utara.",
					"Serius harus ke Sektor Utara malam-malam? Pak Darman melarang..."
				],
				"bima_smoke"
			)
			sound.play_vo("vo_bima_smoke", -0.5)
			hud.set_objective("Babak 2: Listrik mati! Turun ke Gudang Generator (Barat Menara) lalu cek Api Unggun Utara.")
			hud.show_subtitle("21:40 WIB — Generator bawah padam! Senter menyala otomatis. Buka RADIO untuk balas Bima.", 6.0)

		"generator_box":
			generator_fixed = true
			_set_int("generator_box", false)
			world.set_power_state(true)
			sound.play_2d("sfx_interact_click", -4.0, 0.04)
			sound.set_forest_audio(-18.0, -80.0, -22.0, -18.0)
			hud.show_subtitle("Generator diesel kembali menderu! Lampu Menara 07 menyala. Sekarang cek api unggun di Sektor Utara.", 5.5)
			hud.set_objective("Babak 2: Ikuti jalur tanah ke Sektor Utara (Perkemahan Sungai Emas) & periksa api unggun.")

		"camp_logbook":
			camp_checked = true
			_set_int("camp_logbook", false)
			clues_found = mini(3, clues_found + 1)
			_update_hud_clock()
			sound.play_2d("sfx_paper_rustle", -4.0, 0.05)
			phase = "act2_camp_read"
			player.controls_enabled = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			hud.show_document(
				"CATATAN PENDAKI (TERTINGGAL DEKAT API UNGGUN)",
				"\"14 Juli — 00:40 WIB.\n" +
				"Kami dengar seseorang bersiul dari pinggir sungai... suaranya meniru manusia tapi nadanya sama persis diulang-ulang.\n" +
				"Waktu Nadia menoleh ke Bukit Tua di utara kemah ini, ada empat orang berjubah merah gelap memakai topeng tulang rusa mengelilingi altar api.\n" +
				"Mereka melihat senter kami. Kami harus tinggalkan tenda SEKARANG—\""
			)

		"skull_omen":
			skull_checked = true
			_set_int("skull_omen", false)
			clues_found = mini(3, clues_found + 1)
			_update_hud_clock()
			sound.play_2d("sfx_horror_sting", -5.0, 0.04)
			hud.trigger_glitch(0.55)
			hud.show_subtitle("Tengkorak rusa dan lilin menyala diletakkan tepat di bawah tanggaku?! Cepat naik & kunci pintu Menara 07!", 5.5)
			hud.set_objective("Babak 3: Naik ke kabin Menara Pantau 07, tutup pintu, lalu cek Jendela Utara!")

		"photo_ritual":
			ritual_photographed = true
			_set_int("photo_ritual", false)
			# THE ICONIC CAMERA FLASH GIVEAWAY!!
			sound.play_2d("sfx_camera_flash", -1.5, 0.02)
			hud.trigger_camera_flash()
			player.trigger_camera_strobe()
			player.trigger_shake(0.32)
			world.snap_cultists_toward_tower()
			_begin_act5_siege()

		"hide_bed":
			if _climax_stage == 0:
				return
			player.set_flashlight(false)
			player.set_camera_item_visible(false)
			player.set_walkie_visible(false)
			player.set_binoculars_zoom(false)
			player.enter_hiding_spot(spot_under_bed)
			hud.set_hiding_ui(true, true, _breath_stamina)
			hud.show_subtitle("Tahan napas [SPASI / TAHAN NAPAS]! Langkah kaki berat menaiki tangga kayu Menara 07...", 5.0)

		"escape_pickup":
			_trigger_ending(true)


func _trigger_act4_ritual() -> void:
	if phase == "act4_ritual" or phase == "act5_siege":
		return
	phase = "act4_ritual"
	clock_text = "01:20 WIB"
	_update_hud_clock()
	world.set_time_of_day("ritual")
	world.ritual_group.visible = true
	sound.set_forest_audio(-14.0, -10.0, -24.0, -22.0)
	_set_int("photo_ritual", true)
	_push_radio(
		"them",
		"DIMAS!! LIHAT JENDELA UTARA MENARAMU SEKARANG!! Api besar di Bukit Tua — ADA EMPAT ORANG BERJUBAH DI SANA!!",
		[
			"Aku lihat mereka! Mereka melingkari altar api! Aku foto pakai kamera 35mm!",
			"Astaga Bima... mereka pakai topeng tulang rusa! Panggil polisi sekarang!"
		],
		"bima_ritual"
	)
	hud.set_objective("Babak 4: Lihat ke Jendela Utara Menara 07 & POTRET RITUAL [E] dengan Kamera 35mm!")
	hud.show_subtitle("Api merah menyala di Bukit Tua Utara... 4 sosok berjubah mengelilingi altar! Potret dari Jendela Utara [E]!", 6.5)


func _begin_act5_siege() -> void:
	phase = "act5_siege"
	clock_text = "01:28 WIB"
	_update_hud_clock()
	_climax_stage = 1
	_climax_timer = 11.5
	_breath_stamina = 1.0
	_step_snd_timer = 0.6
	_set_int("hide_bed", true)
	_set_int("escape_pickup", false)

	_ep3_treeline_stage = 2
	world.stalker_torch_enabled = true
	world.stalker_cultist.visible = true
	world.stalker_cultist.position = Vector3(-2.2, 0.0, 7.2)
	world.play_stalker_anim("Walk")
	sound.set_heartbeat(0.75)
	sound.set_forest_audio(-12.0, -7.5, -80.0, -28.0)
	sound.play_vo("vo_bima_flash", 0.5)
	hud.set_danger(0.65)
	_push_radio("them", "FLASH KAMERAMU MENYALA!! SEMUANYA MENOLEH KE MENARAMU!! SATU ORANG LARI NAIK TANGGA! SEMBUNYI DI BAWAH RANJANG SEKARANG!!")
	hud.set_objective("Babak 5: SEMBUNYI DI BAWAH RANJANG [E] SEBELUM KULTIS NAIK KE KABIN! (11 detik)")
	hud.show_subtitle("SIAL, KILAT KAMERANYA TERANG BANGET! Mereka semua menatap ke sini — SEMBUNYI DI BAWAH RANJANG!", 6.0)


func retry_act3_checkpoint() -> void:
	_ended = false
	hud.hide_ending()
	hud.set_phone_open(false)
	world.set_time_of_day("ritual")
	world.ritual_group.visible = true
	world.set_tower_door_open(false)
	door_open = false
	player.controls_enabled = true
	player.set_spawn(Vector3(0.0, 6.0, -1.2), PI, -0.05)
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_begin_act5_siege()


func update_episode(delta: float) -> void:
	world.update_environment(delta)
	if phase == "intro" or _ended:
		return

	# Playable 4x4 Ranger Driving Segment (Warung Kopi Gunung -> Pos Gerbang Selatan!)
	if phase == "act0_driving":
		var dist_to_gate := maxf(0.0, player.global_position.z - 29.2)
		var kmh := absf(player.drive_speed) * 4.8
		sound.set_truck_engine(true, 0.92 + clampf(absf(player.drive_speed) / 14.0, 0.0, 0.45))
		hud.set_driving_hud(true, kmh, dist_to_gate)
		if player.global_position.z <= 29.5:
			# Smoothly arrive & park at Pos Gerbang Selatan!
			player.set_driving_mode(false)
			sound.set_truck_engine(false)
			hud.set_driving_hud(false)
			phase = "act1_gate"
			clock_text = "17:15 WIB"
			_update_hud_clock()
			player.set_spawn(Vector3(0.2, 0.0, 29.0), 0.0, -0.02)
			hud.set_objective("Babak 1: Temui Pak Darman di Pos Gerbang Selatan untuk ambil Kunci Menara 07.")
			hud.show_subtitle("Sampai di Pos Gerbang Selatan! Pak Darman sudah menunggu di depan pos kayu.", 5.2)
		return

	# Dynamic acoustic zone & automatic flashlight when stepping outdoors at night!
	var inside_cabin := player.global_position.y > 5.2 and absf(player.global_position.x) < 2.3 and absf(player.global_position.z) < 2.3
	sound.set_acoustic_zone("indoor" if inside_cabin else "outdoor")
	if phase in ["act2_night_outage", "act3_return_tower", "act4_ritual"]:
		player.set_flashlight(not inside_cabin or not generator_fixed, 4.6)

	# Slow-burn treeline micro-scare: lone motionless robed figure at North treeline while player is in cabin!
	if phase in ["act1_radio_done", "act2_night_outage"]:
		if _ep3_treeline_stage == 0 and inside_cabin:
			_ep3_treeline_stage = 1
			_ep3_treeline_t = 0.0
			world.stalker_torch_enabled = false
			if world.stalker_torch_light != null:
				world.stalker_torch_light.light_energy = 0.0
			world.stalker_cultist.visible = true
			world.stalker_cultist.position = Vector3(3.2, 0.0, -17.5)
			world.stalker_cultist.rotation_degrees.y = 0.0
			world.play_stalker_anim("Idle")
		elif _ep3_treeline_stage == 1:
			if not inside_cabin:
				_ep3_treeline_stage = 2
				world.stalker_cultist.visible = false
				world.stalker_torch_enabled = true
			else:
				var look_dir := (Vector3(3.2, 1.5, -17.5) - player.camera.global_position).normalized()
				var cam_fwd := -player.camera.global_transform.basis.z
				if cam_fwd.dot(look_dir) > 0.72:
					_ep3_treeline_t += delta
					if _ep3_treeline_t >= 0.85:
						_ep3_treeline_stage = 2
						world.stalker_cultist.visible = false
						world.stalker_torch_enabled = true
						hud.trigger_glitch(0.30)
						sound.play_2d("sfx_forest_whistle", -12.0, 0.03)
						hud.show_subtitle("Tunggu... barusan ada sosok berjubah berdiri diam di tepi hutan Utara?! Begitu dilihat langsung hilang...", 5.2)

	# Auto-trigger Act 4 once player climbs back into Menara 07 in Act 3!
	if phase == "act3_return_tower" and inside_cabin:
		_trigger_act4_ritual()

	# Ambient occasional forest whistle in Act 2/3 when outdoors
	if phase in ["act2_night_outage", "act3_return_tower"] and not inside_cabin:
		_whistle_cd -= delta
		if _whistle_cd <= 0.0:
			_whistle_cd = randf_range(26.0, 42.0)
			if camp_checked:
				sound.play_2d("sfx_forest_whistle", -11.0, 0.03)

	# Update Act 5 Siege Stalker Cultist AI & Breath Minigame!
	if phase == "act5_siege":
		_update_climax_siege(delta)

	_update_focus_prompt()


func _update_climax_siege(delta: float) -> void:
	_climax_timer -= delta
	_step_snd_timer -= delta

	if _climax_stage == 1:
		# Stage 1: Cultist climbs stairs (Flight 1 -> Mid-landing -> Flight 2 -> Cabin door!)
		var prog := clampf(1.0 - (_climax_timer / 11.5), 0.0, 1.0)
		var pos: Vector3
		if prog < 0.40:
			pos = Vector3(-2.2, 0.0, 7.2).lerp(Vector3(-2.2, 3.0, 2.7), prog / 0.40)
		elif prog < 0.62:
			pos = Vector3(-2.2, 3.0, 2.95).lerp(Vector3(2.95, 3.0, 2.7), (prog - 0.40) / 0.22)
		else:
			pos = Vector3(2.95, 3.0, 2.7).lerp(Vector3(2.95, 6.0, -1.0), (prog - 0.62) / 0.38)
		world.stalker_cultist.position = pos
		world.play_stalker_anim("Walk")
		if _step_snd_timer <= 0.0:
			_step_snd_timer = 0.56
			sound.play_2d("sfx_footstep_wood", lerpf(-13.0, -2.5, prog), 0.08)

		if _climax_timer <= 0.0:
			# Cultist slams open the tower door with a visceral jumpscare!
			door_open = true
			world.set_tower_door_open(true)
			sound.play_2d("sfx_window_bang", 1.5, 0.02, "Horror")
			sound.play_2d("sfx_jumpscare_slam", 1.0, 0.0, "Horror")
			sound.play_2d("sfx_door_open", -2.0, 0.04)
			hud.trigger_jumpscare(0.95)
			player.trigger_shake(0.65)
			if player.active_hiding_spot.is_empty():
				_trigger_ending(false)
				return
			_climax_stage = 2
			_climax_timer = 9.5
			sound.set_heartbeat(1.0)
			hud.set_danger(0.95)
			hud.set_objective("Babak 5: TAHAN NAPAS [SPASI / TAHAN NAPAS]! Kultis sedang memeriksa kabin!")

	elif _climax_stage == 2:
		# Stage 2: Cultist stalks inside Menara 07 cabin right beside the bunk bed!
		var u := clampf(1.0 - (_climax_timer / 9.5), 0.0, 1.0)
		if u < 0.45:
			world.stalker_cultist.position = Vector3(2.6, 6.0, -1.0).lerp(Vector3(0.45, 6.0, 0.95), u / 0.45)
			world.stalker_cultist.rotation_degrees.y = -40.0
			world.play_stalker_anim("Walk")
		elif u < 0.78:
			world.stalker_cultist.position = Vector3(0.45, 6.0, 0.95)
			world.stalker_cultist.rotation_degrees.y = 85.0 + sin(u * 14.0) * 18.0
			world.play_stalker_anim("Idle")
		else:
			world.stalker_cultist.position = Vector3(0.45, 6.0, 0.95).lerp(Vector3(-2.9, 6.0, -2.8), (u - 0.78) / 0.22)
			world.stalker_cultist.rotation_degrees.y = -135.0
			world.play_stalker_anim("Walk")

		if _step_snd_timer <= 0.0 and (u < 0.45 or u > 0.78):
			_step_snd_timer = 0.65
			sound.play_2d("sfx_footstep_wood", -2.5, 0.06)

		var holding := player.is_holding_breath()
		var mic_on := sound.is_mic_detection_enabled()
		var mic_lvl := sound.get_mic_noise_level() if mic_on else 0.0
		if mic_on and mic_lvl > 0.34 and u > 0.35 and u < 0.80:
			_breath_stamina = maxf(0.0, _breath_stamina - delta * 0.72)
		elif holding:
			_breath_stamina = maxf(0.0, _breath_stamina - delta * 0.14)
		else:
			_breath_stamina = minf(1.0, _breath_stamina + delta * 0.22)
			# If player doesn't hold breath when cultist pauses right next to bed -> caught!
			if u > 0.46 and u < 0.74:
				_breath_stamina -= delta * 0.42
		hud.set_hiding_ui(true, true, _breath_stamina, mic_on, mic_lvl)
		if _breath_stamina <= 0.02:
			_trigger_ending(false)
			return

		if _climax_timer <= 0.0:
			# Stage 3: Cultist goes out to West catwalk -> ESCAPE WINDOW OPEN!!
			_climax_stage = 3
			_climax_timer = 26.0
			world.stalker_cultist.position = Vector3(-2.95, 6.0, 0.0)
			world.play_stalker_anim("Idle")
			_set_int("escape_pickup", true)
			world.set_pickup_headlights(true)
			sound.set_heartbeat(0.55)
			hud.set_danger(0.45)
			hud.set_hiding_ui(true, false, 1.0)
			hud.set_objective("Babak 5: Dia di balkon Barat! KELUAR [E], lari turun tangga ke Mobil 4x4 & KABUR!")
			hud.show_subtitle("Kultis itu keluar mengecek balkon Barat! Tekan [E / INTERAKSI] keluar ranjang & lari ke Mobil 4x4!", 6.0)

	elif _climax_stage == 3:
		# Escape sprint countdown to Ranger Pickup!
		if _climax_timer <= 0.0:
			_trigger_ending(false)


func _update_focus_prompt() -> void:
	focused_interactable = {}
	if not player.active_hiding_spot.is_empty():
		if _climax_stage == 3:
			hud.set_prompt("[E / INTERAKSI] Keluar dari Bawah Ranjang & Lari ke Mobil 4x4!")
		else:
			hud.set_prompt("Bersembunyi di Bawah Ranjang — Tahan [SPASI / TAHAN NAPAS]")
		return

	if hud.phone_open or hud.dialogue_open or hud.doc_open:
		hud.set_prompt("")
		return

	var cam_pos := player.camera.global_position
	var cam_fwd := -player.camera.global_transform.basis.z
	var best_score := 999.0
	for it in interactables:
		if not it["enabled"]:
			continue
		var d := cam_pos.distance_to(it["pos"])
		if d > float(it["dist"]):
			continue
		var dir: Vector3 = (it["pos"] - cam_pos).normalized()
		var dot := cam_fwd.dot(dir)
		if dot < 0.45:
			continue
		var score := d - dot * 1.15
		if score < best_score:
			best_score = score
			focused_interactable = it

	if not focused_interactable.is_empty():
		var key_lbl := "[INTERAKSI] " if hud.touch_enabled else "[E] "
		hud.set_prompt(key_lbl + str(focused_interactable["label"]))
	else:
		hud.set_prompt("")


func _trigger_ending(escaped: bool) -> void:
	_ended = true
	player.controls_enabled = false
	player.set_flashlight(false)
	player.set_camera_item_visible(false)
	player.set_walkie_visible(false)
	player.set_binoculars_zoom(false)
	hud.set_hiding_ui(false, false, 1.0)
	hud.set_phone_open(false)
	hud.set_prompt("")
	sound.set_heartbeat(0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if escaped:
		sound.play_2d("sfx_car_passby", -3.0, 0.03)
		sound.set_forest_audio(-80.0, -80.0, -80.0, -80.0)
		hud.set_danger(0.0)
		if clues_found >= 3 and ritual_photographed:
			hud.show_ending(
				"TRUE ENDING — BUKTI ROLL FILM 35MM",
				"Kamu tancap gas meninggalkan Menara Pantau 07 menembus kabut Gunung Rangga.\n\n" +
				"Keesokan paginya polisi kehutanan menyisir Bukit Tua dan Sungai Emas: tidak ada altar, tidak ada abu api, bahkan Pak Darman tak pernah tercatat bertugas di Pos Gerbang Selatan.\n\n" +
				"Namun saat roll film 35mm dicuci, satu foto buram memperlihatkan empat sosok berjubah bertopeng tulang rusa berdiri menatap lurus ke arah lensa — bersama seluruh catatan pendaki yang kamu selamatkan (Bukti 3/3).",
				false,
				true
			)
		else:
			hud.show_ending(
				"SURVIVOR ENDING — LOLOS DARI HUTAN LARANGAN",
				"Kamu berhasil memacu Mobil 4x4 keluar dari Cagar Hutan Gunung Rangga sebelum fajar.\n\n" +
				"Esok harinya tim patroli tidak menemukan jejak apa pun di Sektor Utara. Pos Induk menganggap laporanmu hanya halusinasi kelelahan shift malam (Bukti %d/3).\n\n" % clues_found +
				"Bima meminta pindah tugas dari Menara 08 keesokan harinya — dan tak pernah menyebut nama Gunung Rangga lagi.",
				false,
				true
			)
	else:
		sound.play_2d("sfx_horror_sting", -1.0, 0.02)
		hud.trigger_glitch(1.0)
		hud.show_ending(
			"TERTANGKAP DI MENARA PANTAU 07",
			"Cahaya obor menyala tepat di depan wajahmu. Suara siulan 3 nada menjadi hal terakhir yang terdengar dari Menara Pantau 07.\n\n" +
			"Esok paginya menara ditemukan kosong dengan pintu terbuka — menambah satu nama lagi di papan pengumuman Pos Gerbang Selatan.",
			true,
			false
		)
