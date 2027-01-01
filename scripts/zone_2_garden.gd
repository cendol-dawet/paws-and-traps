extends Node3D
## Revisi 14 Poin Zona 2 — Taman Mansion (6 Babak Orisinal, 6 Checkpoint, 10 Ikan, Air Fatal,
## 3 Sebab-Akibat, Generator Dinding Otomatis Anti-Buntu, Remap Save Checkpoint, Pohon Rimbun,
## Chomper Venus Flytrap, Pagar Kayu Berbilah Berpintu, Topiari Jalan Balik Tanpa Teleport,
## Dermaga & Pergola Bougainvillea, Beringin Purba Gelombang Akar & Sulur, Animasi Pintu Ganda Mansion).

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
const WorldLook = preload("res://scripts/visual/world_look.gd")
const NatureScatter = preload("res://scripts/visual/nature_scatter.gd")
const NatureKit = preload("res://scripts/visual/nature_kit.gd")
const DecorTree = preload("res://scripts/visual/decor_tree.gd")

const CUCUMBER_TRAP := preload("res://scripts/traps/cucumber_trap.gd")
const ROOT_POPUP_TRAP := preload("res://scripts/traps/root_popup_trap.gd")
const FALLING_TREE_TRAP := preload("res://scripts/traps/falling_tree_trap.gd")
const DURIAN_DROP_TRAP := preload("res://scripts/traps/durian_drop_trap.gd")
const APPLE_TREE_TRAP := preload("res://scripts/traps/apple_tree_trap.gd")
const JAW_BUSH_TRAP := preload("res://scripts/traps/jaw_bush_trap.gd")
const HANGING_POT_TRAP := preload("res://scripts/traps/hanging_pot_trap.gd")
const LAWNMOWER_TRAP := preload("res://scripts/traps/lawnmower_trap.gd")
const TOPIARY_DOG_TRAP := preload("res://scripts/traps/topiary_dog_trap.gd")
const SPRINKLER_TRAP := preload("res://scripts/traps/sprinkler_trap.gd")
const MIMOSA_BRIDGE_TRAP := preload("res://scripts/traps/mimosa_bridge_trap.gd")
const BANYAN_FINALE_TRAP := preload("res://scripts/traps/banyan_finale_trap.gd")

const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"
const ZONE_3_SCENE: String = "res://scenes/zone_3_house.tscn"

const WALL_T: float = 1.2
const HEDGE_H: float = 3.15
const FENCE_H: float = 0.9

## Daftar lantai utama [x0, x1, z0, z1] bersambung mulus — sumber tunggal generator dinding otomatis!
const FLOORS: Array = [
	[-2.6, 2.6, -21.0, 8.4],      # F0: Babak 1 Lorong Kebun Sayur & Batu Terasering
	[2.6, 25.0, -21.0, -16.0],    # F1: Babak 2 Kebun Buah Pendendam & Chomper
	[20.0, 25.0, -45.0, -21.0],   # F2: Babak 3 Lorong Rumah Kaca & Pohon Tumbang
	[25.0, 28.8, -33.6, -26.4],   # F2_GH: Ruang Rumah Kaca (Greenhouse)
	[12.0, 29.0, -61.0, -45.0],   # F3: Babak 4 Plaza Air Mancur & Kolam Koi Timur
	[-9.6, 12.0, -64.0, -51.0],   # F4: Babak 5 Danau Teratai, Dermaga & Pergola Bunga
	[-9.6, 3.0, -70.0, -64.0],    # F5: Belokan jeda menuju Babak 6
	[-3.4, 3.4, -106.0, -70.0],   # F6: Babak 6 Teras Beringin Purba & Gazebo Taman
	[-7.5, 7.5, -114.5, -106.0],  # F6_PORCH: Teras tangga GiantMansionFacade
]

## Semua halaman saku WAJIB pakai pagar kayu berbilah & bukaan pintu masuk lebar 1.2 m!
## Format: [x0, x1, z0, z1, axis, fence_coord, gap_center, gap_width]
const POCKETS: Array = [
	[-6.6, -2.6, -4.6, -0.2, "x", -2.6, -2.4, 1.25],     # Pocket 0: Babak 1 kebun pot
	[11.0, 14.8, -16.0, -13.0, "z", -16.0, 12.9, 1.25],  # Pocket 1: Babak 2 ceruk intip kebun buah
	[16.6, 20.0, -34.2, -30.2, "x", 20.0, -32.2, 1.25],  # Pocket 2: Babak 3 taman ayunan & bunga
	[-14.0, -9.6, -60.4, -54.6, "x", -9.6, -57.5, 1.3],  # Pocket 3: Babak 5 sudut tukang kebun
]

const OPEN_ENDS: Array = [
	[-3.0, 3.0, 8.4, 10.6],
	[-8.0, 8.0, -118.0, -114.5],
]

## 10 Ikan (FishPickup)
const FISH_SPOTS: Array[Vector3] = [
	Vector3(-5.0, 0.45, -2.4),     # 0: Saku buntu Babak 1
	Vector3(1.85, 1.62, -11.0),    # 1: Atas terasering batu & kayu lumut (Babak 1)
	Vector3(18.6, 0.45, -17.3),    # 2: Risiko di seberang Chomper (squeaky, Babak 2)
	Vector3(18.2, 0.45, -32.2),    # 3: Sudut taman ayunan & bunga (Babak 3)
	Vector3(26.75, 1.42, -30.7),   # 4: Atas meja bibit berkaki Rumah Kaca (Babak 3)
	Vector3(24.6, 0.45, -56.8),    # 5: Risiko tepi Kolam Koi Timur (Babak 4)
	Vector3(15.8, 0.45, -52.8),    # 6: Belakang Air Mancur (Babak 4)
	Vector3(1.6, 0.72, -54.2),     # 7: Risiko di daun teratai samping Jembatan Putri Malu (Babak 5)
	Vector3(-12.2, 0.45, -57.5),   # 8: Sudut tukang kebun (Babak 5)
	Vector3(0.0, 0.65, -108.4),    # 9: Umpan troll di karpet depan Pintu Mansion (squeaky, Babak 6)
]
const SQUEAKY_FISH: Array[int] = [2, 9]

## Papan kayu babak — SEMUA bertiang ke tanah (y=0) atau menempel pagar, 100% menghadap datangnya kucing!
## Format: [pos, rot_y_deg, text, with_posts]
const ACT_BOARDS: Array = [
	[Vector3(-2.52, 1.38, 3.2), 90.0, "Dilarang gali pot.\nTimunnya baru panen.", false],
	[Vector3(5.6, 1.38, -20.92), 0.0, "Awas duren jatuh.\nBukan gratis, Pus.", false],
	[Vector3(20.08, 1.38, -25.4), 90.0, "Pipa rumah kaca bocor!\nPanjat meja bibit (E) biar kering.", false],
	[Vector3(24.3, 1.24, -46.15), -22.0, "Patung anjingnya galak!\nNgeong (Klik Kanan / F)\ndekat penyiram air!", true],
	[Vector3(11.3, 1.32, -53.2), 90.0, "Jembatannya pemalu.\nAirnya dingin, lho.", true],
	[Vector3(3.32, 1.38, -72.8), -90.0, "Akar Beringinnya aktif.\nNeduh & ngeong di gazebo.", false],
]

## Plang kecil sudut/saku buntu — bertiang kokoh ke tanah atau menempel rapat di pagar, tidak menghadap tembok!
const CORNER_SIGNS: Array = [
	[Vector3(-6.52, 1.48, -2.4), 90.0, "DILARANG INJAK RUMPUT\n(Khusus Kucing)", false],
	[Vector3(12.9, 1.48, -13.08), 180.0, "SUDUT INTIP\nAmati ketapel apel.", false],
	[Vector3(18.6, 1.48, -20.92), 0.0, "CHOMPER HIAS\nAwas, Lapar!", false],
	[Vector3(28.52, 1.52, -30.0), -90.0, "MEJA BIBIT AMAN\nLompat antar meja (E)!", false],
	[Vector3(24.75, 1.24, -52.2), -90.0, "KOLAM KOI\nBukan Tempat Mandi", true],
	[Vector3(-13.92, 1.48, -57.5), 90.0, "BANGKU TUKANG KEBUN\nNapas dulu, Pus.", false],
	[Vector3(2.65, 1.72, -108.9), 0.0, "SELAMAT DATANG\nLap kaki dulu, Pus.", true],
]

var _zone_completed: bool = false
var _fish_label: Label
var _banyan_finale: Node3D
var _water_killer_proxy: Node3D
var _water_rects: Array = []
var _extra_floor_rects: Array = []
var _wind_chime: Node3D
var _door_left_pivot: Node3D
var _door_right_pivot: Node3D
var _door_hall_light: OmniLight3D
var _swing_pivot: Node3D
var _swing_center: Vector3 = Vector3.ZERO
var _swing_t: float = 0.0

@onready var directional_light: DirectionalLight3D = $DirectionalLight3D
@onready var grass_mesh: MeshInstance3D = $GroundBody/GrassMesh
@onready var mansion_wall_mesh: MeshInstance3D = $GiantMansionFacade/MainWallBody/WallMesh
@onready var porch_mesh: MeshInstance3D = $GiantMansionFacade/PorchDeck/MeshInstance3D
@onready var step1_mesh: MeshInstance3D = $GiantMansionFacade/PorchStep1/MeshInstance3D
@onready var step2_mesh: MeshInstance3D = $GiantMansionFacade/PorchStep2/MeshInstance3D
@onready var door_holder: Node3D = $GiantMansionFacade/GiantFrontDoor
@onready var player_cat: CharacterBody3D = $PlayerCat
@onready var spawn_point: Marker3D = $SpawnPoint
@onready var zone_exit: Area3D = $GiantMansionFacade/ZoneExit
@onready var level_props: Node3D = $LevelProps
@onready var traps_root: Node3D = $Traps
@onready var deaths_label: Label = $HUD/TopLeftBar/DeathsCard/DeathsLabel
@onready var btn_menu: Button = $HUD/TopLeftBar/BtnMenu


class WaterHazardProxy:
	extends Node3D
	var caption: String = "Airnya dingin, Pus. Kucing nggak bisa renang."
	func get_death_caption() -> String:
		return caption
	func get_kill_focus() -> Vector3:
		return global_position + Vector3(0.0, 0.4, 0.0)


