extends Node

const SAMPLE_RATE: int = 22050

var _sfx_jump: AudioStreamWAV
var _sfx_checkpoint: AudioStreamWAV
var _sfx_hit: AudioStreamWAV
var _sfx_tree_fall: AudioStreamWAV
var _sfx_troll: AudioStreamWAV
var _sfx_victory: AudioStreamWAV
var _bgm_stream: AudioStreamWAV
var _last_meow_idx: int = -1

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _sfx3d_players: Array[AudioStreamPlayer3D] = []
var _sfx3d_index: int = 0


func _ready() -> void:
	_generate_all_streams()

	# Pool 10 AudioStreamPlayer agar beberapa SFX (tell trap bertumpuk) bisa berbunyi bersamaan tanpa saling memotong
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	# Pool SFX posisional: suara trap/dunia datang dari arahnya dan meredam dengan jarak.
	# 20 pemutar + pilih yang sedang diam dulu: tell tidak terpotong oleh bunyi lain yang bertumpuk.
	for i in range(20):
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "Master"
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = 4.0
		p3.max_distance = 22.0
		p3.panning_strength = 0.8
		add_child(p3)
		_sfx3d_players.append(p3)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_bgm_player.volume_db = -14.0
	_bgm_player.stream = _bgm_stream
	add_child(_bgm_player)
	_bgm_player.play()


func play_jump() -> void:
	_play_sfx(_sfx_jump, -6.0)


func play_checkpoint() -> void:
	_play_sfx(_sfx_checkpoint, -4.0)


func play_hit() -> void:
	_play_sfx(_sfx_hit, -3.5)


func play_tree_fall() -> void:
	_play_sfx(_sfx_tree_fall, -2.5)


func play_troll() -> void:
	_play_sfx(_sfx_troll, -4.0)


func play_victory() -> void:
	_play_sfx(_sfx_victory, -3.0)


## Meong kucing ekspresif ala game Stray (4 variasi vokal lembut, tidak berulang berurutan)
func play_meow_stray(volume_db: float = -2.5) -> void:
	var idx: int = randi() % 4
	if idx == _last_meow_idx:
		idx = (idx + 1) % 4
	_last_meow_idx = idx
	var key := "meow_%d" % idx
	var s: AudioStreamWAV = _named.get(key, _named.get("meow"))
	if s == null:
		return
	var p := _play_sfx(s, volume_db)
	if p != null:
		p.pitch_scale = randf_range(0.96, 1.05)


## Suara kucing kaget/mengaduh saat terkena jebakan/ranjau (jelas berbeda dari meong klik kanan!)
func play_cat_hurt(volume_db: float = -2.5) -> void:
	var s: AudioStreamWAV = _named.get("cat_hurt")
	if s == null:
		return
	var p := _play_sfx(s, volume_db)
	if p != null:
		p.pitch_scale = randf_range(0.94, 1.08)


## Gonggongan anjing 3D posisional (Zona 1 & Zona 2)
func play_dog_bark(pos: Vector3, pitch: float = 0.9, volume_db: float = -1.5) -> void:
	play_at(pos, "bark", volume_db, pitch, 20.0)


## Langkah kaki kucing gemerisik lembut di rumput taman
func play_grass_step(sprint_k: float = 0.0) -> void:
	var s: AudioStreamWAV = _named.get("grass_step")
	if s == null:
		return
	var p := _play_sfx(s, lerpf(-18.5, -11.5, clampf(sprint_k, 0.0, 1.0)))
	if p != null:
		p.pitch_scale = lerpf(0.95, 1.12, clampf(sprint_k, 0.0, 1.0)) * randf_range(0.92, 1.08)


## Kayu jembatan patah/berderit lalu tercebur air ("KREK-BYUR!")
func play_wood_splash(pos: Vector3, volume_db: float = -1.5) -> void:
	play_at(pos, "wood_splash", volume_db, randf_range(0.94, 1.06), 22.0)


## Langkah kaki kucing lembut di lantai kayu/karpet Zona 3
func play_wood_step(sprint_k: float = 0.0) -> void:
	var s: AudioStreamWAV = _named.get("wood_step")
	if s == null:
		return
	var p := _play_sfx(s, lerpf(-20.0, -13.0, clampf(sprint_k, 0.0, 1.0)))
	if p != null:
		p.pitch_scale = lerpf(0.96, 1.08, clampf(sprint_k, 0.0, 1.0)) * randf_range(0.92, 1.08)


## Bunyi "DING!" logam renyah saat toaster melontarkan roti
func play_toaster_ding(pos: Vector3, volume_db: float = -2.0) -> void:
	play_at(pos, "toaster_ding", volume_db, randf_range(0.97, 1.04), 20.0)


## Bunyi semprotan cairan "PSSH!" pada botol semprot
func play_spray_pssh(pos: Vector3, volume_db: float = -3.0) -> void:
	play_at(pos, "spray_pssh", volume_db, randf_range(0.95, 1.06), 18.0)


## Bunyi geseran kayu dan bantingan "BRAK!" untuk laci & pintu kulkas
func play_drawer_slam(pos: Vector3, volume_db: float = -2.0) -> void:
	play_at(pos, "drawer_slam", volume_db, randf_range(0.92, 1.06), 20.0)


## Bunyi benturan logam + dengung pusing saat Roomba / Roomba Raja menabrak dinding/kursi
func play_roomba_bonk(pos: Vector3, volume_db: float = -1.5) -> void:
	play_at(pos, "roomba_bonk", volume_db, randf_range(0.94, 1.05), 24.0)


## SFX gameplay Tahap A (semua sintesis). Nama: bell, pounce, beep, alarm, creak, slam, pop,
## gush, balas, fake, chomp, fish, fanfare, clang, smug, honk, fizzle; Tahap A+: jingle, shutter, patter,
## rustle, sniff, growl, bark, coo, flutter, hus, slap, squeak; anjing rantai: chain, yelp, snore
func play(sfx_name: String, volume_db: float = -5.0, pitch: float = 1.0) -> void:
	var s: AudioStreamWAV = _named.get(sfx_name)
	if s == null:
		return
	var p := _play_sfx(s, volume_db)
	if p != null:
		p.pitch_scale = pitch


