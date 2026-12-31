extends Node

signal deaths_changed(new_deaths: int)
signal checkpoint_reached(pos: Vector3)
signal player_respawned(player: Node3D)
signal stats_changed

const SAVE_PATH: String = "user://savegame.cfg"
const SETTINGS_PATH: String = "user://settings.cfg"
const DEFAULT_SCENE_PATH: String = "res://scenes/zone_1_street.tscn"

var deaths: int = 0
var current_checkpoint_pos: Vector3 = Vector3.ZERO
var has_checkpoint: bool = false
var current_scene_path: String = DEFAULT_SCENE_PATH
var initial_spawn_pos: Vector3 = Vector3.ZERO
var master_volume: float = 0.85
var unlocked_checkpoints: Array[Dictionary] = []

# Statistik per pemuatan zona (reset saat zona dimuat ulang, tidak disimpan)
var fish_collected: int = 0
var fish_total: int = 0


func _ready() -> void:
	_setup_input_map()
	load_settings()
	if has_save_file():
		load_progress()


func _setup_input_map() -> void:
	_register_key_action("move_left", [KEY_A, KEY_LEFT])
	_register_key_action("move_right", [KEY_D, KEY_RIGHT])
	_register_key_action("move_forward", [KEY_W, KEY_UP])
	_register_key_action("move_back", [KEY_S, KEY_DOWN])
	_register_key_action("jump", [KEY_SPACE])
	# Skill kucing: Sprint (tahan, stamina) = Shift, Meong Pancingan = F, panjat/loncat = E
	_register_key_action("sprint", [KEY_SHIFT])
	_register_key_action("meow", [KEY_F])
	_register_key_action("interact", [KEY_E])
	_register_key_action("pause_menu", [KEY_ESCAPE])

	# Gamepad: stik kiri + d-pad untuk gerak, A lompat, X/RB sprint, B panjat, Start menu
	_register_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_register_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_register_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_register_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_register_pad("move_left", [JOY_BUTTON_DPAD_LEFT])
	_register_pad("move_right", [JOY_BUTTON_DPAD_RIGHT])
	_register_pad("move_forward", [JOY_BUTTON_DPAD_UP])
	_register_pad("move_back", [JOY_BUTTON_DPAD_DOWN])
	_register_pad("jump", [JOY_BUTTON_A])
	_register_pad("sprint", [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER])
	_register_pad("interact", [JOY_BUTTON_B])
	_register_pad("meow", [JOY_BUTTON_Y])
	_register_pad("pause_menu", [JOY_BUTTON_START])


func _register_key_action(action_name: String, keys: Array[Key]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for keycode in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _register_pad(action_name: String, buttons: Array[JoyButton]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for b in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.device = -1
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _register_axis(action_name: String, axis: JoyAxis, value: float) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	InputMap.action_set_deadzone(action_name, 0.25)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	ev.device = -1
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)


## Dipanggil builder zona di _ready (setelah ikan siap): mulai hitungan baru per zona
func begin_zone_stats(total_fish: int) -> void:
	fish_collected = 0
	fish_total = total_fish
	stats_changed.emit()


func collect_fish() -> void:
	fish_collected += 1
	stats_changed.emit()


## Hentikan semua trap (dipakai saat menang agar kucing tidak "mati setelah menang")
func freeze_all_traps() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for t in get_tree().get_nodes_in_group("traps"):
		if t.has_method("freeze_trap"):
			t.call("freeze_trap")
	var traps_root := scene.get_node_or_null("Traps")
	if traps_root != null:
		traps_root.process_mode = Node.PROCESS_MODE_DISABLED
		for area in traps_root.find_children("*", "Area3D", true, false):
			(area as Area3D).set_deferred("monitoring", false)


func save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "deaths", deaths)
	config.set_value("progress", "current_checkpoint_pos", current_checkpoint_pos)
	config.set_value("progress", "has_checkpoint", has_checkpoint)
	config.set_value("progress", "current_scene_path", current_scene_path)
	config.set_value("checkpoints", "unlocked", unlocked_checkpoints)
	var err := config.save(SAVE_PATH)
	if err != OK:
		push_warning("GameManager: Gagal menyimpan progress ke %s (error %d)" % [SAVE_PATH, err])