## Sebab-Akibat 3: Lonceng Angin di Gazebo — masuk grup "traps" agar Meong (F) langsung menyasar!
class WindChimePost:
	extends Node3D
	var banyan_target: Node3D = null
	var phase: int = 0
	var _cooldown: float = 0.0
	var _tubes: Node3D
	var _frozen: bool = false

	func _ready() -> void:
		add_to_group("traps")
		var wood := LevelPropKit.get_wood_plank_material(Color(0.46, 0.3, 0.18))
		var brass := TrapMesh.mat("chime_brass", Color(0.92, 0.76, 0.28), 0.22, 0.85)
		var bird := TrapMesh.mat("chime_bird", Color(0.86, 0.84, 0.78), 0.55)
		TrapMesh.cyl(self, Vector3(0, 1.05, 0), 0.06, 0.08, 2.1, wood, Vector3.ZERO, 8)
		var sb := StaticBody3D.new()
		sb.name = "WindChimeSolid"
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.1
		sh.height = 2.1
		cs.shape = sh
		cs.position = Vector3(0, 1.05, 0)
		sb.add_child(cs)
		add_child(sb)
		TrapMesh.box(self, Vector3(-0.25, 2.02, 0), Vector3(0.65, 0.08, 0.08), wood)
		TrapMesh.sphere(self, Vector3(0, 2.2, 0), 0.14, bird, Vector3(1.1, 0.9, 1.35), 10)
		TrapMesh.cyl(self, Vector3(0, 2.22, 0.18), 0.01, 0.04, 0.12, brass, Vector3(PI * 0.5, 0, 0), 6)
		_tubes = TrapMesh.pivot(self, Vector3(-0.42, 1.98, 0), "ChimeTubes")
		for i in range(4):
			var a: float = TAU * float(i) / 4.0
			var l: float = 0.38 + float(i) * 0.07
			TrapMesh.cyl(_tubes, Vector3(cos(a) * 0.09, -l * 0.5, sin(a) * 0.09), 0.02, 0.02, l, brass, Vector3.ZERO, 8)

	func _physics_process(delta: float) -> void:
		if _cooldown > 0.0:
			_cooldown = maxf(0.0, _cooldown - delta)
		if _tubes != null:
			_tubes.rotation.z = sin(Time.get_ticks_msec() * 0.003) * (0.2 if _cooldown > 2.2 else 0.04)

	func hear_meow(origin: Vector3) -> bool:
		if _frozen or _cooldown > 0.0:
			return false
		if origin.distance_to(global_position) > 6.5:
			return false
		_cooldown = 4.5
		AudioManager.play_at(global_position + Vector3(0, 1.8, 0), "checkpoint", -2.0, 1.45)
		TrapRhythm.float_text(self, Vector3(0, 2.45, 0), "*Ting-ting!* Beringin tenang!", Color(1.0, 0.94, 0.55), 1.9)
		if is_instance_valid(banyan_target) and banyan_target.has_method("stun_by_chime"):
			banyan_target.call("stun_by_chime", 2.5)
		return true

	func freeze_trap() -> void:
		_frozen = true
		phase = 7


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameManager.current_scene_path = "res://scenes/zone_2_garden.tscn"
	GameManager.initial_spawn_pos = spawn_point.global_position

	WorldLook.apply_outdoor($WorldEnvironment, directional_light)

	grass_mesh.material_override = LevelPropKit.get_grass_material()
	mansion_wall_mesh.material_override = LevelPropKit.get_wall_plaster_material(Color(0.87, 0.82, 0.73))
	($GiantMansionFacade/MansionRoof as MeshInstance3D).material_override = LevelPropKit.get_roof_tile_material(Color(0.76, 0.34, 0.23))
	var stone_mat := LevelPropKit.get_stone_material(false)
	porch_mesh.material_override = stone_mat
	step1_mesh.material_override = stone_mat
	step2_mesh.material_override = stone_mat

	_water_killer_proxy = WaterHazardProxy.new()
	_water_killer_proxy.name = "FatalWaterProxy"
	add_child(_water_killer_proxy)

	_upgrade_mansion_facade()
	_build_auto_walls_and_pockets()
	_build_paths_and_water()
	_build_greenhouse_and_gazebo()
	_build_story_and_climbables()
	_build_traps()
	_build_boards_and_signs()
	_build_zone_2_nature()

	for i in range(FISH_SPOTS.size()):
		FishPickup.spawn(level_props, FISH_SPOTS[i], SQUEAKY_FISH.has(i))

	_build_stats_hud()
	_begin_stats.call_deferred()

	if GameManager.has_checkpoint:
		_remap_saved_checkpoint()
		var cp := GameManager.current_checkpoint_pos
		player_cat.global_position = Vector3(cp.x, maxf(cp.y + 0.9, 1.0), cp.z)
	else:
		player_cat.global_position = Vector3(
			spawn_point.global_position.x,
			maxf(spawn_point.global_position.y, 1.0),
			spawn_point.global_position.z
		)

	if player_cat.has_method("snap_camera"):
		player_cat.call("snap_camera")

	_update_deaths_label(GameManager.deaths)
	GameManager.deaths_changed.connect(_update_deaths_label)
	GameManager.stats_changed.connect(_update_stats_labels)
	btn_menu.pressed.connect(_return_to_main_menu)
	zone_exit.body_entered.connect(_on_zone_exit_entered)


# ================================================================ CHECKPOINT REMAP & VALIDASI
func _remap_saved_checkpoint() -> void:
	var saved := GameManager.current_checkpoint_pos
	var matched_id: String = ""
	for e in GameManager.unlocked_checkpoints:
		if str(e.get("scene_path", "")) != "res://scenes/zone_2_garden.tscn":
			continue
		var ep: Vector3 = e.get("position", Vector3.ZERO)
		if Vector2(saved.x - ep.x, saved.z - ep.z).length() < 1.5:
			matched_id = str(e.get("id", ""))
			break
	var cp_by_id: Dictionary = {}
	for n in $Checkpoints.get_children():
		var c := n as Node3D
		if c == null:
			continue
		var cid: String = str(c.get("checkpoint_id"))
		cp_by_id[cid] = c.global_position
		for e in GameManager.unlocked_checkpoints:
			if str(e.get("id", "")) == cid:
				e["position"] = c.global_position
				e["label"] = str(c.get("checkpoint_label"))
	if matched_id != "" and cp_by_id.has(matched_id):
		GameManager.current_checkpoint_pos = cp_by_id[matched_id]
		return
	if not _point_in_walkable(saved):
		var best_pos := spawn_point.global_position
		var best_d := INF
		for cid in cp_by_id:
			var p: Vector3 = cp_by_id[cid]
			var d: float = Vector2(saved.x - p.x, saved.z - p.z).length()
			if d < best_d:
				best_d = d
				best_pos = p
		GameManager.current_checkpoint_pos = best_pos if best_d < 35.0 else spawn_point.global_position


func _point_in_walkable(p: Vector3) -> bool:
	for wr in _water_rects:
		var r: Rect2 = wr
		if r.has_point(Vector2(p.x, p.z)):
			return false
	for rect in _walk_rects():
		if p.x >= float(rect[0]) + 0.35 and p.x <= float(rect[1]) - 0.35 and p.z >= float(rect[2]) + 0.35 and p.z <= float(rect[3]) - 0.35:
			return true
	return false


# ================================================================ HUD
func _begin_stats() -> void:
	GameManager.begin_zone_stats(get_tree().get_nodes_in_group("fish").size())


func _build_stats_hud() -> void:
	var deaths_card := deaths_label.get_parent() as Control
	var card := deaths_card.duplicate() as Control
	deaths_card.get_parent().add_child(card)
	deaths_card.get_parent().move_child(card, deaths_card.get_index() + 1)
	_fish_label = card.get_node("DeathsLabel") as Label
	_update_stats_labels()


func _update_stats_labels() -> void:
	if _fish_label != null:
		_fish_label.text = "Ikan: %d/%d" % [GameManager.fish_collected, GameManager.fish_total]


func _update_deaths_label(new_deaths: int) -> void:
	deaths_label.text = "Deaths: %d" % new_deaths


# ================================================================ GENERATOR DINDING OTOMATIS & PAGAR BERBILAH BERPINTU
static func _walk_rects() -> Array:
	var out: Array = []
	for f in FLOORS:
		out.append([float(f[0]), float(f[1]), float(f[2]), float(f[3])])
	for pk in POCKETS:
		out.append([float(pk[0]), float(pk[1]), float(pk[2]), float(pk[3])])
	return out


static func _rect_sub(a: Array, b: Array) -> Array:
	var ax0: float = a[0]
	var ax1: float = a[1]
	var az0: float = a[2]
	var az1: float = a[3]
	var ix0: float = maxf(ax0, float(b[0]))
	var ix1: float = minf(ax1, float(b[1]))
	var iz0: float = maxf(az0, float(b[2]))
	var iz1: float = minf(az1, float(b[3]))
	if ix1 <= ix0 + 0.001 or iz1 <= iz0 + 0.001:
		return [a]
	var res: Array = []
	if az0 < iz0 - 0.001:
		res.append([ax0, ax1, az0, iz0])
	if iz1 < az1 - 0.001:
		res.append([ax0, ax1, iz1, az1])
	if ax0 < ix0 - 0.001:
		res.append([ax0, ix0, iz0, iz1])
	if ix1 < ax1 - 0.001:
		res.append([ix1, ax1, iz0, iz1])
	return res


func _build_auto_walls_and_pockets() -> void:
	var walk := _walk_rects()
	var cutouts: Array = walk.duplicate()
	for oe in OPEN_ENDS:
		cutouts.append(oe)

	var walls: Array = []
	for f in walk:
		var x0: float = f[0]
		var x1: float = f[1]
		var z0: float = f[2]
		var z1: float = f[3]
		var bands: Array = [
			[x0 - WALL_T, x1 + WALL_T, z0 - WALL_T, z0],
			[x0 - WALL_T, x1 + WALL_T, z1, z1 + WALL_T],
			[x0 - WALL_T, x0, z0, z1],
			[x1, x1 + WALL_T, z0, z1],
		]
		for band in bands:
			var pieces: Array = [band]
			for g in cutouts + walls:
				var nxt: Array = []
				for pc in pieces:
					nxt.append_array(_rect_sub(pc, g))
				pieces = nxt
			for pc in pieces:
				if float(pc[1]) - float(pc[0]) > 0.06 and float(pc[3]) - float(pc[2]) > 0.06:
					walls.append(pc)

	var stone_trim := LevelPropKit.get_stone_material(true)
	for w in walls:
		var wx: float = (float(w[0]) + float(w[1])) * 0.5
		var wz: float = (float(w[2]) + float(w[3])) * 0.5
		var sx: float = float(w[1]) - float(w[0])
		var sz: float = float(w[3]) - float(w[2])
		LevelPropKit.add_hedge(level_props, Vector3(wx, HEDGE_H * 0.5, wz), Vector3(sx, HEDGE_H, sz))
		LevelPropKit.add_box_mat(level_props, Vector3(wx, 0.14, wz), Vector3(sx + 0.06, 0.28, sz + 0.06), stone_trim, false, 0.0, false)

	# Bangun pagar kayu BERBILAH/BERCELAH dengan bukaan pintu 1.25 m + batu pijakan di semua halaman saku!
	var wood := LevelPropKit.get_wood_plank_material(Color(0.64, 0.44, 0.25))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.42, 0.27, 0.14))
	var paving := LevelPropKit.get_paving_material()
	var step_stone := LevelPropKit.get_stone_material(false)
	for pk in POCKETS:
		var x0: float = float(pk[0])
		var x1: float = float(pk[1])
		var z0: float = float(pk[2])
		var z1: float = float(pk[3])
		_add_vis_box(Vector3((x0 + x1) * 0.5, 0.006, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.012, z1 - z0), paving)
		_extra_floor_rects.append(Rect2(Vector2(x0, z0), Vector2(x1 - x0, z1 - z0)))

		var along_z: bool = str(pk[4]) == "x"
		var fc: float = float(pk[5])
		var gap_c: float = float(pk[6])
		var gap_w: float = float(pk[7])
		var a0: float = z0 if along_z else x0
		var a1: float = z1 if along_z else x1
		var g0: float = gap_c - gap_w * 0.5
		var g1: float = gap_c + gap_w * 0.5

		# Batu pijakan ambang pintu masuk agar celah masuk langsung terbaca
		var door_pos := Vector3(fc, 0.018, gap_c) if along_z else Vector3(gap_c, 0.018, fc)
		var door_sz := Vector3(0.95, 0.03, gap_w * 0.88) if along_z else Vector3(gap_w * 0.88, 0.03, 0.95)
		_add_vis_box(door_pos, door_sz, step_stone)

		for seg in [[a0, g0], [g1, a1]]:
			var s0: float = float(seg[0])
			var s1: float = float(seg[1])
			var sl: float = s1 - s0
			if sl < 0.25:
				continue
			_add_slatted_wood_fence(fc, s0, s1, along_z, wood, wood_dark)