## SFX posisional di titik dunia `pos`; senyap di luar `max_dist` m dari pendengar (kamera)
func play_at(pos: Vector3, sfx_name: String, volume_db: float = -5.0, pitch: float = 1.0, max_dist: float = 22.0) -> void:
	var s: AudioStreamWAV = _named.get(sfx_name)
	if s == null or _sfx3d_players.is_empty():
		return
	var p := _free_player3d()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = max_dist
	p.unit_size = clampf(max_dist * 0.2, 2.0, 6.0)
	p.global_position = pos
	p.play()


## Pemutar 3D yang sedang diam (bila semua sibuk: yang paling lama dipakai, bergilir)
func _free_player3d() -> AudioStreamPlayer3D:
	for k in range(_sfx3d_players.size()):
		var c := _sfx3d_players[(_sfx3d_index + k) % _sfx3d_players.size()]
		if not c.playing:
			_sfx3d_index = (_sfx3d_index + k + 1) % _sfx3d_players.size()
			return c
	var p := _sfx3d_players[_sfx3d_index]
	_sfx3d_index = (_sfx3d_index + 1) % _sfx3d_players.size()
	return p


## BGM merunduk sebentar saat tell trap (tell selalu terdengar di atas musik), lalu naik lagi pelan
const BGM_DB: float = -14.0
var _duck_t: float = 0.0


func duck_bgm(hold: float = 1.0) -> void:
	_duck_t = maxf(_duck_t, hold)


func _process(delta: float) -> void:
	if _bgm_player == null:
		return
	_duck_t = maxf(_duck_t - delta, 0.0)
	var want := BGM_DB - (8.0 if _duck_t > 0.0 else 0.0)
	_bgm_player.volume_db = move_toward(_bgm_player.volume_db, want, delta * (60.0 if want < _bgm_player.volume_db else 10.0))


## Bunyi berulang (loop mulus) milik satu benda: pemutar 3D menempel di `owner_node` (ikut bergerak, ikut hilang
## saat pindah zona). Satu loop per nama per pemilik; loop_stop dipanggil saat fase selesai/respawn/beku.
func loop_start(owner_node: Node3D, sfx_name: String, volume_db: float = -8.0, pitch: float = 1.0, max_dist: float = 18.0) -> void:
	if owner_node == null or not owner_node.is_inside_tree():
		return
	var s: AudioStreamWAV = _loops.get(sfx_name)
	if s == null:
		return
	var key := "Loop_" + sfx_name
	var p := owner_node.get_node_or_null(key) as AudioStreamPlayer3D
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.name = key
		p.bus = "Master"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8
		owner_node.add_child(p)
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = max_dist
	p.unit_size = clampf(max_dist * 0.2, 2.0, 6.0)
	if not p.playing:
		p.play()


func loop_stop(owner_node: Node3D, sfx_name: String) -> void:
	if owner_node == null:
		return
	var p := owner_node.get_node_or_null("Loop_" + sfx_name) as AudioStreamPlayer3D
	if p != null:
		p.stop()


func loop_playing(owner_node: Node3D, sfx_name: String) -> bool:
	var p := owner_node.get_node_or_null("Loop_" + sfx_name) as AudioStreamPlayer3D if owner_node != null else null
	return p != null and p.playing


func _play_sfx(stream: AudioStreamWAV, volume_db: float = -5.0) -> AudioStreamPlayer:
	if stream == null or _sfx_players.is_empty():
		return null
	var p := _sfx_players[_sfx_index]
	for k in range(_sfx_players.size()):
		var c := _sfx_players[(_sfx_index + k) % _sfx_players.size()]
		if not c.playing:
			p = c
			_sfx_index = (_sfx_index + k) % _sfx_players.size()
			break
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0
	p.play()
	return p


