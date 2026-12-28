extends Node

const SAMPLE_RATE: int = 22050

var _sfx_jump: AudioStreamWAV
var _sfx_checkpoint: AudioStreamWAV
var _sfx_hit: AudioStreamWAV
var _sfx_tree_fall: AudioStreamWAV
var _sfx_troll: AudioStreamWAV
var _sfx_victory: AudioStreamWAV
var _bgm_stream: AudioStreamWAV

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

	# Pool SFX posisional: suara trap/dunia datang dari arahnya dan meredam dengan jarak
	for i in range(12):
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
	var p := _sfx3d_players[_sfx3d_index]
	_sfx3d_index = (_sfx3d_index + 1) % _sfx3d_players.size()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = max_dist
	p.unit_size = clampf(max_dist * 0.2, 2.0, 6.0)
	p.global_position = pos
	p.play()


func _play_sfx(stream: AudioStreamWAV, volume_db: float = -5.0) -> AudioStreamPlayer:
	if stream == null or _sfx_players.is_empty():
		return null
	var p := _sfx_players[_sfx_index]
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
		"meow": _synth_meow(0.55),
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
	}


var _named: Dictionary = {}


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


## Gonggong "GUK!": formant turun cepat + kasar
func _synth_bark() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.3)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(430.0, 190.0, pow(t, 0.6))
		phase += TAU * freq / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.5)
		var env := minf(t * 40.0, 1.0) * pow(1.0 - t, 1.6)
		var w := sin(phase) * 0.5 + sin(phase * 2.0) * 0.3 + sin(phase * 3.0) * 0.18 + lp * 0.25
		buf[i] = clampf(w * 1.6, -1.0, 1.0) * env * 0.8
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


## Meong: nada naik lalu turun ("me-oww") dengan vibrato & harmonik sengau
func _synth_meow(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var contour := sin(clampf(t * 1.25, 0.0, 1.0) * PI)
		var freq := 480.0 + 420.0 * contour + sin(t * TAU * 14.0) * 18.0
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(t * 12.0, 1.0) * pow(1.0 - t, 1.1)
		var bright := 0.25 + 0.5 * contour
		var w := sin(phase) * 0.6 + sin(phase * 2.0) * 0.3 * bright + sin(phase * 3.0) * 0.18 * bright
		buf[i] = w * env * 0.55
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