## Pagar kayu berbilah/bercelah ala pagar tepi danau taman (tiang vertikal + 2 palang + bilah renggang, climbable E!)
func _add_slatted_wood_fence(fc: float, s0: float, s1: float, along_z: bool, wood: Material, wood_dark: Material) -> void:
	var sl: float = s1 - s0
	var mid: float = (s0 + s1) * 0.5
	var pos := Vector3(fc, FENCE_H * 0.5, mid) if along_z else Vector3(mid, FENCE_H * 0.5, fc)
	var col_sz := Vector3(0.14, FENCE_H, sl) if along_z else Vector3(sl, FENCE_H, 0.14)

	# Collider tipis climbable E tanpa mesh kotak padat!
	var sb := StaticBody3D.new()
	sb.add_to_group("climbable")
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = col_sz
	cs.shape = sh
	sb.add_child(cs)
	level_props.add_child(sb)

	# 2 palang horizontal (atas & bawah)
	for ry in [-0.22, 0.28]:
		var rsz := Vector3(0.06, 0.08, sl) if along_z else Vector3(sl, 0.08, 0.06)
		TrapMesh.box(sb, Vector3(0, float(ry), 0), rsz, wood_dark)
	# Tiang utama di kedua ujung + tengah
	var post_count: int = maxi(2, int(ceil(sl / 1.15)) + 1)
	for i in range(post_count):
		var o: float = lerpf(-sl * 0.5 + 0.07, sl * 0.5 - 0.07, float(i) / float(post_count - 1))
		var pp := Vector3(0, 0.02, o) if along_z else Vector3(o, 0.02, 0)
		TrapMesh.box(sb, pp, Vector3(0.11, FENCE_H + 0.06, 0.11), wood_dark)
	# Bilah pagar vertikal renggang (estetik, tidak tertutup seperti tembok!)
	var picket_n: int = maxi(2, int(floor(sl / 0.26)))
	for i in range(picket_n):
		var o: float = lerpf(-sl * 0.5 + 0.16, sl * 0.5 - 0.16, (float(i) + 0.5) / float(picket_n))
		var pp := Vector3(0.03, -0.02, o) if along_z else Vector3(o, -0.02, 0.03)
		var psz := Vector3(0.03, FENCE_H - 0.06, 0.11) if along_z else Vector3(0.11, FENCE_H - 0.06, 0.03)
		TrapMesh.box(sb, pp, psz, wood)


# ================================================================ JALAN BATU & AIR FATAL
func _build_paths_and_water() -> void:
	var stone_dark := LevelPropKit.get_stone_material(true)
	var stone_light := LevelPropKit.get_stone_material(false)

	LevelPropKit.add_cobble_path_batch(level_props, [
		# Babak 1
		Vector3(0, 0.02, 5.2), Vector3(0, 0.02, 2.2), Vector3(0, 0.02, -0.8), Vector3(0, 0.02, -3.8),
		Vector3(0.55, 0.02, -6.8), Vector3(0.0, 0.02, -10.0), Vector3(0.0, 0.02, -13.4), Vector3(0.0, 0.02, -16.8),
		Vector3(0.0, 0.02, -18.6),
		# Babak 2
		Vector3(3.2, 0.02, -18.5), Vector3(6.4, 0.02, -18.5), Vector3(9.8, 0.02, -18.5), Vector3(13.2, 0.02, -18.5),
		Vector3(16.6, 0.02, -18.5), Vector3(20.0, 0.02, -18.5), Vector3(22.5, 0.02, -19.2),
		# Babak 3
		Vector3(22.5, 0.02, -22.8), Vector3(22.5, 0.02, -26.2), Vector3(22.5, 0.02, -29.8), Vector3(22.5, 0.02, -33.4),
		Vector3(22.5, 0.02, -37.2), Vector3(22.5, 0.02, -41.0), Vector3(22.5, 0.02, -44.8),
		# Babak 4
		Vector3(22.5, 0.02, -47.8), Vector3(22.8, 0.02, -51.6), Vector3(22.8, 0.02, -55.4),
		Vector3(20.4, 0.02, -58.2), Vector3(16.6, 0.02, -58.2), Vector3(13.0, 0.02, -57.5),
		# Babak 5
		Vector3(-8.2, 0.02, -57.5), Vector3(-8.2, 0.02, -61.5), Vector3(-7.4, 0.02, -66.0),
		Vector3(-3.8, 0.02, -67.2), Vector3(0.0, 0.02, -67.2),
		# Babak 6
		Vector3(0, 0.02, -71.5), Vector3(0, 0.02, -75.5), Vector3(0, 0.02, -79.5), Vector3(0, 0.02, -83.5),
		Vector3(0, 0.02, -91.8), Vector3(0, 0.02, -96.0), Vector3(0, 0.02, -100.2), Vector3(0, 0.02, -104.2),
	], 1.38)

	# 1. Palung Air Koi Babak 1
	_add_fatal_water(Vector3(-1.65, 0.0, -5.4), Vector2(1.4, 2.8), false)

	# 1b. Genangan Pipa Irigasi Bocor di depan & tengah lantai Rumah Kaca (Babak 3 -> WAJIB panjat 4 meja bibit!)
	_add_fatal_water(Vector3(24.3, 0.0, -29.75), Vector2(8.4, 3.2), false)
	_add_leaking_pipe_prop(Vector3(20.12, 0.0, -29.75))

	# 2. Plaza Air Mancur & Kolam Koi Timur (Babak 4)
	LevelPropKit.add_cylinder_mat(level_props, Vector3(19.5, 0.015, -53.2), 4.3, 4.4, 0.05, stone_dark, false)
	LevelPropKit.add_fountain(level_props, Vector3(19.5, 0.02, -53.2))
	_add_fatal_water(Vector3(19.5, 0.0, -53.2), Vector2(3.6, 3.6), true)
	_add_fatal_water(Vector3(26.8, 0.0, -53.2), Vector2(3.4, 10.6), false)

	# 3. Danau Teratai Babak 5 + Ramp landai rata tanah (<= 12°, NOL bibir tegak, jalan langsung naik tanpa lompat!)
	_add_fatal_water(Vector3(1.6, 0.0, -57.5), Vector2(16.8, 11.8), false)

	_add_smooth_ramp_x(11.35, 9.85, -57.5, 2.65, 0.32, stone_light)
	_add_smooth_ramp_x(-8.25, -6.70, -57.5, 2.65, 0.32, stone_light)

	# Pulau Batu Tengah (tinggi sejajar 0.325 m persis dengan dek Jembatan Putri Malu -> mulus tanpa undakan!)
	var island := StaticBody3D.new()
	island.position = Vector3(1.6, 0.1625, -57.5)
	var ics := CollisionShape3D.new()
	var ish := BoxShape3D.new()
	ish.size = Vector3(3.32, 0.325, 3.6)
	ics.shape = ish
	island.add_child(ics)
	LevelPropKit.add_box_mat(island, Vector3.ZERO, Vector3(3.32, 0.325, 3.6), stone_dark, false)
	LevelPropKit.add_box_mat(island, Vector3(0, 0.165, 0), Vector3(2.85, 0.03, 3.2), LevelPropKit.get_grass_material(), false)
	level_props.add_child(island)
	var isl_bench := LevelPropKit.add_bench(level_props, Vector3(1.6, 0.34, -58.65), 0.0)
	isl_bench.add_to_group("climbable")

	# Daun Teratai solid tempat Fish #7 + daun teratai hias & bunga teratai
	var pad_mat := LevelPropKit.get_pine_foliage_material(true)
	var lily := StaticBody3D.new()
	lily.position = Vector3(1.6, 0.22, -54.2)
	var lcs := CollisionShape3D.new()
	var lsh := CylinderShape3D.new()
	lsh.radius = 0.96
	lsh.height = 0.12
	lcs.shape = lsh
	lily.add_child(lcs)
	LevelPropKit.add_cylinder_mat(lily, Vector3.ZERO, 0.96, 0.9, 0.12, pad_mat, false)
	level_props.add_child(lily)

	var lotus_mat := TrapMesh.mat("lotus_pink", Color(0.95, 0.56, 0.7), 0.55)
	for lp in [
		Vector3(-3.2, 0.09, -53.2), Vector3(-1.4, 0.09, -61.0), Vector3(5.8, 0.09, -53.8),
		Vector3(6.8, 0.09, -61.4), Vector3(-4.6, 0.09, -60.6), Vector3(26.8, 0.09, -50.0),
	]:
		LevelPropKit.add_cylinder_mat(level_props, lp, 0.55, 0.52, 0.04, pad_mat, false)
		TrapMesh.sphere(level_props, lp + Vector3(0.08, 0.08, 0.0), 0.11, lotus_mat, Vector3(1.2, 0.7, 1.2), 8)

	for rp in [
		Vector3(-6.8, 0.0, -51.8), Vector3(9.8, 0.0, -51.9), Vector3(-6.8, 0.0, -63.1),
		Vector3(9.8, 0.0, -63.0), Vector3(25.1, 0.0, -48.0), Vector3(25.1, 0.0, -58.4),
	]:
		var rock := NatureKit.make_model("kay_Rock_2_B", 0.95, rp.x * 0.7 + rp.z, true)
		rock.position = rp - Vector3(0, 0.12, 0)
		level_props.add_child(rock)


## Ramp batu landai (ujung bawah ditanam rata y = -0.015 di bawah tanah agar kucing jalan lurus naik tanpa lompat!)
func _add_smooth_ramp_x(x_low: float, x_high: float, z_center: float, width_z: float, target_y: float, mat: Material) -> void:
	var dx: float = x_high - x_low
	var run: float = absf(dx)
	var rise: float = target_y + 0.015
	var slope_len: float = sqrt(run * run + rise * rise)
	var angle: float = atan2(rise, run)
	var rot_z: float = angle if dx > 0.0 else -angle
	var thick: float = 0.14
	var mid_x: float = (x_low + x_high) * 0.5
	var mid_y: float = (target_y - 0.015) * 0.5 - (thick * 0.5) * cos(angle)

	var sb := StaticBody3D.new()
	sb.name = "SmoothBridgeRamp"
	sb.position = Vector3(mid_x, mid_y, z_center)
	sb.rotation.z = rot_z
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(slope_len, thick, width_z)
	cs.shape = sh
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(slope_len, thick, width_z)
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	level_props.add_child(sb)


func _add_fatal_water(pos: Vector3, size: Vector2, round_shape: bool) -> void:
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load("res://shaders/realistic_water.gdshader")
	var stone_dark := LevelPropKit.get_stone_material(true)

	var r := Rect2(Vector2(pos.x - size.x * 0.5, pos.z - size.y * 0.5), size)
	_water_rects.append(r)
	_extra_floor_rects.append(r.grow(0.45))

	var surf := MeshInstance3D.new()
	if round_shape:
		var cm := CylinderMesh.new()
		cm.top_radius = size.x * 0.5
		cm.bottom_radius = size.x * 0.5
		cm.height = 0.04
		surf.mesh = cm
		surf.position = pos + Vector3(0.0, 0.08, 0.0)
	else:
		var pm := PlaneMesh.new()
		pm.size = size
		surf.mesh = pm
		surf.position = pos + Vector3(0.0, 0.07, 0.0)
		var hw: float = size.x * 0.5
		var hd: float = size.y * 0.5
		LevelPropKit.add_box_mat(level_props, pos + Vector3(0, 0.09, -hd), Vector3(size.x + 0.4, 0.18, 0.35), stone_dark, false)
		LevelPropKit.add_box_mat(level_props, pos + Vector3(0, 0.09, hd), Vector3(size.x + 0.4, 0.18, 0.35), stone_dark, false)
		LevelPropKit.add_box_mat(level_props, pos + Vector3(-hw, 0.09, 0), Vector3(0.35, 0.18, size.y), stone_dark, false)
		LevelPropKit.add_box_mat(level_props, pos + Vector3(hw, 0.09, 0), Vector3(0.35, 0.18, size.y), stone_dark, false)
	surf.material_override = water_mat
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_props.add_child(surf)

	var area := Area3D.new()
	area.name = "FatalWaterArea"
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(size.x - 0.15, 0.36, size.y - 0.15)
	cs.shape = sh
	area.add_child(cs)
	area.position = pos + Vector3(0.0, 0.05, 0.0)
	area.body_entered.connect(_on_water_entered)
	level_props.add_child(area)


func _on_water_entered(body: Node3D) -> void:
	if body == null or not (body.is_in_group("player") or body.name == "PlayerCat"):
		return
	if body.get("is_dead") == true or body.get("controls_locked") == true:
		return
	if body.global_position.y > 0.24:
		return
	AudioManager.play_at(body.global_position, "gush", -2.0, 0.9)
	_water_killer_proxy.global_position = body.global_position
	if body.has_method("set_killer"):
		body.call("set_killer", _water_killer_proxy)
	body.call("hit_by_trap", Vector3.DOWN)