func _generate_all_streams() -> void:
	_sfx_jump = _synth_sweep(340.0, 680.0, 0.12, 0.55)
	_sfx_checkpoint = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.085, 0.5)
	_sfx_hit = _synth_bonk(0.24)
	_sfx_tree_fall = _synth_thud(0.30)
	_sfx_troll = _synth_boing(0.32)
	_sfx_victory = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.13, 0.55)
	_bgm_stream = _synth_bgm_loop()
	_named = {
		"bell": _synth_bell(),
		"pounce": _synth_noise_sweep(0.16, 0.2, 0.9, 0.5),
		"beep": _synth_beeps(1250.0, 2, 0.11, 0.07, 0.45),
		"alarm": _synth_siren(1.4),
		"creak": _synth_creak(0.5),
		"slam": _synth_thud(0.34),
		"pop": _synth_bonk(0.12),
		"gush": _synth_noise_sweep(1.2, 0.35, 0.12, 0.45),
		"meow": _synth_meow_stray(0),
		"meow_0": _synth_meow_stray(0),
		"meow_1": _synth_meow_stray(1),
		"meow_2": _synth_meow_stray(2),
		"meow_3": _synth_meow_stray(3),
		"cat_hurt": _synth_cat_hurt(),
		"grass_step": _synth_grass_step(),
		"wood_splash": _synth_wood_splash(),
		# SFX Interior Zona 3
		"wood_step": _synth_wood_step(),
		"toaster_ding": _synth_toaster_ding(),
		"spray_pssh": _synth_spray_pssh(),
		"drawer_slam": _synth_drawer_slam(),
		"roomba_bonk": _synth_roomba_bonk(),
		"fake": _synth_sweep(520.0, 260.0, 0.42, 0.45),
		"chomp": _synth_bonk(0.18),
		"fish": _synth_arpeggio([880.0, 1174.66, 1567.98], 0.06, 0.4),
		"fanfare": _synth_arpeggio([523.25, 523.25, 659.25, 783.99, 1046.5], 0.11, 0.45),
		"clang": _synth_clang(0.6),
		"smug": _synth_boing(0.26),
		"honk": _synth_beeps(415.0, 2, 0.16, 0.08, 0.55),
		# Sein mobil "tik" (relay lampu sein)
		"tick": _synth_beeps(1900.0, 1, 0.022, 0.0, 0.32),
		"fizzle": _synth_noise_sweep(0.45, 0.6, 0.05, 0.4),
		# Tahap A+
		"jingle": _synth_jingle(),
		"shutter": _synth_shutter(),
		"patter": _synth_patter(0.5),
		"rustle": _synth_rustle(0.6),
		"sniff": _synth_sniff(0.5),
		"growl": _synth_growl(0.55),
		"bark": _synth_bark(),
		"coo": _synth_coo(0.6),
		"flutter": _synth_flutter(0.8),
		"hus": _synth_hus(0.5),
		"slap": _synth_slap(),
		"squeak": _synth_squeak(),
		# Anjing rantai
		"chain": _synth_chain(),
		"yelp": _synth_yelp(),
		"snore": _synth_snore(1.1),
		# Kelelahan kucing (sprint)
		"pant": _synth_pant(0.3),
		"pawstep": _synth_pawstep(),
		# Bunyi benda Zone 1: khas per benda (tidak lagi berbagi creak/pop/slam/clang)
		"relay_tick": _synth_click(0.03, 1750.0, 0.35),
		"tire_screech": _synth_noise_sweep(0.32, 0.92, 0.75, 0.3),
		"car_thump": _thud2(95.0, 42.0, 0.26, 0.8),
		"car_rev": _synth_rev(0.42),
		"door_click": _synth_click(0.05, 900.0, 0.55),
		"door_slam": _thud2(170.0, 60.0, 0.24, 0.9),
		"remote_chirp": _synth_beeps(700.0, 2, 0.09, 0.09, 0.45),
		"mb_hinge": _creak2(240.0, 420.0, 0.45, 0.35),
		"mb_click": _synth_click(0.025, 2600.0, 0.5),
		"mb_thwack": _synth_thwack(),
		"lamp_buzz": _synth_buzz(0.28),
		"pole_creak": _creak2(70.0, 130.0, 0.7, 0.45),
		"pole_slam": _thud2(80.0, 30.0, 0.45, 1.0),
		"pole_ring": _clang2([233.0, 587.0, 1109.0], 0.9, 4.0),
		"glug": _synth_glug(0.32),
		"drum_thud": _thud2(150.0, 75.0, 0.2, 0.7),
		"drum_wheeze": _synth_sniff(0.6),
		"lid_rattle": _synth_rattle(0.3),
		"lid_slide": _synth_noise_sweep(0.22, 0.7, 0.25, 0.35),
		"bin_creak": _creak2(380.0, 620.0, 0.35, 0.3),
		"bin_crash": _clang2([410.0, 1020.0, 1730.0], 0.7, 7.0),
		"window_creak": _creak2(55.0, 95.0, 0.55, 0.4),
		"whoosh": _synth_noise_sweep(0.22, 0.25, 0.85, 0.45),
	}
	# Loop mulus (panjang = kelipatan periode modulasi, tanpa amplop di ujung)
	_loops = {
		"siren": _synth_siren_loop(1.25),
		"bin_roll": _synth_roll_loop(0.75),
	}


var _named: Dictionary = {}
var _loops: Dictionary = {}


