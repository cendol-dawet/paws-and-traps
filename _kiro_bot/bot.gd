extends Node
## Bot uji Zone 1 (SEMENTARA, dihapus akhir sesi). Menggerakkan kucing HANYA lewat input pemain asli
## (Input.action_press: WASD analog relatif kamera, Shift, E, F, Space). Tanpa teleport, tanpa kebal, trap tidak dimatikan.
## Mode: a = jalan + baca tell, b = sprint + baca tell, c = lari lurus tanpa membaca.
## Bot a/b hanya bereaksi pada trap SETELAH tell (wind-up) dimulai, dengan jeda reaksi REACT dtk.

const ZONE := "res://scenes/zone_1_street.tscn"
const REACT: float = 0.25
const TrapRhythmS = preload("res://scripts/traps/trap_rhythm.gd")

var mode := "a"
var cat: CharacterBody3D
var zone: Node3D
var t := 0.0
var route: Array = []
var wi := 0
var running := false
var done := false
var deaths: Array = []
var trap_prev := {}
var tell_start := {}      # trap -> t wind-up mulai (terakhir)
var stats := {}           # trap -> Dictionary
var handler := ""         # trap yang sedang ditangani
var h_state := {}
var react_queue := {}     # trap -> t boleh bereaksi
var dead_prev := false
var deaths_at := {}
var assist := {}          # mode c: trap yang dibantu setelah mati 2x
var stuck_t := 0.0
var last_pos := Vector3.ZERO
var press_once: Array[String] = []
var released: Array[String] = []
var events: Array[String] = []
var max_time := 420.0
var sprint_hold := false
var wait_until_t := -1.0
var got_over_hole_open := false
var cps: Array[String] = []
var exit_hit := false
var extra_tests := false
var sheet := false
var snap_queue: Array = []
var snap_done := {}
var snap_frames := 0
var snap_busy := false
var warm_frames := 40


func _ready() -> void:
	process_physics_priority = -100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			mode = a.substr(5)
		if a == "tests":
			extra_tests = true
		if a == "sheet":
			sheet = true
	TrapRhythmS.trace = true
	_start.call_deferred()