# ================================================================ RUMAH KACA (MEJA BERKAKI!) & GAZEBO
func _build_greenhouse_and_gazebo() -> void:
	var gh := Node3D.new()
	gh.name = "MiniGreenhouse"
	gh.position = Vector3(26.8, 0.0, -30.0)
	level_props.add_child(gh)

	var paving := LevelPropKit.get_paving_material()
	var frame := LevelPropKit.get_wood_plank_material(Color(0.84, 0.82, 0.76))
	var wood := LevelPropKit.get_wood_plank_material(Color(0.56, 0.38, 0.22))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.38, 0.24, 0.13))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.86, 0.95, 0.96, 0.26)
	glass.roughness = 0.08
	glass.metallic = 0.15
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.84, 0.56)
	glass.emission_energy_multiplier = 0.18

	_add_vis_box(Vector3(0, 0.015, 0), Vector3(4.0, 0.03, 7.2), paving, gh)
	_extra_floor_rects.append(Rect2(Vector2(24.6, -33.8), Vector2(4.4, 7.6)))

	for gx in [-1.75, 1.75]:
		for gz in [-3.4, 0.0, 3.4]:
			LevelPropKit.add_box_mat(gh, Vector3(float(gx), 1.8, float(gz)), Vector3(0.14, 3.6, 0.14), frame, true)
	for gz in [-3.4, 0.0, 3.4]:
		LevelPropKit.add_box_mat(gh, Vector3(0.0, 3.6, float(gz)), Vector3(3.7, 0.12, 0.14), frame, false)
	LevelPropKit.add_box_mat(gh, Vector3(0.0, 3.66, 0.0), Vector3(3.7, 0.06, 7.0), glass, false, 0.0, false)
	LevelPropKit.add_box_mat(gh, Vector3(1.82, 1.9, 0.0), Vector3(0.06, 3.4, 6.8), glass, false, 0.0, false)
	var gh_lamp := OmniLight3D.new()
	gh_lamp.position = Vector3(0.0, 2.9, 0.0)
	gh_lamp.light_color = Color(1.0, 0.86, 0.58)
	gh_lamp.light_energy = 1.4
	gh_lamp.omni_range = 7.0
	gh_lamp.shadow_enabled = false
	gh.add_child(gh_lamp)

	# 4 Meja bibit kayu berkaki 4 berantai (climbable E) — JALUR AMAN di atas genangan pipa bocor Rumah Kaca!
	_add_potting_table(Vector3(26.75, 0.0, -27.15), Vector3(2.2, 0.54, 1.45), wood, wood_dark)
	_add_potting_table(Vector3(26.75, 0.0, -28.95), Vector3(2.2, 0.88, 1.55), wood, wood_dark)
	_add_potting_table(Vector3(26.75, 0.0, -30.7), Vector3(2.2, 1.06, 1.55), wood, wood_dark)
	_add_potting_table(Vector3(26.75, 0.0, -32.5), Vector3(2.2, 0.56, 1.45), wood, wood_dark)

	# --- Gazebo Taman (Babak 6 di z = -87.5, pos neduh & CP6!) ---
	var g := Node3D.new()
	g.name = "GazeboTaman"
	g.position = Vector3(0.0, 0.0, -87.5)
	level_props.add_child(g)

	var roof := LevelPropKit.get_roof_tile_material(Color(0.74, 0.33, 0.22))
	var stone := LevelPropKit.get_stone_material(false)
	_extra_floor_rects.append(Rect2(Vector2(-3.0, -89.8), Vector2(6.0, 4.6)))

	LevelPropKit.add_box_mat(g, Vector3(0, 0.05, 0), Vector3(5.6, 0.1, 4.2), stone, false)
	for sx in [-2.5, 2.5]:
		for sz in [-1.8, 1.8]:
			LevelPropKit.add_box_mat(g, Vector3(float(sx), 1.55, float(sz)), Vector3(0.24, 3.1, 0.24), wood, true)
	LevelPropKit.add_box_mat(g, Vector3(0, 3.18, 0), Vector3(5.8, 0.24, 4.5), wood, false)
	var cap := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(6.2, 1.35, 4.9)
	cap.mesh = pm
	cap.material_override = roof
	cap.position = Vector3(0, 3.92, 0)
	g.add_child(cap)
	LevelPropKit.add_sphere(g, Vector3(0, 2.82, 0), 0.16, 0.28, Color(1.0, 0.88, 0.48), 0.2, 1.3, false)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.68, 0)
	lamp.light_color = Color(1.0, 0.84, 0.56)
	lamp.light_energy = 1.65
	lamp.omni_range = 7.0
	lamp.shadow_enabled = false
	g.add_child(lamp)
	var gz_bench := LevelPropKit.add_bench(g, Vector3(-1.85, 0.1, 0.0), 90.0)
	gz_bench.add_to_group("climbable")


func _add_potting_table(pos: Vector3, sz: Vector3, wood: Material, wood_dark: Material) -> void:
	var clay := TrapMesh.mat("gh_clay", Color(0.74, 0.35, 0.19), 0.78)
	var sb := StaticBody3D.new()
	sb.add_to_group("climbable")
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	cs.position = Vector3(0, sz.y * 0.5, 0)
	sb.add_child(cs)
	# Daun meja tipis + rak bawah + 4 kaki kayu ramping
	TrapMesh.box(sb, Vector3(0, sz.y - 0.05, 0), Vector3(sz.x, 0.1, sz.z), wood)
	TrapMesh.box(sb, Vector3(0, sz.y * 0.34, 0), Vector3(sz.x - 0.16, 0.06, sz.z - 0.16), wood_dark)
	for lx in [-sz.x * 0.44, sz.x * 0.44]:
		for lz in [-sz.z * 0.44, sz.z * 0.44]:
			TrapMesh.box(sb, Vector3(float(lx), (sz.y - 0.05) * 0.5, float(lz)), Vector3(0.1, sz.y - 0.05, 0.1), wood_dark)
	# Pot bibit mungil berdaun organik NatureKit di sudut meja
	TrapMesh.cyl(sb, Vector3(sz.x * 0.34, sz.y + 0.1, sz.z * 0.28), 0.12, 0.09, 0.2, clay, Vector3.ZERO, 8)
	var ph: float = maxf(NatureKit.mesh_height("quat_Plant_1"), 0.2)
	var seedling := NatureKit.make_model("quat_Plant_1", 0.26 / ph, pos.z, false)
	seedling.position = Vector3(sz.x * 0.34, sz.y + 0.19, sz.z * 0.28)
	sb.add_child(seedling)
	level_props.add_child(sb)


func _add_leaking_pipe_prop(pos: Vector3) -> void:
	var pipe_n := Node3D.new()
	pipe_n.name = "LeakingIrrigationPipe"
	pipe_n.position = pos
	level_props.add_child(pipe_n)
	var copper := TrapMesh.mat("leak_copper", Color(0.68, 0.42, 0.24), 0.32, 0.78)
	var flange := TrapMesh.mat("leak_flange", Color(0.32, 0.34, 0.36), 0.42, 0.72)
	var iron := TrapMesh.mat("culvert_iron", Color(0.16, 0.18, 0.2), 0.4, 0.75)
	var stone_dark := LevelPropKit.get_stone_material(true)
	var water_jet := StandardMaterial3D.new()
	water_jet.albedo_color = Color(0.55, 0.84, 0.96, 0.78)
	water_jet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_jet.roughness = 0.08
	water_jet.metallic = 0.1
	# 1. Pipa tembaga bocor di sisi barat + collider solid
	var pipe_col := StaticBody3D.new()
	pipe_col.name = "LeakingPipeSolid"
	var pcs := CollisionShape3D.new()
	var psh := BoxShape3D.new()
	psh.size = Vector3(0.62, 0.3, 0.3)
	pcs.shape = psh
	pcs.position = Vector3(0.3, 0.76, 0.0)
	pipe_col.add_child(pcs)
	pipe_n.add_child(pipe_col)
	TrapMesh.cyl(pipe_n, Vector3(0.28, 0.76, 0.0), 0.09, 0.09, 0.65, copper, Vector3(0.0, 0.0, PI * 0.5), 10)
	TrapMesh.cyl(pipe_n, Vector3(0.55, 0.76, 0.0), 0.12, 0.12, 0.08, flange, Vector3(0.0, 0.0, PI * 0.5), 10)
	TrapMesh.cyl(pipe_n, Vector3(0.95, 0.46, 0.0), 0.06, 0.12, 0.95, water_jet, Vector3(0.0, 0.0, -0.78), 8)
	var splash := CPUParticles3D.new()
	splash.position = Vector3(1.22, 0.12, 0.0)
	splash.amount = 14
	splash.lifetime = 0.48
	var sm := SphereMesh.new()
	sm.radius = 0.055
	sm.height = 0.11
	sm.material = water_jet
	splash.mesh = sm
	splash.direction = Vector3(0.35, 1.0, 0.0)
	splash.spread = 52.0
	splash.initial_velocity_min = 1.4
	splash.initial_velocity_max = 2.8
	splash.gravity = Vector3(0.0, -7.5, 0.0)
	pipe_n.add_child(splash)

	# 2. Batu alam & kerikil tepi sungai kecil taman + arus buih mengalir ke timur
	var bank_rocks := [
		Vector3(0.8, -0.08, -1.62), Vector3(2.3, -0.09, -1.68), Vector3(4.1, -0.08, -1.64),
		Vector3(1.2, -0.09, 1.66), Vector3(3.1, -0.08, 1.64), Vector3(4.6, -0.09, 1.62),
	]
	for br in bank_rocks:
		var rk := NatureKit.make_model("kay_Rock_2_B", 0.48, br.x * 1.7 + br.z, false)
		rk.position = br
		pipe_n.add_child(rk)
	var flow := CPUParticles3D.new()
	flow.position = Vector3(1.4, 0.09, 0.0)
	flow.amount = 16
	flow.lifetime = 1.8
	var fm := BoxMesh.new()
	fm.size = Vector3(0.28, 0.015, 0.07)
	fm.material = water_jet
	flow.mesh = fm
	flow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flow.emission_box_extents = Vector3(0.3, 0.01, 1.25)
	flow.direction = Vector3(1.0, 0.0, 0.0)
	flow.spread = 4.0
	flow.initial_velocity_min = 2.6
	flow.initial_velocity_max = 3.6
	flow.gravity = Vector3.ZERO
	pipe_n.add_child(flow)

	# 3. Gorong-gorong / saluran pembuangan batu berjeruji di ujung timur sungai (x = 28.45)
	var drain := Node3D.new()
	drain.name = "StreamStoneCulvert"
	drain.position = Vector3(8.35, 0.0, 0.0)
	pipe_n.add_child(drain)
	TrapMesh.box(drain, Vector3(0.0, 0.42, 0.0), Vector3(0.32, 0.84, 1.45), stone_dark)
	TrapMesh.box(drain, Vector3(-0.14, 0.24, 0.0), Vector3(0.1, 0.44, 0.96), TrapMesh.mat("culvert_dark", Color(0.06, 0.08, 0.1), 0.95))
	for gi in range(5):
		var gz: float = lerpf(-0.38, 0.38, float(gi) / 4.0)
		TrapMesh.cyl(drain, Vector3(-0.18, 0.24, gz), 0.018, 0.018, 0.44, iron, Vector3.ZERO, 6)