## Klik mekanis pendek bernada (relay sein, gagang pintu, moncong kotak surat)
func _synth_click(dur: float, freq: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		buf[i] = (sin(TAU * freq * tt) * 0.6 + randf_range(-0.5, 0.5) * exp(-tt * 900.0)) * exp(-tt * 140.0) * amp
	return _make_wav(buf)


func _thud2(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var sn := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		phase += TAU * lerpf(f0, f1, pow(t, 0.6)) / float(SAMPLE_RATE)
		sn = lerpf(sn, randf_range(-1.0, 1.0), 0.2)
		buf[i] = (sin(phase) * 0.75 + sn * 0.4) * minf(t * 40.0, 1.0) * pow(1.0 - t, 1.8) * amp
	return _make_wav(buf)


func _creak2(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f0, f1, t) * (1.0 + 0.08 * sin(t * 60.0)) + randf_range(-f0 * 0.15, f0 * 0.15)
		phase = fmod(phase + freq / float(SAMPLE_RATE), 1.0)
		var env := minf(t * 10.0, 1.0) * (1.0 - t * 0.6)
		buf[i] = (phase * 2.0 - 1.0) * env * amp * (0.55 + 0.45 * sin(t * 130.0))
	return _make_wav(buf)


func _clang2(freqs: Array, dur: float, decay: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var w := 0.0
		for k in range(freqs.size()):
			w += sin(TAU * float(freqs[k]) * tt) * (0.45 / float(k + 1)) * exp(-tt * decay * float(k + 1) * 0.7)
		buf[i] = (w + randf_range(-0.3, 0.3) * exp(-tt * 50.0)) * minf(tt * 900.0, 1.0) * 0.8
	return _make_wav(buf)


## Mesin mobil menggeram naik (Mobil Alarm melesat mundur)
func _synth_rev(dur: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		phase = fmod(phase + lerpf(55.0, 150.0, sqrt(t)) / float(SAMPLE_RATE), 1.0)
		buf[i] = ((phase * 2.0 - 1.0) * 0.5 + randf_range(-0.15, 0.15)) * minf(t * 12.0, 1.0) * pow(1.0 - t, 0.7) * 0.7
	return _make_wav(buf)


## Koran ditembakkan: hentak udara + kertas berdesir
func _synth_thwack() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.2)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		phase += TAU * lerpf(190.0, 70.0, minf(tt * 10.0, 1.0)) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.7)
		buf[i] = (sin(phase) * exp(-tt * 35.0) * 0.6 + lp * exp(-tt * 22.0) * 0.4) * 0.85
	return _make_wav(buf)


## Dengung listrik lampu jalan (melirik): 100 Hz + harmonik, berkedip
func _synth_buzz(dur: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(count)
		var tt := float(i) / float(SAMPLE_RATE)
		var w := signf(sin(TAU * 100.0 * tt)) * 0.3 + sin(TAU * 200.0 * tt) * 0.25 + sin(TAU * 300.0 * tt) * 0.1
		var flick := 1.0 if fmod(tt, 0.07) < 0.05 else 0.3
		buf[i] = w * flick * sin(t * PI) * 0.5
	return _make_wav(buf)


## Air bergolak di tong plastik: gelembung bernada naik
func _synth_glug(dur: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var seg := fmod(t * 2.0, 1.0)
		phase += TAU * lerpf(160.0, 420.0, seg) / float(SAMPLE_RATE)
		buf[i] = sin(phase) * sin(seg * PI) * (0.6 + 0.4 * sin(t * 80.0)) * 0.55
	return _make_wav(buf)


## Tutup got besi bergetar: ketukan logam cepat tidak rata
func _synth_rattle(dur: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var hits := [0.0, 0.045, 0.08, 0.13, 0.17, 0.22]
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var v := 0.0
		for k in range(hits.size()):
			var d: float = tt - float(hits[k])
			if d >= 0.0:
				v += (sin(TAU * 640.0 * d) * 0.5 + sin(TAU * 1490.0 * d) * 0.3) * exp(-d * 45.0) * pow(0.85, float(k))
		buf[i] = v * 0.55
	return _make_wav(buf)


func _synth_siren_loop(dur: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		phase += TAU * (900.0 + 450.0 * sin(TAU * 3.2 * tt)) / float(SAMPLE_RATE)
		buf[i] = (signf(sin(phase)) * 0.22 + sin(phase) * 0.32) * 0.8
	return _make_wav(buf, true)


## Tong menggelinding di aspal: gemuruh + ketukan rusuk tiap putaran (loop)
func _synth_roll_loop(dur: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var tt := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.08)
		var bump := exp(-fmod(t * 3.0, 1.0) * 18.0)
		buf[i] = (lp * 0.8 + sin(TAU * 70.0 * tt) * bump * 0.5) * 0.6
	return _make_wav(buf, true)


## Lonceng kecil di kalung kucing: dua parsial tinggi, peluruhan eksponensial
func _synth_bell() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.5)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var env := exp(-tt * 9.0) * minf(tt * 600.0, 1.0)
		var w := sin(TAU * 2093.0 * tt) * 0.55 + sin(TAU * 3136.0 * tt) * 0.3 + sin(TAU * 5274.0 * tt) * 0.12
		var w2 := sin(TAU * 2349.0 * maxf(tt - 0.07, 0.0)) * 0.4 * exp(-maxf(tt - 0.07, 0.0) * 10.0) * (1.0 if tt > 0.07 else 0.0)
		buf[i] = (w * env + w2) * 0.5
	return _make_wav(buf)


## Gemerincing lonceng kalung (kosmetik): pendek, tinggi, lembut
func _synth_jingle() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.22)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var env := exp(-tt * 22.0) * minf(tt * 900.0, 1.0)
		var t2 := maxf(tt - 0.035, 0.0)
		var env2 := exp(-t2 * 26.0) * (1.0 if tt > 0.035 else 0.0)
		var w := sin(TAU * 3520.0 * tt) * 0.5 + sin(TAU * 5280.0 * tt) * 0.25
		var w2 := sin(TAU * 3950.0 * t2) * 0.4
		buf[i] = (w * env + w2 * env2) * 0.4
	return _make_wav(buf)


## Rana kamera polaroid: klik + desis pendek
func _synth_shutter() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.16)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.6)
		var click := exp(-tt * 300.0) + exp(-maxf(tt - 0.07, 0.0) * 260.0) * (1.0 if tt > 0.07 else 0.0) * 0.7
		buf[i] = lp * click * 0.7
	return _make_wav(buf)


## Derap kaki kecil di bawah kardus: ketukan cepat tidak rata
func _synth_patter(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var taps := [0.0, 0.07, 0.13, 0.21, 0.26, 0.33, 0.39, 0.45]
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var v := 0.0
		for k in range(taps.size()):
			var d: float = tt - float(taps[k])
			if d >= 0.0 and d < 0.04:
				v += sin(TAU * (520.0 + 90.0 * float(k % 3)) * d) * exp(-d * 140.0)
		buf[i] = v * 0.5
	return _make_wav(buf)


## Daun kering kresek: derak acak bertumpuk
func _synth_rustle(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var crack := 0.0
	var hp_prev := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		if randf() < 0.012:
			crack = randf_range(0.5, 1.0)
		crack *= 0.993
		var n := randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		var env := minf(t * 10.0, 1.0) * (1.0 - t * 0.6)
		buf[i] = hp * (0.12 + crack * 0.45) * env
	return _make_wav(buf)


## Endus anjing: tiga hembusan noise pendek
func _synth_sniff(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var ph := fmod(tt, 0.15) / 0.15
		var env := sin(clampf(ph / 0.55, 0.0, 1.0) * PI) if ph < 0.55 else 0.0
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.35)
		buf[i] = lp * env * 0.55
	return _make_wav(buf)


## Geram rendah anjing di balik pagar
func _synth_growl(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := 92.0 + sin(t * TAU * 9.0) * 10.0
		phase += TAU * freq / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.2)
		var env := minf(t * 6.0, 1.0) * (1.0 - t * 0.3)
		var rasp := 0.6 + 0.4 * sin(t * TAU * 31.0)
		buf[i] = (signf(sin(phase)) * 0.25 + sin(phase * 2.0) * 0.2 + lp * 0.3) * env * rasp * 0.6
	return _make_wav(buf)


## Gonggong anjing "GUK!" tegas & berkarakter (chest resonance + formant turun cepat + hembusan)
func _synth_bark() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.34)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var f1_ph := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(380.0, 145.0, pow(t, 0.55)) + sin(t * TAU * 18.0) * 14.0
		var form1 := lerpf(920.0, 420.0, pow(t, 0.7))
		phase += TAU * freq / float(SAMPLE_RATE)
		f1_ph += TAU * form1 / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.45)
		var env := minf(t * 48.0, 1.0) * pow(1.0 - t, 1.55)
		var glottal := sin(phase) * 0.48 + sin(phase * 2.0) * 0.32 + sin(phase * 3.0) * 0.18
		var formant := sin(f1_ph) * 0.28 * (0.6 + 0.4 * sin(phase))
		var breath := lp * 0.28 * exp(-t * 5.0)
		buf[i] = clampf((glottal + formant + breath) * 1.45, -1.0, 1.0) * env * 0.85
	return _make_wav(buf)


## Merpati "kruu-kruu": nada rendah bergetar
func _synth_coo(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var seg := fmod(t * 2.0, 1.0)
		var freq := 330.0 + 60.0 * sin(seg * PI) - 40.0 * seg
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(seg * PI) * (0.6 + 0.4 * sin(t * TAU * 22.0))
		buf[i] = (sin(phase) * 0.6 + sin(phase * 2.0) * 0.15) * env * 0.5
	return _make_wav(buf)


## Kepak sayap kawanan: noise ber-modulasi cepat
func _synth_flutter(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var tt := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.3)
		var flap := pow(0.5 + 0.5 * sin(tt * TAU * 17.0), 3.0) + 0.6 * pow(0.5 + 0.5 * sin(tt * TAU * 13.0 + 1.3), 3.0)
		var env := minf(t * 12.0, 1.0) * pow(1.0 - t, 0.8)
		buf[i] = lp * flap * env * 0.6
	return _make_wav(buf)


## "HUS!" Emak: desis suara manusia bernada
func _synth_hus(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		phase += TAU * lerpf(260.0, 210.0, t) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.75)
		var vowel := sin(clampf(t / 0.35, 0.0, 1.0) * PI)
		var hiss := clampf((t - 0.25) / 0.1, 0.0, 1.0) * pow(1.0 - t, 1.2)
		buf[i] = (sin(phase) * 0.4 + sin(phase * 3.0) * 0.15) * vowel * 0.6 + lp * hiss * 0.45
	return _make_wav(buf)


## Sandal karet "PLAK"
func _synth_slap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.18)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		phase += TAU * lerpf(220.0, 90.0, minf(tt * 8.0, 1.0)) / float(SAMPLE_RATE)
		buf[i] = (randf_range(-1.0, 1.0) * exp(-tt * 90.0) * 0.8 + sin(phase) * exp(-tt * 30.0) * 0.5) * 0.8
	return _make_wav(buf)


## Ikan karet berdecit (tell ikan risiko)
func _synth_squeak() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.26)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := 1700.0 + 900.0 * sin(t * PI) + sin(t * TAU * 30.0) * 60.0
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(t * PI)
		buf[i] = (sin(phase) * 0.6 + signf(sin(phase)) * 0.12) * env * 0.4
	return _make_wav(buf)


## Ambil stream bernama (untuk pemutar milik node lain, mis. lonceng kucing)
## Rantai tersentak: deretan denting mata rantai baja yang cepat lalu mereda
func _synth_chain() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.5)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var hits := [0.0, 0.028, 0.05, 0.085, 0.11, 0.16, 0.22, 0.3]
	var freqs := [2380.0, 2910.0, 2140.0, 3320.0, 2650.0, 3050.0, 2290.0, 2780.0]
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var v := 0.0
		for k in range(hits.size()):
			var lt: float = tt - float(hits[k])
			if lt < 0.0:
				continue
			var amp := pow(0.8, float(k))
			var f: float = freqs[k]
			v += (sin(TAU * f * lt) * 0.5 + sin(TAU * f * 1.47 * lt) * 0.3 + sin(TAU * f * 2.31 * lt) * 0.15) \
				* exp(-lt * 38.0) * amp
			v += randf_range(-0.25, 0.25) * exp(-lt * 400.0) * amp
		buf[i] = v * 0.5
	return _make_wav(buf)