func _start() -> void:
	GameManager.reset_progress()
	zone = (load(ZONE) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(zone)
	get_tree().current_scene = zone
	await get_tree().physics_frame
	await get_tree().physics_frame
	cat = zone.get_node("PlayerCat") as CharacterBody3D
	var exit_area: Area3D = zone.get_node("GrandEstateGate/ZoneExit")
	exit_area.body_entered.connect(func(b: Node3D) -> void:
		if b == cat:
			exit_hit = true)
	# Jangan pindah scene saat menang (bot tetap mengamati); hentikan setelah exit
	if exit_area.body_entered.is_connected(Callable(zone, "_on_zone_exit_entered")):
		exit_area.body_entered.disconnect(Callable(zone, "_on_zone_exit_entered"))
	route = _route()
	wi = 0
	if mode == "tests":
		await _run_tests()
		print("BOT_DONE")
		get_tree().quit()
		return
	running = true
	print("BOT_START mode=", mode)


# ------------------------------------------------------------------ foto contact sheet (render hanya saat memotret)
func _snap(n: String) -> void:
	if not sheet or snap_done.has(n):
		return
	snap_done[n] = true
	snap_queue.append(n)
	_ev("SNAP_REQ %s cat=%s" % [n, str(cat.global_position.snappedf(0.01))])


func _process(_d: float) -> void:
	if not sheet:
		return
	if warm_frames > 0:
		warm_frames -= 1
		RenderingServer.render_loop_enabled = true
		if warm_frames == 0:
			RenderingServer.render_loop_enabled = false
		return
	if not snap_busy and not snap_queue.is_empty():
		snap_busy = true
		snap_frames = 0
		RenderingServer.render_loop_enabled = true
	elif snap_busy:
		snap_frames += 1
		if snap_frames >= 4:
			var n: String = snap_queue.pop_front()
			var img := get_viewport().get_texture().get_image()
			img.save_png("/tmp/kb/sheet/%s.png" % n)
			print("SNAP ", n, " t=", snappedf(t, 0.01), " cat=", cat.global_position.snappedf(0.01))
			snap_busy = false
			if snap_queue.is_empty():
				RenderingServer.render_loop_enabled = false


func _sheet_triggers() -> void:
	var y := cat.global_position.y
	var p := _p2()
	var sh := cat.get_node_or_null("CatSunShadow")
	var shade: float = float(sh.get("shade_amount")) if sh != null else 0.0
	if t > 1.2 and t < 4.0 and shade > 0.9 and p.y > 1.0:
		_snap("07_bayangan_teduh")
	if t > 4.0 and shade < 0.1 and not cat.get("is_climbing") and cat.is_on_floor() and y < 0.2:
		_snap("08_bayangan_terang")
	if _ph("Seg1_CarAlarm") == TrapRhythm.Phase.COMMIT and y > 1.0:
		_snap("01_babak1_alarm_atap")
	if _ph("Seg2_Mailbox") == TrapRhythm.Phase.COMMIT and handler == "Seg2_Mailbox" and t - float(tell_start.get("Seg2_Mailbox", 0.0)) > 0.85:
		_snap("02_babak2_krat")
	if cat.get("is_climbing") == true and p.x > 12.0 and p.x < 15.0 and float(cat.get("_climb_t")) > 0.28:
		_snap("10_manjat")
	if _ph("ForkRight_ChainedDog") == TrapRhythm.Phase.RECOVERY and p.x > 17.0:
		_snap("03_babak3_simanis")
	if _ph("Seg3_SandalEmak") == TrapRhythm.Phase.COMMIT and float(_trap("Seg3_SandalEmak").get("_fly_t")) > 0.22:
		_snap("05_lemparan_sandal")
	if cat.get("is_sprinting") == true and float(cat.get("sprint_blend")) > 0.8 and p.y < -76.0:
		_snap("09_sprint")
	if p.y < -95.0 and p.y > -100.0:
		_snap("06_babak5_final")
	if _ph("Seg3_TrashCanLeftToRight") == TrapRhythm.Phase.COMMIT and float(_trap("Seg3_TrashCanLeftToRight").get("phase_time")) > 0.25:
		_snap("11_babak4_tong")
	if p.distance_to(Vector2(-1.0, -71.1)) < 1.6 and p.y > -71.4:
		_snap("12_cp5_bendera")


# ------------------------------------------------------------------ rute
## Titik: {p: Vector2(x,z), e: true (panjat E di sini), cp: id, tag}
func _route() -> Array:
	var r: Array = []
	r.append({"p": Vector2(-0.8, 3.5)})
	r.append({"p": Vector2(-1.0, -0.5)})
	r.append({"p": Vector2(-1.0, -6.5)})
	if mode == "c":
		r.append({"p": Vector2(2.2, -8.4)})
		r.append({"p": Vector2(2.2, -12.6)})
	else:
		r.append({"p": Vector2(0.3, -8.6)})
		r.append({"p": Vector2(0.3, -9.4), "e": true, "tag": "alarm_roof"})
		r.append({"p": Vector2(0.9, -11.3), "tag": "alarm_wait"})
		r.append({"p": Vector2(1.1, -12.9)})
	r.append({"p": Vector2(0.0, -16.0)})
	r.append({"p": Vector2(0.4, -18.4), "cp": "z1_cp1"})
	r.append({"p": Vector2(6.5, -18.4)})
	r.append({"p": Vector2(10.5, -18.4)})
	r.append({"p": Vector2(12.9, -18.4), "e": true})
	r.append({"p": Vector2(14.3, -18.4)})
	r.append({"p": Vector2(15.6, -18.6)})
	r.append({"p": Vector2(19.8, -19.4)})
	r.append({"p": Vector2(19.8, -22.2), "cp": "z1_cp2"})
	r.append({"p": Vector2(19.6, -32.3), "e": true})
	r.append({"p": Vector2(19.6, -33.0)})
	r.append({"p": Vector2(19.6, -34.6)})
	if mode == "c":
		r.append({"p": Vector2(18.4, -36.4), "tag": "manis_c"})
	else:
		r.append({"p": Vector2(18.4, -36.4), "tag": "manis_meow"})
	r.append({"p": Vector2(15.5, -37.0), "sprint": mode != "c"})
	r.append({"p": Vector2(9.0, -37.4), "sprint": mode != "c"})
	r.append({"p": Vector2(6.2, -38.6)})
	r.append({"p": Vector2(6.2, -40.6), "cp": "z1_cp3"})
	r.append({"p": Vector2(5.6, -45.0)})
	r.append({"p": Vector2(5.5, -52.0)})
	r.append({"p": Vector2(5.4, -58.6)})
	r.append({"p": Vector2(5.4, -63.0)})
	r.append({"p": Vector2(6.0, -64.9), "cp": "z1_cp4"})
	r.append({"p": Vector2(4.6, -70.1)})
	r.append({"p": Vector2(0.3, -70.15)})
	r.append({"p": Vector2(-1.0, -71.3), "cp": "z1_cp5"})
	if mode == "c" and not assist.has("Final_SandalRain"):
		r.append({"p": Vector2(-1.5, -104.5)})
		r.append({"p": Vector2(-1.5, -110.5)})
	else:
		if mode == "c":
			_st("Final_SandalRain")["answer"] = "neduh lalu sprint (dibantu setelah mati 2x)"
		r.append({"p": Vector2(-1.0, -71.3), "tag": "rain_a"})
		r.append({"p": Vector2(-1.0, -86.7), "tag": "rain_b", "sprint": true})
		r.append({"p": Vector2(-1.5, -104.5), "sprint": true})
		r.append({"p": Vector2(-1.5, -110.5)})
	return r


# ------------------------------------------------------------------ input
func _set_axis(pos_a: String, neg_a: String, v: float) -> void:
	if v > 0.02:
		Input.action_press(pos_a, clampf(v, 0.0, 1.0))
		Input.action_release(neg_a)
	elif v < -0.02:
		Input.action_press(neg_a, clampf(-v, 0.0, 1.0))
		Input.action_release(pos_a)
	else:
		Input.action_release(pos_a)
		Input.action_release(neg_a)


func _steer(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		_set_axis("move_right", "move_left", 0.0)
		_set_axis("move_back", "move_forward", 0.0)
		return
	dir = dir.normalized()
	var cb: Basis = (cat.get("camera_pivot") as Node3D).global_transform.basis
	var right := Vector2(cb.x.x, cb.x.z).normalized()
	var back := Vector2(cb.z.x, cb.z.z).normalized()
	_set_axis("move_right", "move_left", dir.dot(right))
	_set_axis("move_back", "move_forward", dir.dot(back))


func _tap(action: String) -> void:
	Input.action_press(action)
	press_once.append(action)


func _release_taps() -> void:
	for a in released:
		Input.action_release(a)
	released = press_once.duplicate()
	press_once.clear()


func _release_all() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back", "sprint", "jump", "interact", "meow"]:
		Input.action_release(a)


# ------------------------------------------------------------------ util
func _p2() -> Vector2:
	return Vector2(cat.global_position.x, cat.global_position.z)


func _trap(n: String) -> Node3D:
	return zone.get_node_or_null("Traps/" + n) as Node3D


func _ph(n: String) -> int:
	var tr := _trap(n)
	return int(tr.get("phase")) if tr != null and tr.get("phase") != null else -1


func _st(n: String) -> Dictionary:
	if not stats.has(n):
		stats[n] = {"tells": [], "real": 0, "fake": 0, "followups": 0, "deaths": 0, "answer": "", "returns": [], "first": ""}
	return stats[n]


func _ev(s: String) -> void:
	var line := "%7.2f %s" % [t, s]
	events.append(line)
	print("EV ", line)


# ------------------------------------------------------------------ pengamat trap
func _observe() -> void:
	for tr in get_tree().get_nodes_in_group("traps"):
		var n: String = tr.name
		var ph := int(tr.get("phase")) if tr.get("phase") != null else -1
		var prev := int(trap_prev.get(n, -1))
		if ph != prev:
			if ph == TrapRhythm.Phase.WINDUP:
				tell_start[n] = t
				var fake: bool = tr.get("is_fake_run") == true
				var fu: bool = tr.get("is_followup") == true
				var s := _st(n)
				if fake:
					s["fake"] += 1
				else:
					s["real"] += 1
				if fu:
					s["followups"] += 1
				react_queue[n] = t + REACT
				_ev("TELL %s fake=%s followup=%s cat=%s" % [n, fake, fu, str(_p2().snappedf(0.01))])
			elif ph == TrapRhythm.Phase.COMMIT and prev == TrapRhythm.Phase.WINDUP:
				var d := t - float(tell_start.get(n, t))
				(_st(n)["tells"] as Array).append(snappedf(d, 0.01))
				_ev("COMMIT %s tell=%.2f cat=%s" % [n, d, str(_p2().snappedf(0.01))])
			elif ph == TrapRhythm.Phase.COOLDOWN and prev == TrapRhythm.Phase.WINDUP:
				_ev("FAKE_END %s" % n)
			trap_prev[n] = ph
		# gerak kembali mobil: tell kembali terakhir
		var ret: bool = tr.get("returning") == true or tr.get("_returning") == true
		var rkey := n + "_retflag"
		if ret != bool(trap_prev.get(rkey, false)):
			trap_prev[rkey] = ret
			if ret:
				trap_prev[n + "_ret_t"] = t
				_ev("RETURN_TELL %s cat=%s" % [n, str(_p2().snappedf(0.01))])
		var lrt: Variant = tr.get("last_return_tell")
		if lrt != null and float(lrt) > 0.0 and float(trap_prev.get(n + "_lrt", -1.0)) != float(lrt):
			trap_prev[n + "_lrt"] = float(lrt)
			(_st(n)["returns"] as Array).append(snappedf(float(lrt), 0.01))
			_ev("RETURN_MOVE %s tell=%.2f" % [n, float(lrt)])
	# Perang Sandal: tell per lemparan = lengan keluar (ancang-ancang) → sandal mendarat (hitbox hanya di akhir jatuh)
	var rain := _trap("Final_SandalRain")
	if rain != null:
		var arms: Array = rain.get("_arms")
		for i in arms.size():
			# ancang-ancang baru = wind_t berubah (tangan keluar memegang sandal)
			var wt: Variant = (arms[i] as Dictionary).get("wind_t")
			var key := "rain_wind%d" % i
			if wt != null and (not trap_prev.has(key) or float(trap_prev[key]) != float(wt)):
				trap_prev[key] = float(wt)
				trap_prev["rain_out%d" % i] = t
		var fl: Array = rain.get("_flying")
		for f in fl:
			var fd: Dictionary = f
			if not fd.has("_bot_out"):
				# saat lepas: ambil waktu lengan keluar terbaru di sisi jendela pelempar (sebelum lepas)
				var fx: float = (fd["from"] as Vector3).x
				var best := -1.0
				for i in arms.size():
					var face: Vector3 = (arms[i] as Dictionary)["face"]
					if signf(face.x + 1.0) == signf(fx + 1.0) and trap_prev.has("rain_out%d" % i):
						best = maxf(best, float(trap_prev["rain_out%d" % i]))
				fd["_bot_out"] = best
			if fd.get("landed", false) and not fd.has("_bot_seen"):
				fd["_bot_seen"] = true
				if float(fd["_bot_out"]) > 0.0 and not fd.has("quiet"):
					(_st("Final_SandalRain")["tells"] as Array).append(snappedf(t - float(fd["_bot_out"]), 0.01))
	# Got: lubang terbuka saat kucing di atas lintasan lubang
	var got := _trap("Seg3_ManholeLeftCombo")
	if got != null:
		var ol: Array = got.get("open_log")
		if ol.size() > int(trap_prev.get("got_open_n", 0)):
			trap_prev["got_open_n"] = ol.size()
			_ev("GOT_OPEN %s" % ol[ol.size() - 1])
			_snap("04_got_terbuka")


# ------------------------------------------------------------------ loop
func _physics_process(delta: float) -> void:
	_release_taps()
	if not running or done:
		return
	t += delta
	_observe()
	if sheet:
		_sheet_triggers()
	for e in GameManager.unlocked_checkpoints:
		var id := str(e.get("id", ""))
		if not cps.has(id):
			cps.append(id)
			_ev("CHECKPOINT %s" % id)
	if cat.is_dead:
		if not dead_prev:
			dead_prev = true
			var k: Node = cat.get("_killer")
			var kn: String = k.name if k != null else "?"
			deaths.append("%s@%s" % [kn, str(_p2().snappedf(0.1))])
			deaths_at[kn] = int(deaths_at.get(kn, 0)) + 1
			_st(kn)["deaths"] += 1
			if _st(kn)["first"] == "":
				_st(kn)["first"] = "MATI"
			_ev("DEATH by %s caption=%s" % [kn, str(cat.get("_death_caption"))])
			if mode == "c" and int(deaths_at[kn]) >= 2:
				assist[kn] = true
			handler = ""
			h_state = {}
			_release_all()
		return
	if dead_prev:
		dead_prev = false
		_resume_after_respawn()
	if t > max_time or deaths.size() > 24:
		_finish("timeout/deaths")
		return
	if exit_hit:
		_finish("exit")
		return
	# reaksi trap (a/b, atau c yang dibantu)
	if handler == "":
		for n in react_queue.keys():
			if t >= float(react_queue[n]):
				react_queue.erase(n)
				if _can_handle(n):
					handler = n
					h_state = {"t0": t}
					route_state = {}
					_st(n)["answer"] = _answer_name(n)
					_ev("REACT %s" % n)
				break
	var sprint := mode == "b"
	var dir := Vector2.ZERO
	if handler != "":
		var res: Dictionary = _handle(handler, delta)
		if res.get("done", false):
			_ev("HANDLED %s" % handler)
			handler = ""
			h_state = {}
			route_state = {}
		else:
			dir = res.get("dir", Vector2.ZERO)
			sprint = res.get("sprint", sprint)
	if handler == "":
		var r := _follow(delta)
		dir = r.get("dir", Vector2.ZERO)
		sprint = r.get("sprint", sprint) or sprint
	if mode == "c":
		sprint = true
	if sprint:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")
	_steer(dir)
	# macet
	if cat.global_position.distance_to(last_pos) > 0.6:
		last_pos = cat.global_position
		stuck_t = 0.0
	else:
		stuck_t += delta
		if stuck_t > 14.0:
			_finish("STUCK at %s wi=%d handler=%s" % [str(_p2().snappedf(0.1)), wi, handler])


func _resume_after_respawn() -> void:
	route = _route()
	var cp_id := ""
	var best := INF
	for e in GameManager.unlocked_checkpoints:
		var pos: Vector3 = e.get("position", Vector3.ZERO)
		var d := Vector2(pos.x, pos.z).distance_to(_p2())
		if d < best:
			best = d
			cp_id = str(e.get("id", ""))
	wi = 0
	if best < 3.0:
		for i in route.size():
			if str(route[i].get("cp", "")) == cp_id:
				wi = i + 1
	h_state = {}
	route_state = {}
	_ev("RESPAWN at %s -> wi=%d" % [str(_p2().snappedf(0.1)), wi])


var route_state := {}


func _follow(_delta: float) -> Dictionary:
	if wi >= route.size():
		return {"dir": Vector2(0, -1)}
	var w: Dictionary = route[wi]
	var target: Vector2 = w["p"]
	var tag := str(w.get("tag", ""))
	# tag khusus
	if tag == "manis_meow" or (tag == "manis_c" and assist.has("ForkRight_ChainedDog")):
		if tag == "manis_c":
			_st("ForkRight_ChainedDog")["answer"] = "meong (dibantu setelah mati 2x)"
		return _do_manis(target)
	if tag == "rain_a" or tag == "rain_b":
		return _do_rain(target, tag)
	if tag == "alarm_wait":
		# di atas atap: tunggu mobil selesai mundur & pintu terbanting (bukan saat wind-up/commit), lalu lanjut
		var ph := _ph("Seg1_CarAlarm")
		if cat.global_position.y > 0.6 and (ph == TrapRhythm.Phase.WINDUP or ph == TrapRhythm.Phase.COMMIT):
			return {"dir": Vector2.ZERO}
	var d := target - _p2()
	if w.get("e", false):
		# panjat: dekati titik, tekan E saat prompt muncul
		if cat.get("is_climbing") == true:
			if not route_state.has("y0"):
				route_state["y0"] = cat.global_position.y
			route_state["climbed"] = true
			return {"dir": Vector2.ZERO}
		if route_state.get("climbed", false) and cat.is_on_floor() and cat.global_position.y > 0.3:
			route_state = {}
			_ev("CLIMBED at %s y=%.2f" % [str(_p2().snappedf(0.1)), cat.global_position.y])
			wi += 1
			return {"dir": Vector2.ZERO}
		var tgt: Vector3 = cat.get("_climb_target")
		if tgt != Vector3.INF and d.length() < 1.6:
			_tap("interact")
		if d.length() < 0.15:
			# hadapkan ke arah rute berikut lalu tekan E
			var nx: Vector2 = route[mini(wi + 1, route.size() - 1)]["p"]
			return {"dir": (nx - _p2()).normalized() * 0.3}
		return {"dir": d}
	if d.length() < 0.3:
		wi += 1
		route_state = {}
		return _follow(_delta)
	return {"dir": d, "sprint": w.get("sprint", false)}


func _finish(why: String) -> void:
	done = true
	_release_all()
	var rn := _trap("Final_SandalRain")
	if rn != null:
		_st("Final_SandalRain")["real"] = int(rn.get("throw_count"))
	print("BOT_RESULT mode=%s why=%s time=%.1f deaths=%d exit=%s cps=%s" % [mode, why, t, deaths.size(), exit_hit, str(cps)])
	print("BOT_DEATHS ", deaths)
	for n in stats.keys():
		var s: Dictionary = stats[n]
		var first: String = s["first"] if s["first"] != "" else ("LOLOS" if (s["real"] + s["fake"]) > 0 else "-")
		print("BOT_TRAP %-26s terpicu_nyata=%d tipuan=%d susulan=%d tell=%s kembali=%s mati=%d hasil_pertama=%s jawaban=%s" % [
			n, s["real"], s["fake"], s["followups"], str(s["tells"]), str(s["returns"]), s["deaths"], first, s["answer"]])
	print("BOT_CHAIN car=%s dog=%s" % [str(zone.get("chain_car_count")), str(zone.get("chain_dog_count"))])
	var got := _trap("Seg3_ManholeLeftCombo")
	if got != null:
		print("BOT_GOT trigger_log=", got.get("trigger_log"))
		print("BOT_GOT open_log=", got.get("open_log"))
	if extra_tests:
		await _run_tests()
	print("BOT_DONE")
	get_tree().quit()


# ------------------------------------------------------------------ jawaban per trap
func _answer_name(n: String) -> String:
	match n:
		"Seg1_TurnSignalCar": return "minggir ke halaman"
		"Seg1_CarAlarm": return "naik atap"
		"Seg2_Mailbox": return "berlindung di balik krat galon"
		"Seg2_StreetLamp": return "keluar dari garis jatuh"
		"Seg3_HoppingCan": return "sprint menjauh"
		"Seg3_RunawayBox": return "lompati"
		"ForkRight_ChainedDog": return "meong"
		"Seg3_Mailbox": return "tong Si Manis"
		"Seg3_TrashCanLeftToRight": return "tunggu lalu waspada balik"
		"Seg3_ManholeLeftCombo": return "pilih lajur tembok"
		"Seg3_SandalEmak": return "terus bergerak"
		"Final_SandalRain": return "neduh lalu sprint"
	return "-"


func _can_handle(n: String) -> bool:
	if mode == "c" and not assist.has(n):
		return false
	var tr := _trap(n)
	if tr == null:
		return false
	var dist := tr.global_position.distance_to(cat.global_position)
	match n:
		"Seg1_TurnSignalCar": return dist < 7.0
		"Seg1_CarAlarm": return dist < 7.0 and cat.global_position.y < 0.6
		"Seg2_Mailbox": return dist < 6.0
		"Seg2_StreetLamp": return dist < 5.0 and tr.get("is_fake_run") != true
		"Seg3_HoppingCan": return dist < 6.0
		"Seg3_RunawayBox": return dist < 6.0
		"Seg3_TrashCanLeftToRight": return dist < 9.0
		"Seg3_ManholeLeftCombo": return dist < 6.0
		"Seg3_SandalEmak": return dist < 9.0
		"Seg3_Mailbox": return false
		"ForkRight_ChainedDog": return false
	return false


func _handle(n: String, delta: float) -> Dictionary:
	var tr := _trap(n)
	var ph := _ph(n)
	var p := _p2()
	var el: float = t - float(h_state.get("t0", t))
	match n:
		"Seg1_TurnSignalCar":
			# minggir ke halaman lewat pintu pagar (z −1,0); tunggu mobil selesai menyapu & parkir lagi
			var busy: bool = ph == TrapRhythm.Phase.WINDUP or ph == TrapRhythm.Phase.COMMIT or ph == TrapRhythm.Phase.RECOVERY or tr.get("returning") == true
			if not h_state.has("plan"):
				h_state["plan"] = "yard" if p.y > -2.6 else "ahead"
			if h_state["plan"] == "ahead":
				if p.y < -6.4:
					return {"done": true}
				return {"dir": Vector2(-1.0, -6.6) - p, "sprint": true}
			if not h_state.get("in", false):
				var gate := Vector2(-2.3, -1.0)
				var inside := Vector2(-3.6, -1.0)
				if p.x > -2.45:
					return {"dir": gate - p + Vector2(-0.6, 0.0), "sprint": true}
				if p.distance_to(inside) > 0.25:
					return {"dir": inside - p}
				h_state["in"] = true
			if busy or el < 0.6:
				return {"dir": Vector2.ZERO}
			if p.x < -2.0:
				return {"dir": Vector2(-1.0, -1.2) - p, "sprint": true}
			return {"done": true}
		"Seg1_CarAlarm":
			# naik atap: hadap badan mobil (sisi selatan) dan E
			if cat.global_position.y > 0.6 or cat.get("is_climbing") == true:
				return {"done": true}
			var face := Vector2(clampf(p.x, -1.0, 0.6), -9.3)
			if el > 2.5:
				return {"done": true}
			if cat.get("_climb_target") != Vector3.INF:
				_tap("interact")
			return {"dir": face - p}
		"Seg2_Mailbox":
			var hide := Vector2(8.3, -18.5)
			var busy2: bool = ph == TrapRhythm.Phase.WINDUP or ph == TrapRhythm.Phase.COMMIT
			if busy2 or el < 0.4:
				if p.distance_to(hide) > 0.12:
					return {"dir": hide - p, "sprint": p.distance_to(hide) > 1.0}
				return {"dir": Vector2.ZERO}
			return {"done": true}
		"Seg2_StreetLamp":
			return _dodge_lamp(tr, ph, p)
		"Seg3_HoppingCan":
			# sprint menjauh (utara) sampai tong capek / pulang
			if ph == TrapRhythm.Phase.WINDUP or ph == TrapRhythm.Phase.COMMIT:
				var cc := tr.get_node_or_null("Carrier") as Node3D
				var cpos := cc.global_position if cc != null else tr.global_position
				var away := p - Vector2(cpos.x, cpos.z)
				return {"dir": Vector2(clampf(away.x, -0.6, 0.6), away.y).normalized(), "sprint": true}
			return {"done": true}
		"Seg3_RunawayBox":
			# lompati: bila kucing akan berada di lajur kabur saat commit, lompat ±0,5 dtk sesudah tell
			var tl := float(tell_start.get(n, t))
			var box_z := tr.global_position.z
			if ph == TrapRhythm.Phase.WINDUP or ph == TrapRhythm.Phase.COMMIT:
				var near_lane := absf(p.y - box_z) < 1.6
				if near_lane and not h_state.get("jumped", false) and t - tl >= 0.5:
					h_state["jumped"] = true
					_tap("jump")
				if not near_lane and p.y > box_z and not h_state.get("jumped", false):
					return {"dir": Vector2.ZERO}
				return {"dir": Vector2(0, -1)}
			if el > 0.3:
				return {"done": true}
			return {"dir": Vector2(0, -1)}
		"Seg3_TrashCanLeftToRight":
			# tunggu (mundur dari lajur bila perlu) sampai tong pulang; waspada gelinding balik
			var lane_z := tr.global_position.z
			var homing: bool = float(tr.get("_home_t")) >= 0.0
			var calm: bool = (ph == TrapRhythm.Phase.COOLDOWN or ph == TrapRhythm.Phase.IDLE or ph == TrapRhythm.Phase.TELL) and not homing
			if calm and el > 0.5:
				return {"done": true}
			if p.y < lane_z - 0.9:
				return {"dir": Vector2(0, -1), "sprint": true}
			if p.y < lane_z + 1.3:
				return {"dir": Vector2(0, 1), "sprint": true}
			return {"dir": Vector2.ZERO}
		"Seg3_ManholeLeftCombo":
			# pilih lajur tembok (x 4,45) sampai lewat lubang
			var hz := tr.global_position.z
			if p.y < hz - 1.0:
				return {"done": true}
			return {"dir": Vector2(4.45, hz - 1.4) - p}
		"Seg3_SandalEmak":
			# terus bergerak menyusuri rute (tidak berhenti di zona Emak)
			if el > 2.5 or ph == TrapRhythm.Phase.COOLDOWN:
				return {"done": true}
			var r := _follow(delta)
			var dd: Vector2 = r.get("dir", Vector2.ZERO)
			if dd.length_squared() < 0.01:
				dd = Vector2(0, -1)
			return {"dir": dd}
	return {"done": true}


## Lampu: keluar dari garis jatuh (pita sepanjang arah bidikan terkunci), tunggu tergeletak, lalu lanjut
func _dodge_lamp(tr: Node3D, ph: int, p: Vector2) -> Dictionary:
	if ph == TrapRhythm.Phase.RECOVERY or ph == TrapRhythm.Phase.COOLDOWN or ph == TrapRhythm.Phase.IDLE or ph == TrapRhythm.Phase.TELL:
		return {"done": true}
	var aim := tr.get_node_or_null("Aim") as Node3D
	var yaw: float = aim.global_rotation.y if aim != null else tr.global_rotation.y
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var base := Vector2(tr.global_position.x, tr.global_position.z)
	var rel := p - base
	var along := rel.dot(fwd)
	var side := rel.dot(Vector2(-fwd.y, fwd.x))
	if along < -0.5 or along > 4.2 or absf(side) > 1.1:
		return {"dir": Vector2.ZERO}
	var sgn := signf(side) if absf(side) > 0.05 else -1.0
	return {"dir": Vector2(-fwd.y, fwd.x) * sgn, "sprint": true}


## Si Manis + Kotak Surat 2: Meong dari luar lingkaran searah tong (anjing tersentak ke tong, tong menutup kotak surat),
## lalu sprint melintas saat anjing terjungkal.
func _do_manis(spot: Vector2) -> Dictionary:
	var dog := _trap("ForkRight_ChainedDog")
	var p := _p2()
	var st := route_state
	if not st.has("phase"):
		st["phase"] = "go"
	match str(st["phase"]):
		"go":
			if p.distance_to(spot) > 0.25:
				return {"dir": spot - p}
			st["phase"] = "face"
			st["t"] = t
		"face":
			var to_dog := Vector2(dog.global_position.x, dog.global_position.z) - p
			if t - float(st["t"]) < 0.12:
				return {"dir": to_dog.normalized() * 0.25}
			if float(cat.get("_meow_cd")) <= 0.0:
				_tap("meow")
				_st("ForkRight_ChainedDog")["answer"] = "meong"
				_st("Seg3_Mailbox")["answer"] = "tong Si Manis"
				_ev("MEOW at %s" % str(p.snappedf(0.01)))
				st["phase"] = "watch"
				st["t"] = t
			return {"dir": Vector2.ZERO}
		"watch":
			var ph := int(dog.get("phase"))
			if ph == TrapRhythm.Phase.RECOVERY:
				if not st.has("rec_t"):
					st["rec_t"] = t
					_ev("MANIS tumble rec=%s jam=%s" % [str(dog.get("_rec")), str(zone.get("_jam_t"))])
				if t - float(st["rec_t"]) >= REACT:
					st["phase"] = "run"
			if t - float(st["t"]) > 6.0:
				st["phase"] = "face"
				st["t"] = t
			return {"dir": Vector2.ZERO}
		"run":
			wi += 1
			route_state = {"sprint_through": true}
			return {"dir": Vector2(-1, 0), "sprint": true}
	return {"dir": Vector2.ZERO}


## Final: tunggu paruh A damai (pola tetap 9,4 dtk), sprint ke pos ronda; tunggu B damai, sprint ke gerbang
func _do_rain(spot: Vector2, tag: String) -> Dictionary:
	var rain := _trap("Final_SandalRain")
	var p := _p2()
	var half := 0 if tag == "rain_a" else 1
	if not route_state.has("arrived"):
		if p.distance_to(spot) > 0.3:
			return {"dir": spot - p, "sprint": tag == "rain_b"}
		route_state["arrived"] = t
		_st("Final_SandalRain")["answer"] = "neduh lalu sprint"
	var dry := int(rain.call("dry_half"))
	var cyc: float = fposmod(float(rain.get("t")), 9.4)
	var start := 0.0 if half == 0 else 4.5
	var since := cyc - start
	if dry == half and since >= REACT and since < 1.2:
		_ev("RAIN go half=%d cyc=%.2f" % [half, cyc])
		wi += 1
		route_state = {}
		return {"dir": Vector2(0, -1), "sprint": true}
	return {"dir": Vector2.ZERO}


# ------------------------------------------------------------------ uji tambahan (panjat, stamina, meong, respawn)
func _wait_phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _walk_to(target: Vector2, sprint: bool = false, timeout: float = 6.0) -> void:
	var t0 := Time.get_ticks_msec()
	var el := 0.0
	while _p2().distance_to(target) > 0.25 and el < timeout:
		if sprint:
			Input.action_press("sprint")
		_steer(target - _p2())
		await get_tree().physics_frame
		el += 1.0 / 60.0
	_steer(Vector2.ZERO)
	Input.action_release("sprint")


func _run_tests() -> void:
	print("TEST_BEGIN")
	await _wait_phys(30)
	# 1) Panjat E: E ditekan 0,1 dtk SEBELUM prompt valid (buffer), arah tetap ditekan → momentum diteruskan
	# 0) Meong lebih dulu (Anjing Pagar, ATTACK) selagi masih di start
	var dogf := _trap("Seg1_DogFence")
	await _walk_to(Vector2(1.0, 6.6))
	var wt := 0
	while wt < 600 and not (int(dogf.get("phase")) == TrapRhythm.Phase.IDLE or int(dogf.get("phase")) == TrapRhythm.Phase.TELL):
		await get_tree().physics_frame
		wt += 1
	_steer(Vector2(-1.0, -0.9))
	await _wait_phys(5)
	_steer(Vector2.ZERO)
	await _wait_phys(3)
	var ph0 := int(dogf.get("phase"))
	_tap("meow")
	await _wait_phys(2)
	var cd1 := float(cat.get("_meow_cd"))
	var lured := false
	for i in 30:
		await get_tree().physics_frame
		if int(dogf.get("phase")) == TrapRhythm.Phase.WINDUP or int(dogf.get("phase")) == TrapRhythm.Phase.COMMIT:
			lured = lured or dogf.get("lured") == true
	_tap("meow")
	await _wait_phys(2)
	var cd2 := float(cat.get("_meow_cd"))
	print("TEST meong: target=Anjing Pagar fase sebelum=%d terpancing(wind-up karena meong)=%s cooldown=%.2f dtk; F kedua saat cooldown → cooldown=%.2f (tidak reset/tidak berbunyi)" % [
		ph0, str(lured), cd1, cd2])
	await _wait_phys(60)
	await _walk_to(Vector2(-2.2, 4.5))
	await _walk_to(Vector2(-2.3, 2.6))
	var faced := 0
	var pressed_at := -1
	var started_at := -1
	var frame := 0
	while frame < 240:
		_steer(Vector2(1, 0.02))
		if pressed_at < 0 and _p2().x > -0.95:
			Input.action_press("interact")
			pressed_at = frame
			print("TEST climb_buffer: saat E ditekan, titik panjat valid=%s (tepi mobil ±%.2f m)" % [str(cat.get("_climb_target") != Vector3.INF), 0.6 - _p2().x])
		elif pressed_at >= 0 and frame == pressed_at + 1:
			Input.action_release("interact")
		await get_tree().physics_frame
		frame += 1
		if cat.get("is_climbing") == true and started_at < 0:
			started_at = frame
			print("TEST climb_buffer: E ditekan frame %d, panjat mulai frame %d (selisih %.2f dtk), target valid saat tekan=%s" % [
				pressed_at, started_at, float(started_at - pressed_at) / 60.0, str(pressed_at >= 0)])
		if started_at >= 0 and cat.get("is_climbing") != true:
			break
	var climb_end := frame
	var y_top := cat.global_position.y
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hs := Vector2(cat.velocity.x, cat.velocity.z).length()
	print("TEST climb_E: naik=%s y=%.2f durasi=%.2f dtk, laju 2 frame setelah selesai=%.2f m/s (arah ditekan)" % [
		str(started_at >= 0), y_top, float(climb_end - started_at) / 60.0, hs])
	_steer(Vector2.ZERO)
	await _wait_phys(40)
	# turun dari mobil
	await _walk_to(Vector2(-1.0, 1.6), false, 3.0)
	await _wait_phys(30)
	# 2) Stamina habis: tahan Shift sambil lari di lajur (z 1 → −?); kunci saat 0, laju jatuh ke jalan (3,8), buka di 25%
	var lock_t := -1.0
	var el := 0.0
	var min_walk := 99.0
	var spd_sprint := 0.0
	Input.action_press("sprint")
	while el < 5.0:
		_steer(Vector2(0, 1) if int(el / 1.6) % 2 == 0 else Vector2(0, -1))
		await get_tree().physics_frame
		el += 1.0 / 60.0
		var v := Vector2(cat.velocity.x, cat.velocity.z).length()
		if cat.get("sprint_locked") == true and lock_t < 0.0:
			lock_t = el
		var since_turn := fmod(el, 1.6)
		if lock_t < 0.0:
			spd_sprint = maxf(spd_sprint, v)
		elif el - lock_t > 0.4 and since_turn > 0.35:
			min_walk = minf(min_walk, v)
	Input.action_release("sprint")
	var stop_t := el
	_steer(Vector2.ZERO)
	var unlock_t := -1.0
	var el2 := 0.0
	while el2 < 4.0:
		await get_tree().physics_frame
		el2 += 1.0 / 60.0
		if cat.get("sprint_locked") != true and unlock_t < 0.0:
			unlock_t = el2
	print("TEST stamina: habis & terkunci setelah %.2f dtk sprint (target 3,5), laju sprint maks %.2f, laju jalan saat terkunci (lurus) ≥ %.2f m/s, terbuka lagi %.2f dtk setelah terkunci (target 0,8 + 25%%×4,5 = 1,93)" % [
		lock_t, spd_sprint, min_walk, (stop_t - lock_t) + unlock_t])
	# 4) Respawn: berdiri di lajur sapuan Mobil Sein sampai mati (input asli: jalan ke lajur lalu diam)
	var died_t := -1.0
	var resp_t := -1.0
	var el3 := 0.0
	var pos_resp := Vector3.ZERO
	while el3 < 20.0:
		if died_t < 0.0:
			_steer(Vector2(-1.0, -4.5) - _p2() if _p2().distance_to(Vector2(-1.0, -4.5)) > 0.2 else Vector2.ZERO)
		else:
			_steer(Vector2.ZERO)
		await get_tree().physics_frame
		el3 += 1.0 / 60.0
		if cat.is_dead and died_t < 0.0:
			died_t = el3
			var k: Node = cat.get("_killer")
			print("TEST respawn: mati oleh %s" % (k.name if k else "?"))
		if died_t >= 0.0 and not cat.is_dead and resp_t < 0.0:
			resp_t = el3
			pos_resp = cat.global_position
			await get_tree().physics_frame
			print("TEST respawn: mati→hidup %.2f dtk (target < 2), posisi %s, grace=%.2f" % [resp_t - died_t, str(pos_resp.snappedf(0.1)), float(cat.get("_respawn_grace"))])
			break
	if died_t < 0.0:
		print("TEST respawn: tidak mati dalam 20 dtk")
	print("TEST_END")