# ================================================================ PROP KREATIF & CLIMBABLE ORGANIK (NOL KOTAK POLOS!)
func _build_story_and_climbables() -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.58, 0.39, 0.22))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.4, 0.25, 0.14))
	var stone := LevelPropKit.get_stone_material(false)
	var stone_dark := LevelPropKit.get_stone_material(true)
	var bark := TrapMesh.noise_mat("log_bark", Color(0.24, 0.15, 0.09), Color(0.38, 0.25, 0.14),
		Color(0.5, 0.34, 0.2), 1.4, 3.0, 0.9, 3.0, 0.72)
	var moss := DecorTree._core_leaf_mat(0)
	var iron := TrapMesh.mat("garden_iron", Color(0.18, 0.2, 0.22), 0.38, 0.72)

	# --- Babak 1 (Revisi #2 & #3): Batu Terasering Alami + Batang Kayu Lumut (NO kubus polos, NO gerobak abu-abu!) ---
	_add_climbable_boulder_step(Vector3(1.88, 0.0, -8.8), Vector3(1.15, 0.52, 1.1), stone, moss)
	_add_climbable_boulder_step(Vector3(1.88, 0.0, -10.0), Vector3(1.2, 0.96, 1.25), stone_dark, moss)
	_add_climbable_mossy_log(Vector3(1.85, 0.0, -11.35), 1.25, 2.2, bark, moss)
	_add_climbable_boulder_step(Vector3(1.88, 0.0, -12.75), Vector3(1.1, 0.68, 1.05), stone, moss)
	# Dekorasi start & Pocket 0: Tong air kayu bertutup + gayung + deretan pot bunga cantik!
	_add_rain_barrel(Vector3(-1.85, 0.0, 4.0), wood, wood_dark, iron)
	_add_pot_cluster(Vector3(-5.5, 0.0, -1.0))
	var b1 := LevelPropKit.add_bench(level_props, Vector3(-5.0, 0.02, -3.7), 0.0)
	b1.add_to_group("climbable")
	_add_garden_lantern(Vector3(2.15, 0.0, 2.2))

	# --- Babak 2 (Revisi #3 & #4): Ceruk Intip Berpintu dengan Bangku, Tong Air & Pot Bunga ---
	var b2 := LevelPropKit.add_bench(level_props, Vector3(12.9, 0.02, -13.9), 180.0)
	b2.add_to_group("climbable")
	_add_pot_cluster(Vector3(14.1, 0.0, -14.8))
	_add_garden_lantern(Vector3(6.8, 0.0, -16.5))

	# --- Babak 3 (Revisi #6 & #7a): Sudut Taman Ayunan Bunga (Pocket 2) + Bangku Batu & Kayu Lumut di Koridor Mower ---
	_add_garden_swing(Vector3(17.9, 0.0, -33.2), wood, wood_dark, iron)
	_add_pot_cluster(Vector3(17.5, 0.0, -30.9))
	_add_garden_lantern(Vector3(19.2, 0.0, -30.7))
	# Pengganti kotak polos di samping Lawnmower: Bangku batu taman berukir + batang kayu kebun (climbable E)
	_add_stone_garden_bench(Vector3(20.65, 0.0, -40.4), 90.0, stone, stone_dark)
	_add_climbable_mossy_log(Vector3(20.65, 0.0, -42.1), 0.56, 1.5, bark, moss)
	_add_garden_lantern(Vector3(24.5, 0.0, -24.5))

	# --- Babak 4 (Revisi #9): Lentera Batu Jepang Toro + Meja Teh Bundar & 2 Kursi Berkaki 4 (climbable E!) ---
	_add_tea_table_set(Vector3(16.0, 0.0, -56.6), wood, wood_dark, iron)
	var b4 := LevelPropKit.add_bench(level_props, Vector3(15.6, 0.02, -47.2), 0.0)
	b4.add_to_group("climbable")
	_add_japanese_toro_lantern(Vector3(14.2, 0.0, -49.8), stone, stone_dark)
	_add_picnic_basket_corner(Vector3(16.8, 0.0, -49.5))
	_add_garden_lantern(Vector3(13.2, 0.0, -54.8))

	# --- Babak 5 (Revisi #11 & #12): Dermaga Kayu Terapung + Pergola Terbuka Bunga Bougainvillea (NO 4 kotak raksasa!) ---
	_build_lake_dock_and_pergola(wood, wood_dark, stone, stone_dark, moss)
	var b5 := LevelPropKit.add_bench(level_props, Vector3(-12.2, 0.02, -59.4), 0.0)
	b5.add_to_group("climbable")
	_add_rain_barrel(Vector3(-12.8, 0.0, -55.4), wood, wood_dark, iron)
	_add_pot_cluster(Vector3(-11.2, 0.0, -55.4))
	_add_garden_lantern(Vector3(-7.6, 0.0, -64.4))

	# --- Babak 6: Lentera koridor Teras Beringin ---
	_add_garden_lantern(Vector3(2.8, 0.0, -76.0))
	_add_garden_lantern(Vector3(-2.8, 0.0, -96.5))


func _add_climbable_boulder_step(pos: Vector3, sz: Vector3, stone: Material, moss: Material) -> void:
	var sb := StaticBody3D.new()
	sb.add_to_group("climbable")
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	cs.position = Vector3(0, sz.y * 0.5, 0)
	sb.add_child(cs)
	# Batu pipih bertumpuk + lumut di pinggir atas
	TrapMesh.cyl(sb, Vector3(0, sz.y * 0.45, 0), sz.x * 0.48, sz.x * 0.54, sz.y * 0.9, stone, Vector3.ZERO, 9)
	TrapMesh.cyl(sb, Vector3(0, sz.y - 0.06, 0), sz.x * 0.46, sz.x * 0.49, 0.12, stone, Vector3.ZERO, 9)
	TrapMesh.sphere(sb, Vector3(-sz.x * 0.34, sz.y - 0.05, sz.z * 0.25), 0.15, moss, Vector3(1.5, 0.45, 1.2), 8)
	level_props.add_child(sb)


func _add_climbable_mossy_log(pos: Vector3, top_y: float, length: float, bark: Material, moss: Material) -> void:
	var sb := StaticBody3D.new()
	sb.add_to_group("climbable")
	sb.position = pos
	var r: float = 0.28
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.85, top_y, length)
	cs.shape = sh
	cs.position = Vector3(0, top_y * 0.5, 0)
	sb.add_child(cs)
	# Penyangga tunggul kayu di bawah + batang kayu bundar melintang + lumut
	if top_y > 0.7:
		TrapMesh.cyl(sb, Vector3(0, (top_y - r) * 0.5, -length * 0.32), 0.2, 0.25, top_y - r, bark, Vector3.ZERO, 9)
		TrapMesh.cyl(sb, Vector3(0, (top_y - r) * 0.5, length * 0.32), 0.2, 0.25, top_y - r, bark, Vector3.ZERO, 9)
	TrapMesh.cyl(sb, Vector3(0, top_y - r, 0), r, r * 1.06, length, bark, Vector3(PI * 0.5, 0, 0), 12)
	TrapMesh.sphere(sb, Vector3(0.14, top_y - 0.04, 0.2), 0.16, moss, Vector3(1.2, 0.45, 2.2), 8)
	level_props.add_child(sb)


func _add_stone_garden_bench(pos: Vector3, rot_y_deg: float, stone: Material, stone_dark: Material) -> void:
	var sb := StaticBody3D.new()
	sb.add_to_group("climbable")
	sb.position = pos
	sb.rotation_degrees.y = rot_y_deg
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.85, 0.62, 0.72)
	cs.shape = sh
	cs.position = Vector3(0, 0.31, 0)
	sb.add_child(cs)
	TrapMesh.box(sb, Vector3(0, 0.56, 0), Vector3(1.85, 0.14, 0.72), stone)
	TrapMesh.box(sb, Vector3(-0.62, 0.25, 0), Vector3(0.24, 0.5, 0.54), stone_dark)
	TrapMesh.box(sb, Vector3(0.62, 0.25, 0), Vector3(0.24, 0.5, 0.54), stone_dark)
	level_props.add_child(sb)


func _add_rain_barrel(pos: Vector3, wood: Material, wood_dark: Material, iron: Material) -> void:
	var n := StaticBody3D.new()
	n.name = "RainBarrelSolid"
	n.add_to_group("climbable")
	n.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.38
	sh.height = 1.0
	cs.shape = sh
	cs.position = Vector3(0, 0.5, 0)
	n.add_child(cs)
	level_props.add_child(n)
	var brass := TrapMesh.mat("tap_brass", Color(0.88, 0.7, 0.24), 0.28, 0.8)
	TrapMesh.cyl(n, Vector3(0, 0.48, 0), 0.36, 0.34, 0.96, wood, Vector3.ZERO, 14)
	TrapMesh.cyl(n, Vector3(0, 0.22, 0), 0.37, 0.37, 0.06, iron, Vector3.ZERO, 14)
	TrapMesh.cyl(n, Vector3(0, 0.74, 0), 0.37, 0.37, 0.06, iron, Vector3.ZERO, 14)
	TrapMesh.cyl(n, Vector3(0, 0.97, 0), 0.35, 0.35, 0.05, wood_dark, Vector3.ZERO, 12)
	TrapMesh.cyl(n, Vector3(0.38, 0.34, 0), 0.03, 0.03, 0.18, brass, Vector3(0, 0, PI * 0.5), 8)


func _add_pot_cluster(pos: Vector3) -> void:
	var clay := TrapMesh.mat("pot_clay_c", Color(0.76, 0.36, 0.2), 0.76)
	var bh: float = maxf(NatureKit.mesh_height("quat_Bush_Common_Flowers"), 0.2)
	var ph: float = maxf(NatureKit.mesh_height("quat_Plant_1"), 0.2)
	var sb := StaticBody3D.new()
	sb.name = "PotClusterSolid"
	sb.add_to_group("climbable")
	sb.position = pos
	level_props.add_child(sb)
	var offsets := [
		[Vector3(0, 0, 0), 1.0, "quat_Bush_Common_Flowers", bh],
		[Vector3(0.42, 0, 0.24), 0.78, "quat_Plant_1", ph],
		[Vector3(-0.32, 0, 0.34), 0.68, "quat_Bush_Common_Flowers", bh],
	]
	for o in offsets:
		var lp: Vector3 = o[0] as Vector3
		var sc: float = float(o[1])
		var pcs := CollisionShape3D.new()
		var psh := CylinderShape3D.new()
		psh.radius = 0.21 * sc
		psh.height = 0.38 * sc
		pcs.shape = psh
		pcs.position = lp + Vector3(0, 0.19 * sc, 0)
		sb.add_child(pcs)
		TrapMesh.cyl(sb, lp + Vector3(0, 0.18 * sc, 0), 0.2 * sc, 0.14 * sc, 0.36 * sc, clay, Vector3.ZERO, 10)
		var pl := NatureKit.make_model(str(o[2]), (0.42 * sc) / float(o[3]), pos.x + lp.x + pos.z, false)
		pl.position = lp + Vector3(0, 0.34 * sc, 0)
		sb.add_child(pl)


func _add_garden_swing(pos: Vector3, wood: Material, wood_dark: Material, iron: Material) -> void:
	var n := Node3D.new()
	n.name = "GardenSwing"
	n.position = pos
	level_props.add_child(n)
	_swing_center = pos + Vector3(0.0, 0.56, 0.0)

	# 1. Rangka A-frame SOLID (StaticBody3D) agar kucing tidak bisa berjalan menembus tiang ayunan!
	var frame_body := StaticBody3D.new()
	frame_body.name = "SwingFrameSolid"
	n.add_child(frame_body)
	for sx in [-0.95, 0.95]:
		TrapMesh.cyl(frame_body, Vector3(float(sx), 1.02, -0.35), 0.055, 0.065, 2.15, wood_dark, Vector3(0.28, 0, 0), 8)
		TrapMesh.cyl(frame_body, Vector3(float(sx), 1.02, 0.35), 0.055, 0.065, 2.15, wood_dark, Vector3(-0.28, 0, 0), 8)
		var leg_cs := CollisionShape3D.new()
		var leg_sh := BoxShape3D.new()
		leg_sh.size = Vector3(0.18, 2.05, 0.95)
		leg_cs.shape = leg_sh
		leg_cs.position = Vector3(float(sx), 1.02, 0.0)
		frame_body.add_child(leg_cs)
	TrapMesh.cyl(frame_body, Vector3(0, 2.02, 0), 0.065, 0.065, 2.24, wood_dark, Vector3(0, 0, PI * 0.5), 8)
	var top_cs := CollisionShape3D.new()
	var top_sh := BoxShape3D.new()
	top_sh.size = Vector3(2.2, 0.16, 0.18)
	top_cs.shape = top_sh
	top_cs.position = Vector3(0.0, 2.02, 0.0)
	frame_body.add_child(top_cs)

	# 2. Dudukan Ayunan SOLID & CLIMBABLE (E) — bisa dipanjat atau dilompati kucing!
	var seat_body := StaticBody3D.new()
	seat_body.name = "SwingSeatClimbable"
	seat_body.add_to_group("climbable")
	seat_body.position = Vector3(0.0, 0.0, 0.0)
	n.add_child(seat_body)
	var seat_cs := CollisionShape3D.new()
	var seat_sh := BoxShape3D.new()
	seat_sh.size = Vector3(1.38, 0.56, 0.56)
	seat_cs.shape = seat_sh
	seat_cs.position = Vector3(0.0, 0.28, 0.0)
	seat_body.add_child(seat_cs)
	var back_cs := CollisionShape3D.new()
	var back_sh := BoxShape3D.new()
	back_sh.size = Vector3(1.38, 0.45, 0.12)
	back_cs.shape = back_sh
	back_cs.position = Vector3(0.0, 0.82, -0.22)
	seat_body.add_child(back_cs)

	# 3. Visual rantai & bangku gantung berpivot di balok atas (berayun halus saat dinaiki kucing!)
	_swing_pivot = TrapMesh.pivot(n, Vector3(0.0, 2.02, 0.0), "SwingSeatPivot")
	for rx in [-0.62, 0.62]:
		TrapMesh.cyl(_swing_pivot, Vector3(float(rx), -0.74, 0.0), 0.018, 0.018, 1.46, iron, Vector3.ZERO, 6)
	TrapMesh.box(_swing_pivot, Vector3(0.0, -1.46, 0.0), Vector3(1.38, 0.09, 0.54), wood)
	TrapMesh.box(_swing_pivot, Vector3(0.0, -1.18, -0.22), Vector3(1.38, 0.45, 0.075), wood)