## Anjing kaing kecil saat terjungkal: nada tinggi melengking turun
func _synth_yelp() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.3)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(1150.0, 620.0, t) + sin(t * TAU * 14.0) * 40.0
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(t * 25.0, 1.0) * pow(1.0 - t, 1.3)
		buf[i] = (sin(phase) * 0.55 + sin(phase * 2.0) * 0.22 + sin(phase * 3.0) * 0.08) * env * 0.6
	return _make_wav(buf)


## Dengkur tidur: tarikan napas berdesis rendah + getar langit-langit
func _synth_snore(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.08)
		phase += TAU * (38.0 + 6.0 * sin(t * PI)) / float(SAMPLE_RATE)
		var env := sin(clampf(t / 0.7, 0.0, 1.0) * PI) * 0.8 + 0.2 * sin(clampf((t - 0.7) / 0.3, 0.0, 1.0) * PI)
		var flutter := 0.5 + 0.5 * signf(sin(phase))
		buf[i] = lp * (0.35 + 0.65 * flutter) * env * 0.45
	return _make_wav(buf)


## Napas terengah kucing: dua hembusan pendek berdesis ("hah-hah"), noise disaring + sedikit nada
func _synth_pant(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var bp := 0.0
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var n := randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.35)
		bp = lerpf(bp, lp, 0.5)
		phase += TAU * (310.0 - 60.0 * t) / float(SAMPLE_RATE)
		var e1 := sin(clampf(t / 0.42, 0.0, 1.0) * PI)
		var e2 := sin(clampf((t - 0.5) / 0.42, 0.0, 1.0) * PI) * 0.75
		var env := maxf(e1, e2)
		buf[i] = ((lp - bp) * 1.6 + sin(phase) * 0.08) * env * 0.5
	return _make_wav(buf)


func get_stream(sfx_name: String) -> AudioStreamWAV:
	return _named.get(sfx_name)


## Telapak kucing di aspal: ketuk empuk sangat pendek (thump rendah + gesek halus)
func _synth_pawstep() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.07)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var n := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		phase += TAU * lerpf(190.0, 90.0, t / 0.07) / float(SAMPLE_RATE)
		n = lerpf(n, randf_range(-1.0, 1.0), 0.35)
		var env := minf(t * 900.0, 1.0) * exp(-t * 75.0)
		buf[i] = (sin(phase) * 0.6 + n * 0.5) * env * 0.7
	return _make_wav(buf)