func load_progress() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var config := ConfigFile.new()
	var err := config.load(SAVE_PATH)
	if err != OK:
		push_warning("GameManager: Gagal memuat progress dari %s (error %d)" % [SAVE_PATH, err])
		return false

	deaths = int(config.get_value("progress", "deaths", 0))
	current_checkpoint_pos = config.get_value("progress", "current_checkpoint_pos", Vector3.ZERO)
	has_checkpoint = bool(config.get_value("progress", "has_checkpoint", false))
	current_scene_path = str(config.get_value("progress", "current_scene_path", DEFAULT_SCENE_PATH))

	unlocked_checkpoints.clear()
	var saved_cps = config.get_value("checkpoints", "unlocked", [])
	if saved_cps is Array:
		for item in saved_cps:
			if item is Dictionary and item.has("id") and item.has("scene_path") and item.has("position"):
				unlocked_checkpoints.append(item)

	deaths_changed.emit(deaths)
	return true


func has_save_file() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var config := ConfigFile.new()
	return config.load(SAVE_PATH) == OK and config.has_section("progress")


func reset_progress() -> void:
	deaths = 0
	current_checkpoint_pos = Vector3.ZERO
	has_checkpoint = false
	current_scene_path = DEFAULT_SCENE_PATH
	unlocked_checkpoints.clear()
	if FileAccess.file_exists(SAVE_PATH):
		var dir := DirAccess.open("user://")
		if dir:
			dir.remove("savegame.cfg")
	deaths_changed.emit(deaths)


func set_checkpoint(pos: Vector3, cp_id: String = "", cp_label: String = "") -> void:
	current_checkpoint_pos = pos
	has_checkpoint = true
	var current_scene := get_tree().current_scene
	if current_scene and not current_scene.scene_file_path.is_empty():
		current_scene_path = current_scene.scene_file_path

	var final_id := cp_id if not cp_id.is_empty() else "%s_%d_%d" % [current_scene_path.get_file().get_basename(), int(round(pos.x)), int(round(pos.z))]
	var final_label := cp_label if not cp_label.is_empty() else final_id
	_register_unlocked_checkpoint(final_id, final_label, current_scene_path, pos)

	save_progress()
	checkpoint_reached.emit(pos)


func _register_unlocked_checkpoint(cp_id: String, cp_label: String, scene_path: String, pos: Vector3) -> void:
	for i in range(unlocked_checkpoints.size()):
		if str(unlocked_checkpoints[i].get("id", "")) == cp_id:
			unlocked_checkpoints[i]["label"] = cp_label
			unlocked_checkpoints[i]["scene_path"] = scene_path
			unlocked_checkpoints[i]["position"] = pos
			return
	unlocked_checkpoints.append({
		"id": cp_id,
		"label": cp_label,
		"scene_path": scene_path,
		"position": pos,
	})


func select_checkpoint_by_id(cp_id: String) -> String:
	for item in unlocked_checkpoints:
		if str(item.get("id", "")) == cp_id:
			current_scene_path = str(item.get("scene_path", DEFAULT_SCENE_PATH))
			current_checkpoint_pos = item.get("position", Vector3.ZERO)
			has_checkpoint = true
			save_progress()
			return current_scene_path
	return DEFAULT_SCENE_PATH


func advance_to_zone(next_scene_path: String) -> void:
	has_checkpoint = false
	current_checkpoint_pos = Vector3.ZERO
	current_scene_path = next_scene_path
	save_progress()
	get_tree().call_deferred("change_scene_to_file", next_scene_path)


func respawn_player(player: Node3D) -> void:
	deaths += 1
	deaths_changed.emit(deaths)

	if player != null:
		var base_pos: Vector3 = current_checkpoint_pos if has_checkpoint else initial_spawn_pos
		var safe_y: float = maxf(base_pos.y + (0.8 if has_checkpoint else 0.0), 0.85)
		var target_pos := Vector3(base_pos.x, safe_y, base_pos.z)
		if player is CharacterBody3D:
			(player as CharacterBody3D).velocity = Vector3.ZERO
		player.global_position = target_pos
		player_respawned.emit(player)

	if has_checkpoint or FileAccess.file_exists(SAVE_PATH):
		save_progress()


func set_master_volume(linear_value: float) -> void:
	master_volume = clampf(linear_value, 0.0, 1.0)
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		if master_volume <= 0.005:
			AudioServer.set_bus_mute(bus_idx, true)
		else:
			AudioServer.set_bus_mute(bus_idx, false)
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(master_volume))
	save_settings()


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.save(SETTINGS_PATH)


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		set_master_volume(master_volume)
		return
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		master_volume = float(config.get_value("audio", "master_volume", 0.85))
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		if master_volume <= 0.005:
			AudioServer.set_bus_mute(bus_idx, true)
		else:
			AudioServer.set_bus_mute(bus_idx, false)
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(master_volume))