## Meja Teh Sore Bundar berkaki besi + teko/cangkir + 2 kursi taman berkaki 4 dengan sandaran (climbable E!)
func _add_tea_table_set(pos: Vector3, wood: Material, wood_dark: Material, iron: Material) -> void:
	var cloth := LevelPropKit.get_fabric_material(Color(0.95, 0.91, 0.82))
	var porcelain := TrapMesh.mat("tea_porc", Color(0.94, 0.95, 0.96), 0.18, 0.1)
	var tea_accent := TrapMesh.mat("tea_acc", Color(0.24, 0.48, 0.66), 0.22)

	var table := StaticBody3D.new()
	table.add_to_group("climbable")
	table.position = pos
	var tcs := CollisionShape3D.new()
	var tsh := CylinderShape3D.new()
	tsh.radius = 0.78
	tsh.height = 0.82
	tcs.shape = tsh
	tcs.position = Vector3(0, 0.41, 0)
	table.add_child(tcs)
	# Kaki besi bundar berukir + papan meja + taplak bundar + teko & 2 cangkir
	TrapMesh.cyl(table, Vector3(0, 0.04, 0), 0.42, 0.48, 0.08, iron, Vector3.ZERO, 12)
	TrapMesh.cyl(table, Vector3(0, 0.42, 0), 0.06, 0.09, 0.76, iron, Vector3.ZERO, 10)
	TrapMesh.cyl(table, Vector3(0, 0.78, 0), 0.76, 0.76, 0.07, wood, Vector3.ZERO, 16)
	TrapMesh.cyl(table, Vector3(0, 0.82, 0), 0.64, 0.64, 0.02, cloth, Vector3.ZERO, 16)
	TrapMesh.sphere(table, Vector3(-0.14, 0.93, 0.06), 0.13, porcelain, Vector3(1.1, 0.92, 1.1), 10)
	TrapMesh.cyl(table, Vector3(-0.14, 1.04, 0.06), 0.05, 0.06, 0.06, tea_accent, Vector3.ZERO, 8)
	TrapMesh.cyl(table, Vector3(0.22, 0.88, -0.14), 0.06, 0.045, 0.1, porcelain, Vector3.ZERO, 8)
	TrapMesh.cyl(table, Vector3(0.18, 0.88, 0.2), 0.06, 0.045, 0.1, porcelain, Vector3.ZERO, 8)
	level_props.add_child(table)

	# 2 Kursi taman berkaki 4 dengan sandaran (climbable E)
	for cd in [[Vector3(-1.18, 0, 0), 90.0], [Vector3(1.18, 0, 0), -90.0]]:
		var ch := StaticBody3D.new()
		ch.add_to_group("climbable")
		ch.position = pos + (cd[0] as Vector3)
		ch.rotation_degrees.y = float(cd[1])
		var ccs := CollisionShape3D.new()
		var csh := BoxShape3D.new()
		csh.size = Vector3(0.62, 0.5, 0.62)
		ccs.shape = csh
		ccs.position = Vector3(0, 0.25, 0)
		ch.add_child(ccs)
		TrapMesh.box(ch, Vector3(0, 0.46, 0), Vector3(0.58, 0.06, 0.54), wood)
		TrapMesh.box(ch, Vector3(0, 0.78, -0.24), Vector3(0.56, 0.42, 0.06), wood_dark)
		for lx in [-0.24, 0.24]:
			for lz in [-0.22, 0.22]:
				TrapMesh.cyl(ch, Vector3(float(lx), 0.23, float(lz)), 0.025, 0.025, 0.46, iron, Vector3.ZERO, 6)
		level_props.add_child(ch)


## Lentera Batu Jepang (Toro) menyala hangat — SOLID anti-tembus!
func _add_japanese_toro_lantern(pos: Vector3, stone: Material, stone_dark: Material) -> void:
	var n := StaticBody3D.new()
	n.name = "ToroLanternSolid"
	n.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.46
	sh.height = 1.65
	cs.shape = sh
	cs.position = Vector3(0, 0.825, 0)
	n.add_child(cs)
	level_props.add_child(n)
	var warm := LevelPropKit.get_mat(Color(1.0, 0.88, 0.52), 0.2, 0.0, 1.8)
	TrapMesh.cyl(n, Vector3(0, 0.1, 0), 0.42, 0.5, 0.2, stone_dark, Vector3.ZERO, 6)
	TrapMesh.cyl(n, Vector3(0, 0.52, 0), 0.18, 0.22, 0.68, stone, Vector3.ZERO, 6)
	TrapMesh.cyl(n, Vector3(0, 0.92, 0), 0.36, 0.24, 0.14, stone_dark, Vector3.ZERO, 6)
	TrapMesh.box(n, Vector3(0, 1.16, 0), Vector3(0.32, 0.34, 0.32), warm)
	for sx in [-0.17, 0.17]:
		for sz in [-0.17, 0.17]:
			TrapMesh.box(n, Vector3(float(sx), 1.16, float(sz)), Vector3(0.06, 0.36, 0.06), stone_dark)
	TrapMesh.cyl(n, Vector3(0, 1.44, 0), 0.1, 0.56, 0.26, stone_dark, Vector3.ZERO, 6)
	TrapMesh.sphere(n, Vector3(0, 1.62, 0), 0.1, stone, Vector3.ONE, 8)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 1.18, 0)
	l.light_color = Color(1.0, 0.85, 0.52)
	l.light_energy = 1.1
	l.omni_range = 4.5
	l.shadow_enabled = false
	n.add_child(l)


func _add_picnic_basket_corner(pos: Vector3) -> void:
	var cloth := LevelPropKit.get_fabric_material(Color(0.84, 0.34, 0.28))
	var wicker := TrapMesh.noise_mat("wicker", Color(0.58, 0.4, 0.2), Color(0.72, 0.52, 0.28), Color(0.82, 0.64, 0.36), 3.0, 4.0, 0.86, 2.5, 0.6)
	_add_vis_box(pos + Vector3(0, 0.015, 0), Vector3(1.6, 0.02, 1.35), cloth)
	var sb := StaticBody3D.new()
	sb.name = "PicnicBasketSolid"
	sb.add_to_group("climbable")
	sb.position = pos + Vector3(-0.25, 0.0, -0.15)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.56, 0.38, 0.42)
	cs.shape = sh
	cs.position = Vector3(0, 0.19, 0)
	sb.add_child(cs)
	TrapMesh.box(sb, Vector3(0, 0.18, 0), Vector3(0.52, 0.32, 0.38), wicker)
	TrapMesh.box(sb, Vector3(0, 0.36, 0), Vector3(0.56, 0.05, 0.42), wicker)
	level_props.add_child(sb)


## Dermaga Kayu Terapung & Gerbang Pergola Bunga Bougainvillea (Revisi #11 & #12 — pengganti 4 balok raksasa!)
func _build_lake_dock_and_pergola(wood: Material, wood_dark: Material, stone: Material, stone_dark: Material, moss: Material) -> void:
	var flower_pink := TrapMesh.mat("boug_pink", Color(0.92, 0.24, 0.56), 0.55)
	var flower_lgt := TrapMesh.mat("boug_lgt", Color(0.98, 0.46, 0.72), 0.55)
	var vine := DecorTree._core_leaf_mat(0)

	# 1. Dermaga kayu tipis di tepi pantai barat danau (x = -7.0..-9.2, z = -62.4..-52.8)
	var dock := Node3D.new()
	dock.name = "WestLakeDock"
	level_props.add_child(dock)
	for i in range(16):
		var pz: float = -62.2 + float(i) * 0.6
		TrapMesh.box(dock, Vector3(-7.95, 0.06, pz), Vector3(1.55, 0.08, 0.48), wood if i % 2 == 0 else wood_dark)
	# Tiang tambat kecil solid & climbable di ujung dermaga
	var bollards := StaticBody3D.new()
	bollards.name = "DockBollardsSolid"
	bollards.add_to_group("climbable")
	dock.add_child(bollards)
	for pz in [-62.2, -59.8, -55.0, -52.8]:
		TrapMesh.cyl(bollards, Vector3(-7.18, 0.36, float(pz)), 0.075, 0.085, 0.72, wood_dark, Vector3.ZERO, 8)
		var bcs := CollisionShape3D.new()
		var bsh := CylinderShape3D.new()
		bsh.radius = 0.09
		bsh.height = 0.72
		bcs.shape = bsh
		bcs.position = Vector3(-7.18, 0.36, float(pz))
		bollards.add_child(bcs)

	# 2. Gerbang Pergola Terbuka Bertiang Ramping Solid (bukaan tengah lebar 3.7m di depan jembatan!)
	var perg := Node3D.new()
	perg.name = "BougainvilleaPergola"
	perg.position = Vector3(-8.3, 0.0, -57.5)
	level_props.add_child(perg)
	var perg_posts := StaticBody3D.new()
	perg_posts.name = "PergolaPostsSolid"
	perg.add_child(perg_posts)
	for px in [-0.95, 0.95]:
		for pz in [-3.4, -1.85, 1.85, 3.4]:
			TrapMesh.cyl(perg_posts, Vector3(float(px), 1.55, float(pz)), 0.09, 0.11, 3.1, wood_dark, Vector3.ZERO, 8)
			var pcs := CollisionShape3D.new()
			var psh := CylinderShape3D.new()
			psh.radius = 0.11
			psh.height = 3.1
			pcs.shape = psh
			pcs.position = Vector3(float(px), 1.55, float(pz))
			perg_posts.add_child(pcs)
	for pz in [-3.4, -1.7, 0.0, 1.7, 3.4]:
		TrapMesh.box(perg, Vector3(0.0, 3.12, float(pz)), Vector3(2.35, 0.11, 0.14), wood)
	for px in [-0.95, 0.95]:
		TrapMesh.box(perg, Vector3(float(px), 3.04, 0.0), Vector3(0.14, 0.12, 7.2), wood_dark)
	# Gugusan rambatan daun & bunga bougainvillea acak alami di atap & sisi tiang pergola
	var leaf_outer := DecorTree._leaf_mat(0)
	for bi in range(11):
		var bz: float = -3.3 + float(bi) * 0.66
		var bx: float = sin(float(bi) * 1.9) * 0.82
		var sc: float = 0.75 + fmod(float(bi) * 0.37, 0.55)
		TrapMesh.sphere(perg, Vector3(bx, 3.22 + sin(float(bi)) * 0.08, bz), 0.34 * sc, vine, Vector3(1.35, 0.52, 1.15), 8)
		TrapMesh.sphere(perg, Vector3(bx, 3.24, bz), 0.42 * sc, leaf_outer, Vector3(1.4, 0.58, 1.2), 8)
		for fi in range(3):
			var fa: float = float(bi * 3 + fi) * 1.7
			var fp := Vector3(bx + cos(fa) * 0.28 * sc, 3.26 + sin(fa) * 0.1, bz + sin(fa) * 0.24 * sc)
			TrapMesh.sphere(perg, fp, 0.11 * sc, flower_pink if (bi + fi) % 2 == 0 else flower_lgt, Vector3(1.15, 0.7, 1.15), 6)

	# 3. 2 Batu taman rendah berlumut (climbable E) untuk melompati Sprinkler pantai barat secara elegan
	_add_climbable_boulder_step(Vector3(-8.95, 0.0, -59.6), Vector3(0.95, 0.48, 1.1), stone, moss)
	_add_climbable_boulder_step(Vector3(-8.95, 0.0, -61.4), Vector3(0.95, 0.42, 1.0), stone_dark, moss)