## Meong kucing ekspresif ala game Stray (4 variasi formant vokal lembut & alami, bukan beep!)
## 0: "mrr-ow?" manis naik, 1: "mew!" singkat ceria, 2: "miao~" lembut turun, 3: "prr-mew!" bergetar purr
func _synth_meow_stray(variant: int) -> AudioStreamWAV:
	var durs := [0.36, 0.24, 0.44, 0.31]
	var dur: float = float(durs[variant % 4])
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var f0_ph := 0.0
	var f1_ph := 0.0
	var f2_ph := 0.0
	var breath_lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var f0: float
		var f1: float
		var f2: float
		var trill: float = 1.0
		match variant % 4:
			0:
				# "mrr-ow?": lembut naik lalu sedikit membulat di ujung
				f0 = lerpf(540.0, 820.0, sin(clampf(t * 1.15, 0.0, 1.0) * PI * 0.5)) - 90.0 * pow(maxf(t - 0.55, 0.0), 1.4)
				f1 = lerpf(850.0, 1380.0, sin(t * PI))
				f2 = lerpf(2100.0, 1650.0, t)
			1:
				# "mew!": singkat, manis, cerah
				f0 = 660.0 + 250.0 * sin(t * PI) - 110.0 * t
				f1 = lerpf(1150.0, 780.0, t)
				f2 = lerpf(2350.0, 1700.0, t)
			2:
				# "miao~": vokal kucing klasik lembut melengkung
				var arc := sin(clampf(t * 1.08, 0.0, 1.0) * PI)
				f0 = 510.0 + 280.0 * arc - 70.0 * t
				f1 = 720.0 + 620.0 * arc
				f2 = 2200.0 - 650.0 * t
			_:
				# "prr-mew!": awalan dengkuran halus (28 Hz) lalu meong cerah
				trill = 0.65 + 0.35 * sin(t * dur * TAU * 28.0) if t < 0.35 else 1.0
				f0 = lerpf(560.0, 860.0, smoothstep(0.18, 0.62, t)) - 150.0 * smoothstep(0.62, 1.0, t)
				f1 = lerpf(900.0, 1320.0, sin(t * PI))
				f2 = lerpf(2050.0, 1750.0, t)
		# Vibrato alami halus (7.5 Hz)
		f0 += sin(t * dur * TAU * 7.5) * 11.0
		f0_ph += TAU * f0 / float(SAMPLE_RATE)
		f1_ph += TAU * f1 / float(SAMPLE_RATE)
		f2_ph += TAU * f2 / float(SAMPLE_RATE)
		breath_lp = lerpf(breath_lp, randf_range(-1.0, 1.0), 0.25)
		# Envelope vokal halus (tanpa klik di awal/akhir)
		var atk := smoothstep(0.0, 0.14, t)
		var rel := pow(clampf(1.0 - t, 0.0, 1.0), 1.35)
		var env := atk * rel * trill
		# Campuran harmonik lembut + resonansi formant mulut kucing + sedikit hembusan napas
		var carrier := sin(f0_ph) * 0.56 + sin(f0_ph * 2.0) * 0.26 + sin(f0_ph * 3.0) * 0.1
		var formant := (sin(f1_ph) * 0.24 + sin(f2_ph) * 0.09) * (0.55 + 0.45 * sin(f0_ph))
		var breath := breath_lp * 0.08 * sin(t * PI)
		buf[i] = clampf((carrier + formant + breath) * env * 0.72, -1.0, 1.0)
	return _make_wav(buf)


## Suara kucing kaget/mengaduh kena jebakan ("MREOW!/YOW!" tajam & kaget — jelas beda dari meong Stray!)
func _synth_cat_hurt() -> AudioStreamWAV:
	var dur := 0.34
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var ph := 0.0
	var f1_ph := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		# Lonjakan pitch kaget tinggi (960 -> 1320 Hz) lalu jatuh tajam (520 Hz) + getaran panik 28 Hz
		var spike := sin(clampf(t / 0.32, 0.0, 1.0) * PI * 0.5)
		var freq := lerpf(960.0, 1340.0, spike) * lerpf(1.0, 0.42, smoothstep(0.24, 1.0, t)) + sin(t * dur * TAU * 28.0) * 48.0
		var form := lerpf(1650.0, 920.0, t)
		ph += TAU * freq / float(SAMPLE_RATE)
		f1_ph += TAU * form / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.55)
		var env := minf(t * 42.0, 1.0) * pow(clampf(1.0 - t, 0.0, 1.0), 1.15)
		# Sedikit serak/tajam (overtone kuat + desis kaget di awal)
		var w := sin(ph) * 0.45 + sin(ph * 2.0) * 0.34 + sin(ph * 3.0) * 0.22 + sin(f1_ph) * 0.18
		var hiss := lp * 0.32 * exp(-t * 9.0)
		buf[i] = clampf((w + hiss) * 1.25, -1.0, 1.0) * env * 0.72
	return _make_wav(buf)


## Langkah kaki kucing di rumput: gemerisik lembut daun rumput (band-passed noise halus)
func _synth_grass_step() -> AudioStreamWAV:
	var dur := 0.095
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var n := randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.52)
		lp2 = lerpf(lp2, lp1, 0.22)
		var bp := lp1 - lp2
		var env := sin(t * PI) * pow(1.0 - t * 0.5, 1.2)
		buf[i] = clampf(bp * 2.6 * env, -1.0, 1.0) * 0.65
	return _make_wav(buf)