func _add_garden_lantern(pos: Vector3) -> void:
	var iron := TrapMesh.mat("gl_iron", Color(0.16, 0.17, 0.19), 0.45, 0.6)
	var glow := LevelPropKit.get_mat(Color(1.0, 0.88, 0.52), 0.2, 0.0, 1.4)
	var sb := StaticBody3D.new()
	sb.name = "GardenLanternSolid"
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.15
	sh.height = 1.45
	cs.shape = sh
	cs.position = Vector3(0, 0.725, 0)
	sb.add_child(cs)
	TrapMesh.cyl(sb, Vector3(0, 0.55, 0), 0.05, 0.09, 1.1, iron, Vector3.ZERO, 8)
	TrapMesh.box(sb, Vector3(0, 1.18, 0), Vector3(0.24, 0.26, 0.24), glow)
	TrapMesh.cyl(sb, Vector3(0, 1.38, 0), 0.04, 0.24, 0.16, iron, Vector3.ZERO, 6)
	level_props.add_child(sb)


# ================================================================ TRAP & 3 SEBAB-AKIBAT
func _spawn_trap(script_res: GDScript, node_name: String, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.set_script(script_res)
	n.name = node_name
	n.position = pos
	n.rotation_degrees.y = rot_y_deg
	traps_root.add_child(n)
	return n


func _build_traps() -> void:
	# --- Babak 1: Lorong Kebun Sayur ---
	_spawn_trap(CUCUMBER_TRAP, "Act1_Cucumber", Vector3(0.65, 0.0, -5.2), 0.0)
	_spawn_trap(ROOT_POPUP_TRAP, "Act1_RootPopup", Vector3(-0.2, 0.0, -11.0), 0.0)

	# --- Babak 2: Kebun Buah Pendendam + Chomper rapi di tepi jalur (TIDAK numpuk di tengah!) ---
	var jaw_bush := _spawn_trap(JAW_BUSH_TRAP, "Act2_JawBush", Vector3(18.6, 0.0, -20.1), 0.0)
	var durian := _spawn_trap(DURIAN_DROP_TRAP, "Act2_DurianDrop", Vector3(14.2, 0.0, -18.5), 0.0)
	durian.set("jam_bush_target", jaw_bush)
	var apple := _spawn_trap(APPLE_TREE_TRAP, "Act2_AppleTree", Vector3(9.4, 0.0, -20.1), -30.0)
	apple.set("cause_target", durian)
	# 1 kembaran pasif Chomper berjarak rapi di bedengan seberang (celah jalan tengah tetap lega!)
	var d1 := _spawn_trap(JAW_BUSH_TRAP, "Act2_JawBushDecor1", Vector3(16.2, 0.0, -16.75), 180.0)
	d1.set("decor_only", true)

	# --- Babak 3: Rumah Kaca (Pipa Bocor + 4 Meja Bibit) & Lorong Pohon Tumbang ---
	_spawn_trap(HANGING_POT_TRAP, "Act3_HangingPot", Vector3(22.5, 0.0, -25.8), 0.0)
	_spawn_trap(FALLING_TREE_TRAP, "Act3_FallingTree", Vector3(20.4, 0.0, -36.6), 0.0)
	_spawn_trap(LAWNMOWER_TRAP, "Act3_Lawnmower", Vector3(22.8, 0.0, -43.2), 180.0)

	# --- Babak 4: Plaza Air Mancur & Patung Topiari Anjing (zona kejar 9m + gerak RETURN tanpa teleport!) ---
	var sprinkler_plaza := _spawn_trap(SPRINKLER_TRAP, "Act4_Sprinkler", Vector3(23.0, 0.02, -55.4), 0.0)
	sprinkler_plaza.set("push_dir_override", Vector3(1.0, 0.0, 0.0))
	var topiary := _spawn_trap(TOPIARY_DOG_TRAP, "Act4_TopiaryDog", Vector3(20.0, 0.0, -57.4), -90.0)
	topiary.set("sprinkler_target", sprinkler_plaza)

	# --- Babak 5: Danau Teratai & Jembatan Putri Malu ---
	var bridge_e := _spawn_trap(MIMOSA_BRIDGE_TRAP, "Act5_BridgeEast", Vector3(10.0, 0.0, -57.5), 0.0)
	bridge_e.set("direction_x", -1.0)
	var bridge_w := _spawn_trap(MIMOSA_BRIDGE_TRAP, "Act5_BridgeWest", Vector3(0.0, 0.0, -57.5), 0.0)
	bridge_w.set("direction_x", -1.0)
	var sprinkler_west := _spawn_trap(SPRINKLER_TRAP, "Act5_Sprinkler", Vector3(-7.4, 0.02, -59.6), 0.0)
	sprinkler_west.set("push_dir_override", Vector3(1.0, 0.0, 0.0))

	# --- Babak 6: Final Beringin Purba (Gelombang Akar & Ayunan Sulur) + Sebab-Akibat 3 (Lonceng Angin) ---
	_banyan_finale = _spawn_trap(BANYAN_FINALE_TRAP, "Act6_BanyanFinale", Vector3(-5.8, 0.0, -87.5), 0.0)
	_wind_chime = WindChimePost.new()
	_wind_chime.name = "Act6_WindChime"
	_wind_chime.position = Vector3(2.75, 0.0, -86.2)
	_wind_chime.set("banyan_target", _banyan_finale)
	traps_root.add_child(_wind_chime)


# ================================================================ MANSION & ANIMASI PINTU GANDA (REVISI #14!)
func _upgrade_mansion_facade() -> void:
	var facade: Node3D = $GiantMansionFacade
	var stone_dark := LevelPropKit.get_stone_material(true)
	var stone_light := LevelPropKit.get_stone_material(false)
	var wood_trim := LevelPropKit.get_wood_plank_material(Color(0.64, 0.46, 0.29))
	var wood_door := LevelPropKit.get_wood_plank_material(Color(0.47, 0.28, 0.15))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.36, 0.21, 0.11))
	var gold := TrapMesh.mat("door_gold", Color(0.98, 0.8, 0.22), 0.22, 0.85)
	var warm_glass := LevelPropKit.get_mat(Color(1.0, 0.87, 0.54), 0.08, 0.22, 0.65)
	var hall_glow := LevelPropKit.get_mat(Color(1.0, 0.84, 0.52), 0.25, 0.0, 1.55)
	_extra_floor_rects.append(Rect2(Vector2(-8.0, -115.0), Vector2(16.0, 9.5)))

	LevelPropKit.add_box_mat(facade, Vector3(0, 0.55, -4.5), Vector3(28.5, 1.1, 4.4), stone_dark, false)
	for cx in [-14.0, 14.0]:
		LevelPropKit.add_box_mat(facade, Vector3(float(cx), 6.0, -2.5), Vector3(0.55, 12.0, 0.55), stone_light, false)
	LevelPropKit.add_box_mat(facade, Vector3(0, 11.9, -4.4), Vector3(30.4, 0.42, 6.2), wood_trim, false)
	LevelPropKit.add_box_mat(facade, Vector3(8.5, 15.2, -5.2), Vector3(1.7, 4.2, 1.7), LevelPropKit.get_wall_plaster_material(Color(0.64, 0.33, 0.22)), false)
	LevelPropKit.add_box_mat(facade, Vector3(8.5, 17.4, -5.2), Vector3(2.0, 0.26, 2.0), stone_dark, false)

	for px in [-6.8, -3.5, 3.5, 6.8]:
		var pxf: float = float(px)
		LevelPropKit.add_box_mat(facade, Vector3(pxf, 0.62, 2.2), Vector3(1.22, 0.42, 1.22), stone_light, false)
		LevelPropKit.add_box_mat(facade, Vector3(pxf, 6.62, 2.2), Vector3(1.25, 0.34, 1.25), stone_light, false)
	for rx in [-5.1, 5.1]:
		LevelPropKit.add_box_mat(facade, Vector3(float(rx), 0.72, 4.5), Vector3(0.22, 0.95, 3.4), wood_trim, false)

	# Kusen luar pintu ganda + ruang cahaya interior hangat di balik pintu (terlihat saat pintu terbuka!)
	LevelPropKit.add_box_mat(facade, Vector3(-2.5, 3.45, -2.36), Vector3(0.42, 6.2, 0.38), wood_trim, false)
	LevelPropKit.add_box_mat(facade, Vector3(2.5, 3.45, -2.36), Vector3(0.42, 6.2, 0.38), wood_trim, false)
	LevelPropKit.add_box_mat(facade, Vector3(0.0, 6.52, -2.36), Vector3(5.42, 0.42, 0.42), wood_trim, false)
	# Latar interior hangat berpendar di balik pintu ganda
	TrapMesh.box(door_holder, Vector3(0.0, 2.95, -0.1), Vector3(4.56, 5.9, 0.08), hall_glow)
	_door_hall_light = OmniLight3D.new()
	_door_hall_light.position = Vector3(0.0, 2.2, 0.45)
	_door_hall_light.light_color = Color(1.0, 0.84, 0.5)
	_door_hall_light.light_energy = 0.45
	_door_hall_light.omni_range = 8.5
	_door_hall_light.shadow_enabled = false
	door_holder.add_child(_door_hall_light)

	# 2 Daun Pintu Kayu Berengsel (DoorLeftPivot & DoorRightPivot) — siap dianimasikan terbuka lebar!
	_door_left_pivot = TrapMesh.pivot(door_holder, Vector3(-2.28, 0.0, 0.04), "DoorLeftPivot")
	TrapMesh.box(_door_left_pivot, Vector3(1.13, 2.95, 0.0), Vector3(2.24, 5.9, 0.16), wood_door)
	TrapMesh.box(_door_left_pivot, Vector3(1.13, 4.25, 0.1), Vector3(1.6, 1.9, 0.06), wood_trim)
	TrapMesh.box(_door_left_pivot, Vector3(1.13, 1.75, 0.1), Vector3(1.6, 2.05, 0.06), wood_trim)
	TrapMesh.sphere(_door_left_pivot, Vector3(1.98, 2.45, 0.16), 0.16, gold, Vector3.ONE, 10)

	_door_right_pivot = TrapMesh.pivot(door_holder, Vector3(2.28, 0.0, 0.04), "DoorRightPivot")
	TrapMesh.box(_door_right_pivot, Vector3(-1.13, 2.95, 0.0), Vector3(2.24, 5.9, 0.16), wood_door)
	TrapMesh.box(_door_right_pivot, Vector3(-1.13, 4.25, 0.1), Vector3(1.6, 1.9, 0.06), wood_trim)
	TrapMesh.box(_door_right_pivot, Vector3(-1.13, 1.75, 0.1), Vector3(1.6, 2.05, 0.06), wood_trim)
	TrapMesh.sphere(_door_right_pivot, Vector3(-1.98, 2.45, 0.16), 0.16, gold, Vector3.ONE, 10)

	for lx in [-3.2, 3.2]:
		var lxf: float = float(lx)
		LevelPropKit.add_box(facade, Vector3(lxf, 4.5, -2.35), Vector3(0.26, 0.46, 0.26), Color(0.18, 0.19, 0.22), false, 0.0, 0.4, 0.5, false)
		LevelPropKit.add_sphere(facade, Vector3(lxf, 4.35, -2.2), 0.18, 0.28, Color(1.0, 0.9, 0.55), 0.2, 1.2, false)

	# Karpet merah sambutan + keset tenun alami di depan pintu + RAMP HALUS TANPA LOMPAT untuk tangga teras!
	# Matikan bibir collider tegak pada PorchStep1 & PorchStep2, ganti ramp landai 6.8° menyatu rata tanah!
	($GiantMansionFacade/PorchStep1/CollisionShape3D as CollisionShape3D).disabled = true
	($GiantMansionFacade/PorchStep2/CollisionShape3D as CollisionShape3D).disabled = true
	var stair_ramp := StaticBody3D.new()
	stair_ramp.name = "MansionStairSmoothRamp"
	var run_z: float = 3.6  # lokal z = 6.6 (tanah y = -0.015) -> lokal z = 3.0 (teras y = 0.425)
	var rise_y: float = 0.44
	var ang_x: float = atan2(rise_y, run_z)
	var ramp_len: float = sqrt(run_z * run_z + rise_y * rise_y)
	var thick_r: float = 0.16
	stair_ramp.position = Vector3(0.0, (0.425 - 0.015) * 0.5 - (thick_r * 0.5) * cos(ang_x), 4.8)
	stair_ramp.rotation.x = ang_x
	var srcs := CollisionShape3D.new()
	var srsh := BoxShape3D.new()
	srsh.size = Vector3(10.5, thick_r, ramp_len)
	srcs.shape = srsh
	stair_ramp.add_child(srcs)
	facade.add_child(stair_ramp)
	# Hamparan karpet merah landai menuruni tangga menuju taman agar tanjakan terbaca alami
	var carpet_ramp := TrapMesh.box(facade, Vector3(0.0, 0.215, 4.85), Vector3(2.4, 0.025, ramp_len), TrapMesh.mat("mansion_carpet_r", Color(0.58, 0.08, 0.09), 0.95), Vector3(ang_x, 0.0, 0.0))
	carpet_ramp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	LevelPropKit.add_box(facade, Vector3(0, 0.43, 1.15), Vector3(2.4, 0.025, 3.8), Color(0.58, 0.08, 0.09), false, 0.0, 0.95, 0.0, false)
	for tx in [-1.22, 1.22]:
		LevelPropKit.add_box(facade, Vector3(float(tx), 0.435, 1.15), Vector3(0.08, 0.03, 3.8), Color(0.95, 0.78, 0.24), false, 0.0, 0.35, 0.5, false)
	var mat_coir := TrapMesh.noise_mat("welcome_coir", Color(0.46, 0.32, 0.17), Color(0.6, 0.44, 0.25), Color(0.72, 0.55, 0.34), 2.8, 4.2, 0.95, 2.2, 0.5)
	_add_vis_box(Vector3(0, 0.438, -1.25), Vector3(2.8, 0.032, 1.05), mat_coir, facade)

	($GiantMansionFacade/WindowLeft as MeshInstance3D).material_override = warm_glass
	($GiantMansionFacade/WindowRight as MeshInstance3D).material_override = warm_glass
	for wx in [-8.5, 8.5]:
		var wxf: float = float(wx)
		LevelPropKit.add_box_mat(facade, Vector3(wxf, 4.4, -2.46), Vector3(3.9, 3.65, 0.2), wood_trim, false, 0.0, false)
		LevelPropKit.add_box_mat(facade, Vector3(wxf, 4.4, -2.28), Vector3(3.55, 0.14, 0.1), wood_dark, false, 0.0, false)
		LevelPropKit.add_box_mat(facade, Vector3(wxf, 4.4, -2.28), Vector3(0.14, 3.3, 0.1), wood_dark, false, 0.0, false)
		LevelPropKit.add_box_mat(facade, Vector3(wxf, 2.52, -2.2), Vector3(4.2, 0.28, 0.48), stone_light, false, 0.0, false)
		LevelPropKit.add_box(facade, Vector3(wxf - 2.25, 4.4, -2.36), Vector3(0.55, 3.45, 0.12), Color(0.42, 0.24, 0.16), false, 0.0, 0.75, 0.0, false)
		LevelPropKit.add_box(facade, Vector3(wxf + 2.25, 4.4, -2.36), Vector3(0.55, 3.45, 0.12), Color(0.42, 0.24, 0.16), false, 0.0, 0.75, 0.0, false)


## Animasi 2 daun pintu Mansion terbuka lebar + cahaya hangat interior memancar!
func open_mansion_doors() -> void:
	AudioManager.play_at(door_holder.global_position, "creak", -2.0, 0.85)
	var tw := create_tween()
	tw.set_parallel(true)
	if is_instance_valid(_door_left_pivot):
		tw.tween_property(_door_left_pivot, "rotation:y", -deg_to_rad(100.0), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_door_right_pivot):
		tw.tween_property(_door_right_pivot, "rotation:y", deg_to_rad(100.0), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_door_hall_light):
		tw.tween_property(_door_hall_light, "light_energy", 2.8, 0.7)


# ================================================================ PAPAN KAYU BERTIANG KE TANAH (REVISI #8!)
func _build_boards_and_signs() -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.62, 0.42, 0.24))
	var frame := LevelPropKit.get_wood_plank_material(Color(0.36, 0.22, 0.12))
	for b in ACT_BOARDS:
		_make_board(b[0], float(b[1]), str(b[2]), wood, frame, Vector3(1.72, 0.68, 0.05), bool(b[3]))
	for s in CORNER_SIGNS:
		_make_board(s[0], float(s[1]), str(s[2]), wood, frame, Vector3(1.5, 0.6, 0.05), bool(s[3]))


func _make_board(pos: Vector3, rot_y_deg: float, text_str: String, wood: Material, frame: Material, sz: Vector3, with_posts: bool) -> void:
	var root := Node3D.new()
	level_props.add_child(root)
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	TrapMesh.box(root, Vector3.ZERO, sz, frame)
	TrapMesh.box(root, Vector3(0, 0, 0.024), sz - Vector3(0.12, 0.12, 0.01), wood)
	for sy in [-sz.y * 0.44, sz.y * 0.44]:
		TrapMesh.cyl(root, Vector3(0, float(sy), 0.032), 0.024, 0.024, sz.x, frame, Vector3(0, 0, PI * 0.5), 8)
	# Jika papan berdiri bebas, WAJIB pasang 2 tiang kayu kokoh tertancap ke tanah y = 0 + collider solid!
	if with_posts:
		var post_h: float = pos.y + sz.y * 0.35
		var pb := StaticBody3D.new()
		pb.name = "BoardPostsSolid"
		root.add_child(pb)
		for px in [-sz.x * 0.38, sz.x * 0.38]:
			TrapMesh.cyl(pb, Vector3(float(px), -pos.y + post_h * 0.5, -0.04), 0.045, 0.055, post_h, frame, Vector3.ZERO, 8)
			var pcs := CollisionShape3D.new()
			var psh := CylinderShape3D.new()
			psh.radius = 0.06
			psh.height = post_h
			pcs.shape = psh
			pcs.position = Vector3(float(px), -pos.y + post_h * 0.5, -0.04)
			pb.add_child(pcs)
	var l := Label3D.new()
	l.text = text_str
	l.font_size = 32
	l.pixel_size = 0.0033
	l.modulate = Color(0.98, 0.93, 0.8)
	l.outline_modulate = Color(0.3, 0.16, 0.06)
	l.outline_size = 8
	l.line_spacing = -3.0
	l.position = Vector3(0, 0, 0.048)
	root.add_child(l)


# ================================================================ GRAFIK RIMBUN (NatureScatter + Pohon Realistis NatureKit)
func _build_zone_2_nature() -> void:
	var h1: float = maxf(NatureKit.mesh_height("quat_CommonTree_1"), 1.0)
	var h3: float = maxf(NatureKit.mesh_height("quat_CommonTree_3"), 1.0)
	var shade_trees := [
		[Vector3(-6.2, 0, 4.0), 6.2, 21],
		[Vector3(6.4, 0, 1.5), 6.8, 22],
		[Vector3(-6.5, 0, -14.0), 6.4, 23],
		[Vector3(7.0, 0, -12.0), 6.0, 24],
		[Vector3(16.0, 0, -25.5), 6.6, 25],
		[Vector3(31.5, 0, -24.0), 6.8, 26],
		[Vector3(32.5, 0, -42.0), 7.2, 27],
		[Vector3(32.5, 0, -56.0), 6.5, 28],
		[Vector3(12.5, 0, -47.0), 6.2, 29],
		[Vector3(-16.5, 0, -53.0), 6.8, 30],
		[Vector3(-15.5, 0, -66.0), 6.4, 31],
		[Vector3(7.2, 0, -76.0), 6.8, 32],
		[Vector3(7.6, 0, -96.0), 7.0, 33],
		[Vector3(-8.4, 0, -101.0), 6.5, 34],
	]
	for st in shade_trees:
		var seed_i: int = int(st[2])
		var m_name: String = "quat_CommonTree_1" if seed_i % 2 == 0 else "quat_CommonTree_3"
		var mh: float = h1 if seed_i % 2 == 0 else h3
		var tree_node := NatureKit.make_model(m_name, float(st[1]) / mh, float(seed_i) * 1.15, true)
		tree_node.position = st[0]
		level_props.add_child(tree_node)

	NatureScatter.scatter(self, level_props, {
		"seed": 206,
		"bounds": Rect2(Vector2(-26.0, -124.0), Vector2(68.0, 142.0)),
		"spawn": spawn_point.global_position,
		"lawn_density": 0.42,
		"lawn_far_density": 0.1,
		"lawn_band": 26,
		"verge_density": 0.14,
		"verge_max": 0.72,
		"rock_density": 0.004,
		"litter_per_tree": 22,
		"far_tree_count": 46,
		"far_tree_builder": func(p: Vector3, yaw: float, sc: float) -> void:
			var pick: int = absi(int(p.x * 13.0) + int(p.z * 7.0))
			var m_name: String = "quat_CommonTree_1" if pick % 2 == 0 else "quat_CommonTree_3"
			var mh: float = h1 if pick % 2 == 0 else h3
			var ft := NatureKit.make_model(m_name, (6.0 * sc) / mh, yaw, false)
			ft.position = p
			level_props.add_child(ft),
		"far_tree_min_band": 10,
		"far_tree_max_band": 62,
		"falling_leaf_emitters": 14,
		"trap_clear_radius": 2.0,
		"extra_floor_rects": _extra_floor_rects,
		"extra_clear_circles": [
			Vector3(20.0, 4.8, -57.4),
			Vector3(0.0, 3.6, -87.5),
		],
	})


func _physics_process(delta: float) -> void:
	if is_instance_valid(_swing_pivot):
		_swing_t += delta
		var amp: float = 0.025
		if is_instance_valid(player_cat):
			var d: float = Vector2(player_cat.global_position.x - _swing_center.x, player_cat.global_position.z - _swing_center.z).length()
			if d < 0.9 and player_cat.global_position.y > 0.35:
				amp = 0.095
		_swing_pivot.rotation.x = lerpf(_swing_pivot.rotation.x, sin(_swing_t * 2.4) * amp, clampf(delta * 5.0, 0.0, 1.0))


func _add_vis_box(pos: Vector3, size: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else level_props).add_child(mi)
	return mi


# ================================================================ TRANSISI & ANIMASI MASUK RUMAH
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_main_menu()


func _on_zone_exit_entered(body: Node3D) -> void:
	if _zone_completed:
		return
	if body != null and (body.is_in_group("player") or body.name == "PlayerCat"):
		if body.get("is_dead") == true:
			return
		_zone_completed = true
		body.set("controls_locked", true)
		for t in get_tree().get_nodes_in_group("traps"):
			if t != _banyan_finale and t.has_method("freeze_trap"):
				t.call("freeze_trap")
		open_mansion_doors()
		if is_instance_valid(_banyan_finale) and _banyan_finale.has_method("on_cat_passed"):
			_banyan_finale.call("on_cat_passed")
		# Kucing melangkah halus masuk melewati pintu terbuka sebelum transisi ke Zona 3
		var walk_tw := create_tween()
		walk_tw.tween_property(body, "global_position", Vector3(0.0, 0.55, -113.8), 1.15).set_trans(Tween.TRANS_SINE)
		await get_tree().create_timer(1.25).timeout
		if is_inside_tree():
			GameManager.advance_to_zone(ZONE_3_SCENE)


func _return_to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