## Kayu jembatan patah/berderit lalu tercebur ke air ("KREK-BYUR!")
func _synth_wood_splash() -> AudioStreamWAV:
	var dur := 0.58
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var wood_ph := 0.0
	var bub_ph := 0.0
	var lp_water := 0.0
	var hp_prev := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var v := 0.0
		# Bagian 1 (0.00 - 0.16 dtk): kayu patah / berderit cepat
		if tt < 0.16:
			var wt := tt / 0.16
			wood_ph += TAU * lerpf(310.0, 120.0, wt) / float(SAMPLE_RATE)
			var snap := randf_range(-1.0, 1.0) * exp(-tt * 55.0)
			var creak := (sin(wood_ph) * 0.5 + signf(sin(wood_ph * 1.5)) * 0.25) * exp(-tt * 18.0)
			v += (snap * 0.65 + creak * 0.55) * 0.8
		# Bagian 2 (0.08 - 0.58 dtk): ceburan air "BYUR!" + gelembung naik
		if tt >= 0.08:
			var st := (tt - 0.08) / 0.5
			var n := randf_range(-1.0, 1.0)
			lp_water = lerpf(lp_water, n, lerpf(0.65, 0.18, st))
			var spray := (n - hp_prev) * 0.25 * exp(-st * 6.0)
			hp_prev = n
			var b_seg := fmod(st * 4.0, 1.0)
			bub_ph += TAU * lerpf(210.0, 690.0, b_seg) / float(SAMPLE_RATE)
			var bubbles := sin(bub_ph) * sin(b_seg * PI) * 0.28 * (1.0 - st)
			var s_env := minf(st * 22.0, 1.0) * pow(clampf(1.0 - st, 0.0, 1.0), 1.35)
			v += (lp_water * 1.35 + spray + bubbles) * s_env * 0.78
		buf[i] = clampf(v, -1.0, 1.0)
	return _make_wav(buf)


## Desis noise dengan filter lolos-bawah yang bergeser (whoosh, semprot air, desis)
func _synth_noise_sweep(duration: float, smooth0: float, smooth1: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(smooth0, smooth1, t))
		var env := minf(t * 14.0, 1.0) * pow(1.0 - t, 1.3)
		buf[i] = lp * env * amp * 2.2
	return _make_wav(buf)


## Bunyi bip berulang (lampu mundur mobil, klakson)
func _synth_beeps(freq: float, n: int, on_dur: float, off_dur: float, amp: float) -> AudioStreamWAV:
	var step := int(SAMPLE_RATE * (on_dur + off_dur))
	var on_s := int(SAMPLE_RATE * on_dur)
	var buf := PackedFloat32Array()
	buf.resize(step * n)
	for k in range(n):
		for i in range(on_s):
			var t := float(i) / float(on_s)
			var env := minf(t * 30.0, 1.0) * minf((1.0 - t) * 30.0, 1.0)
			var tt := float(i) / float(SAMPLE_RATE)
			var w := signf(sin(TAU * freq * tt)) * 0.35 + sin(TAU * freq * tt) * 0.5
			buf[k * step + i] = w * env * amp
	return _make_wav(buf)


## Sirene alarm mobil naik-turun
func _synth_siren(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var freq := 900.0 + 450.0 * sin(TAU * 3.2 * tt)
		phase += TAU * freq / float(SAMPLE_RATE)
		var t := float(i) / float(count)
		var env := minf(t * 20.0, 1.0) * pow(1.0 - t, 0.6)
		buf[i] = (signf(sin(phase)) * 0.25 + sin(phase) * 0.35) * env
	return _make_wav(buf)


## Derit logam: gigi gergaji rendah dengan jitter frekuensi
func _synth_creak(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(95.0, 160.0, t) + randf_range(-25.0, 25.0)
		phase = fmod(phase + freq / float(SAMPLE_RATE), 1.0)
		var env := minf(t * 8.0, 1.0) * (1.0 - t * 0.5)
		buf[i] = (phase * 2.0 - 1.0) * env * 0.42 * (0.6 + 0.4 * sin(t * 90.0))
	return _make_wav(buf)


## Dentang logam gerbang: parsial tak harmonis + peluruhan panjang
func _synth_clang(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var env := exp(-tt * 6.0) * minf(tt * 900.0, 1.0)
		var w := sin(TAU * 311.0 * tt) * 0.4 + sin(TAU * 797.0 * tt) * 0.3 + sin(TAU * 1433.0 * tt) * 0.18
		buf[i] = w * env * 0.75 + randf_range(-0.3, 0.3) * exp(-tt * 40.0)
	return _make_wav(buf)


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false

	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := clampf(samples[i], -1.0, 1.0)
		var v := int(round(s * 32767.0))
		bytes.encode_s16(i * 2, v)
	wav.data = bytes

	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _synth_sweep(f0: float, f1: float, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(t * PI) * (1.0 - t * 0.35)
		buf[i] = sin(phase) * env * amp
	return _make_wav(buf)


func _synth_arpeggio(freqs: Array, note_dur: float, amp: float) -> AudioStreamWAV:
	var note_samples := int(SAMPLE_RATE * note_dur)
	var total := note_samples * freqs.size()
	var buf := PackedFloat32Array()
	buf.resize(total)
	for n in range(freqs.size()):
		var freq := float(freqs[n])
		var start_idx := n * note_samples
		for i in range(note_samples):
			var t := float(i) / float(note_samples)
			var env := minf(t * 18.0, 1.0) * pow(1.0 - t, 1.35)
			var wave := sin(TAU * freq * float(i) / float(SAMPLE_RATE)) * 0.75 + sin(TAU * freq * 2.0 * float(i) / float(SAMPLE_RATE)) * 0.25
			buf[start_idx + i] = wave * env * amp
	return _make_wav(buf)


func _synth_bonk(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(280.0, 82.0, pow(t, 0.55))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.8)
		var pop := sin(phase) * 0.78 + randf_range(-0.22, 0.22) * pow(1.0 - t, 4.0)
		buf[i] = pop * env * 0.75
	return _make_wav(buf)


func _synth_thud(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var smooth_noise := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(115.0, 38.0, pow(t, 0.65))
		phase += TAU * freq / float(SAMPLE_RATE)
		smooth_noise = lerpf(smooth_noise, randf_range(-1.0, 1.0), 0.16)
		var env := minf(t * 35.0, 1.0) * pow(1.0 - t, 1.65)
		buf[i] = (sin(phase) * 0.7 + smooth_noise * 0.45) * env * 0.85
	return _make_wav(buf)


func _synth_boing(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var wobble := sin(t * TAU * 4.5) * 140.0 * (1.0 - t * 0.4)
		var freq := lerpf(240.0, 620.0, t) + wobble
		phase += TAU * maxf(freq, 80.0) / float(SAMPLE_RATE)
		var env := minf(t * 24.0, 1.0) * pow(1.0 - t, 1.2)
		buf[i] = sin(phase) * env * 0.62
	return _make_wav(buf)


func _synth_bgm_loop() -> AudioStreamWAV:
	# Melodi ceria santai 16 ketukan (C mayor pentatonik) dengan bass lembut
	var melody := [
		523.25, 659.25, 783.99, 659.25,
		587.33, 659.25, 523.25, 392.00,
		440.00, 523.25, 659.25, 587.33,
		523.25, 392.00, 440.00, 523.25
	]
	var bass := [
		130.81, 130.81, 196.00, 196.00,
		146.83, 146.83, 130.81, 130.81,
		174.61, 174.61, 196.00, 196.00,
		130.81, 196.00, 146.83, 130.81
	]
	var step_dur := 0.28
	var step_samples := int(SAMPLE_RATE * step_dur)
	var total := step_samples * melody.size()
	var buf := PackedFloat32Array()
	buf.resize(total)

	for s in range(melody.size()):
		var mf := float(melody[s])
		var bf := float(bass[s])
		var base_idx := s * step_samples
		for i in range(step_samples):
			var t := float(i) / float(step_samples)
			var m_env := minf(t * 20.0, 1.0) * pow(1.0 - t, 1.5)
			var b_env := minf(t * 12.0, 1.0) * (1.0 - t * 0.45)
			var m_wave := sin(TAU * mf * float(i) / float(SAMPLE_RATE)) * 0.28 + sin(TAU * mf * 2.0 * float(i) / float(SAMPLE_RATE)) * 0.06
			var b_wave := sin(TAU * bf * float(i) / float(SAMPLE_RATE)) * 0.22
			buf[base_idx + i] = m_wave * m_env + b_wave * b_env
	return _make_wav(buf, true)


## Langkah kaki lembut di lantai kayu/karpet (ketukan kayu hangat rendah + gesekan lembut)
func _synth_wood_step() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.085)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var tt := float(i) / float(SAMPLE_RATE)
		var freq := lerpf(245.0, 125.0, pow(t, 0.5))
		phase += TAU * freq / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.25)
		var tap := sin(phase) * exp(-tt * 55.0) * 0.65 + sin(TAU * 420.0 * tt) * exp(-tt * 90.0) * 0.22
		var pad := lp * sin(t * PI) * 0.18
		buf[i] = (tap + pad) * minf(t * 28.0, 1.0) * 0.72
	return _make_wav(buf)


## "DING!" logam pemanggang roti: klik pegas + lonceng jernih bernada tinggi
func _synth_toaster_ding() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.48)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var latch := randf_range(-0.6, 0.6) * exp(-tt * 180.0) + sin(TAU * 380.0 * tt) * exp(-tt * 95.0) * 0.35
		var bell := (
			sin(TAU * 2380.0 * tt) * 0.55 * exp(-tt * 7.5)
			+ sin(TAU * 4790.0 * tt) * 0.26 * exp(-tt * 11.0)
			+ sin(TAU * 6920.0 * tt) * 0.12 * exp(-tt * 15.0)
		)
		buf[i] = (latch * 0.45 + bell * minf(tt * 320.0, 1.0)) * 0.8
	return _make_wav(buf)


## Semprotan cairan "PSSH!": desis aerosol tekanan tinggi yang cepat & tajam
func _synth_spray_pssh() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.36)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var hp_prev := 0.0
	var prev_in := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var n := randf_range(-1.0, 1.0)
		# High-pass sederhana agar terdengar seperti semprotan kabut tajam
		var hp := 0.82 * (hp_prev + n - prev_in)
		prev_in = n
		hp_prev = hp
		var env := minf(t * 24.0, 1.0) * pow(1.0 - t, 1.35)
		buf[i] = clampf(hp * 0.72 + n * 0.15, -1.0, 1.0) * env * 0.75
	return _make_wav(buf)


## Geseran rel kayu singkat disusul bantingan "BRAK!" (laci & pintu kulkas)
func _synth_drawer_slam() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.34)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var slide := 0.0
		if tt < 0.12:
			lp = lerpf(lp, randf_range(-1.0, 1.0), 0.32)
			slide = (lp * 0.4 + sin(TAU * lerpf(180.0, 290.0, tt / 0.12) * tt) * 0.25) * sin((tt / 0.12) * PI) * 0.55
		var slam := 0.0
		if tt >= 0.09:
			var st := tt - 0.09
			var f := lerpf(165.0, 52.0, minf(st * 8.0, 1.0))
			phase += TAU * f / float(SAMPLE_RATE)
			slam = (sin(phase) * 0.78 + randf_range(-0.45, 0.45) * exp(-st * 48.0)) * minf(st * 220.0, 1.0) * exp(-st * 12.0) * 0.9
		buf[i] = clampf(slide + slam, -1.0, 1.0)
	return _make_wav(buf)


## Benturan logam + dengung pusing bergetar untuk Roomba / Roomba Raja menabrak dinding/kursi
func _synth_roomba_bonk() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.55)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var tt := float(i) / float(SAMPLE_RATE)
		var t := float(i) / float(count)
		var bonk := (
			sin(TAU * lerpf(210.0, 68.0, minf(tt * 9.0, 1.0)) * tt) * 0.65 * exp(-tt * 14.0)
			+ (sin(TAU * 485.0 * tt) * 0.3 + sin(TAU * 1140.0 * tt) * 0.18) * exp(-tt * 10.0)
		)
		var wobble_f := 420.0 + 135.0 * sin(TAU * 9.5 * tt)
		phase += TAU * wobble_f / float(SAMPLE_RATE)
		var dizzy := sin(phase) * minf(maxf(tt - 0.06, 0.0) * 14.0, 1.0) * pow(1.0 - t, 1.1) * 0.38
		buf[i] = clampf(bonk + dizzy, -1.0, 1.0) * 0.85
	return _make_wav(buf)
