extends Node3D
## Revisi Besar Zona 2 — Taman Mansion (6 Babak, 6 Checkpoint, 10 Ikan, Air Fatal,
## 3 Sebab-Akibat, Generator Dinding Otomatis Anti-Buntu, Remap Save Checkpoint,
## Grafik Rimbun NatureScatter + DecorTree + Eksplorasi Panjat ala Stray).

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

## Daftar lantai utama [x0, x1, z0, z1] yang saling bersambung mulus — sumber tunggal generator dinding otomatis!
const FLOORS: Array = [
	[-2.6, 2.6, -21.0, 8.4],      # F0: Babak 1 Lorong Kebun Sayur & Rak Pot
	[2.6, 25.0, -21.0, -16.0],    # F1: Babak 2 Kebun Buah Pendendam
	[20.0, 25.0, -45.0, -21.0],   # F2: Babak 3 Lorong Rumah Kaca & Pohon Tumbang
	[25.0, 28.8, -33.6, -26.4],   # F2_GH: Ruang Rumah Kaca (Greenhouse) melebar ke timur
	[12.0, 29.0, -61.0, -45.0],   # F3: Babak 4 Plaza Air Mancur & Kolam Koi Timur
	[-9.6, 12.0, -64.0, -51.0],   # F4: Babak 5 Danau Teratai & Pantai Barat
	[-9.6, 3.0, -70.0, -64.0],    # F5: Belokan jeda menuju Babak 6
	[-3.4, 3.4, -106.0, -70.0],   # F6: Babak 6 Teras Beringin Tua & Gazebo Taman
	[-7.5, 7.5, -114.5, -106.0],  # F6_PORCH: Teras tangga GiantMansionFacade
]

## Halaman saku dangkal berpagar kayu 0.9 m (climbable E) [x0, x1, z0, z1, axis, fence_coord, opt gap_center, opt gap_w]
const POCKETS: Array = [
	[-6.6, -2.6, -4.6, -0.2, "x", -2.6, -2.2, 1.0],     # Pocket 0: Babak 1 kebun pot
	[11.0, 14.8, -16.0, -13.0, "z", -16.0],              # Pocket 1: Babak 2 ceruk intip kebun buah
	[16.6, 20.0, -34.2, -30.2, "x", 20.0],               # Pocket 2: Babak 3 sudut saku kebun
	[-14.0, -9.6, -60.4, -54.6, "x", -9.6, -57.5, 1.0],  # Pocket 3: Babak 5 sudut istirahat tukang kebun
]

## Ujung terbuka khusus (gerbang masuk selatan & fasad mansion utara) agar tidak ditutup pagar semak
const OPEN_ENDS: Array = [
	[-3.0, 3.0, 8.4, 10.6],
	[-8.0, 8.0, -118.0, -114.5],
]

## 10 Ikan (FishPickup) tersebar di saku buntu, jalur panjat Stray, tepi kolam, daun teratai, dan karpet mansion
const FISH_SPOTS: Array[Vector3] = [
	Vector3(-5.0, 0.45, -2.4),     # 0: Saku buntu Babak 1
	Vector3(1.92, 1.85, -11.0),    # 1: Atas rak pot panjat ala Stray (Babak 1)
	Vector3(18.6, 0.45, -17.3),    # 2: Risiko dekat Semak Rahang (squeaky, Babak 2)
	Vector3(18.2, 0.45, -32.2),    # 3: Saku buntu kebun (Babak 3)
	Vector3(26.8, 1.55, -30.0),    # 4: Atas meja bibit Rumah Kaca (panjat E, Babak 3)
	Vector3(24.6, 0.45, -56.8),    # 5: Risiko tepi Kolam Koi Timur (Babak 4)
	Vector3(15.8, 0.45, -52.8),    # 6: Belakang Air Mancur (Babak 4)
	Vector3(1.6, 0.72, -54.2),     # 7: Risiko di daun teratai samping Jembatan Putri Malu (Babak 5)
	Vector3(-12.2, 0.45, -57.5),   # 8: Saku buntu tukang kebun (Babak 5)
	Vector3(0.0, 0.65, -108.2),    # 9: Umpan troll di karpet depan Pintu Mansion (squeaky, Babak 6)
]
const SQUEAKY_FISH: Array[int] = [2, 9]

## Papan kayu babak (teks 2 baris, gaya Zona 1)
const ACT_BOARDS: Array = [
	[Vector3(-2.52, 1.4, 3.2), 90.0, "Dilarang gali pot.\nTimunnya baru panen."],
	[Vector3(5.6, 1.4, -20.92), 0.0, "Awas duren jatuh.\nBukan gratis, Pus."],
	[Vector3(20.08, 1.4, -25.4), 90.0, "Rumah kaca adem.\nCoba panjat meja bibit."],
	[Vector3(24.92, 1.4, -47.8), -90.0, "Patung anjingnya cuma hiasan.\nCoba ngeong ke pipa."],
	[Vector3(12.2, 1.4, -53.2), -90.0, "Jembatannya pemalu.\nAirnya dingin, lho."],
	[Vector3(3.32, 1.4, -72.8), -90.0, "Beringinnya ramah.\nNeduh & ngeong di gazebo."],
]

## Plang kecil sudut/saku buntu
const CORNER_SIGNS: Array = [
	[Vector3(-6.52, 1.5, -2.4), 90.0, "DILARANG INJAK RUMPUT\n(Khusus Kucing)"],
	[Vector3(12.9, 1.48, -13.08), 180.0, "SUDUT INTIP\nAmati ketapel apel."],
	[Vector3(18.6, 1.48, -20.92), 0.0, "SEMAK HIAS\nJangan Disentuh, Lapar."],
	[Vector3(28.52, 1.55, -30.0), -90.0, "MEJA BIBIT\nPanjat (E) biar aman."],
	[Vector3(27.0, 1.5, -46.0), 0.0, "KOLAM KOI\nBukan Tempat Mandi"],
	[Vector3(-13.92, 1.5, -57.5), 90.0, "BANGKU TUKANG KEBUN\nNapas dulu, Pus."],
	[Vector3(2.65, 1.78, -108.9), 0.0, "SELAMAT DATANG\nLap kaki dulu, Pus."],
]

var _zone_completed: bool = false
var _fish_label: Label
var _banyan_finale: Node3D
var _water_killer_proxy: Node3D
var _water_rects: Array = []
var _extra_floor_rects: Array = []
var _wind_chime: Node3D

@onready var directional_light: DirectionalLight3D = $DirectionalLight3D
@onready var grass_mesh: MeshInstance3D = $GroundBody/GrassMesh
@onready var mansion_wall_mesh: MeshInstance3D = $GiantMansionFacade/MainWallBody/WallMesh
@onready var porch_mesh: MeshInstance3D = $GiantMansionFacade/PorchDeck/MeshInstance3D
@onready var step1_mesh: MeshInstance3D = $GiantMansionFacade/PorchStep1/MeshInstance3D
@onready var step2_mesh: MeshInstance3D = $GiantMansionFacade/PorchStep2/MeshInstance3D
@onready var door_mesh: MeshInstance3D = $GiantMansionFacade/GiantFrontDoor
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
		TrapMesh.box(self, Vector3(-0.25, 2.02, 0), Vector3(0.65, 0.08, 0.08), wood)
		# Patung burung kecil di puncak tiang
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
			_tubes.rotation.z = sin(Time.get_ticks_msec() * 0.003) * (0.18 if _cooldown > 2.0 else 0.04)

	func hear_meow(origin: Vector3) -> bool:
		if _frozen or _cooldown > 0.0:
			return false
		if origin.distance_to(global_position) > 6.5:
			return false
		_cooldown = 4.5
		AudioManager.play_at(global_position + Vector3(0, 1.8, 0), "checkpoint", -2.0, 1.45)
		TrapRhythm.float_text(self, Vector3(0, 2.45, 0), "*Ting-ting!* Beringin melongo!", Color(1.0, 0.94, 0.55), 1.8)
		if is_instance_valid(banyan_target) and banyan_target.has_method("stun_by_chime"):
			banyan_target.call("stun_by_chime", 1.65)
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
	door_mesh.material_override = LevelPropKit.get_wood_plank_material(Color(0.47, 0.28, 0.15))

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
## Memastikan save lama (misalnya koordinat z2_cp2 versi sebelumnya) selalu dipetakan ke posisi node
## checkpoint terbaru & valid di dalam koridor FLOORS (tidak akan pernah spawn di lapangan luar map!).
func _remap_saved_checkpoint() -> void:
	var saved := GameManager.current_checkpoint_pos
	var matched_id: String = ""
	# 1. Cek apakah koordinat tersimpan cocok dengan salah satu entri unlocked_checkpoints di save lama
	for e in GameManager.unlocked_checkpoints:
		if str(e.get("scene_path", "")) != "res://scenes/zone_2_garden.tscn":
			continue
		var ep: Vector3 = e.get("position", Vector3.ZERO)
		if Vector2(saved.x - ep.x, saved.z - ep.z).length() < 1.5:
			matched_id = str(e.get("id", ""))
			break
	# 2. Perbarui semua koordinat entri Zone 2 di unlocked_checkpoints sesuai posisi node terbaru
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
	# 3. Jika matched_id ada di scene baru, langsung pakai posisi terbarunya
	if matched_id != "" and cp_by_id.has(matched_id):
		GameManager.current_checkpoint_pos = cp_by_id[matched_id]
		return
	# 4. Validasi akhir: jika koordinat tersimpan berada di luar FLOORS atau di atas air fatal -> fallback aman!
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


# ================================================================ GENERATOR DINDING OTOMATIS (ANTI-BUNTU)
static func _walk_rects() -> Array:
	var out: Array = []
	for f in FLOORS:
		out.append([float(f[0]), float(f[1]), float(f[2]), float(f[3])])
	for pk in POCKETS:
		out.append([float(pk[0]), float(pk[1]), float(pk[2]), float(pk[3])])
	return out


## Kurangi persegi panjang `a` dengan `b` -> 0..4 sisa persegi panjang tanpa tumpang-tindih (pola Zone 1)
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
		# Plin batu tipis di kaki pagar semak agar tampak kokoh & menapak
		LevelPropKit.add_box_mat(level_props, Vector3(wx, 0.14, wz), Vector3(sx + 0.06, 0.28, sz + 0.06), stone_trim, false, 0.0, false)

	# Bangun pagar kayu 0.9 m (climbable E) di depan 4 halaman saku buntu
	var wood := LevelPropKit.get_wood_plank_material(Color(0.66, 0.46, 0.28))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.45, 0.29, 0.16))
	var paving := LevelPropKit.get_paving_material()
	for pk in POCKETS:
		var x0: float = float(pk[0])
		var x1: float = float(pk[1])
		var z0: float = float(pk[2])
		var z1: float = float(pk[3])
		_add_vis_box(Vector3((x0 + x1) * 0.5, 0.006, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.012, z1 - z0), paving)
		_extra_floor_rects.append(Rect2(Vector2(x0, z0), Vector2(x1 - x0, z1 - z0)))

		var along_z: bool = str(pk[4]) == "x"
		var fc: float = float(pk[5])
		var a0: float = z0 if along_z else x0
		var a1: float = z1 if along_z else x1
		var segs: Array = [[a0, a1]]
		if pk.size() > 7:
			var g0: float = float(pk[6]) - float(pk[7]) * 0.5
			var g1: float = float(pk[6]) + float(pk[7]) * 0.5
			segs = [[a0, g0], [g1, a1]]
		for seg in segs:
			var s0: float = float(seg[0])
			var s1: float = float(seg[1])
			var sl: float = s1 - s0
			if sl < 0.2:
				continue
			var mid: float = (s0 + s1) * 0.5
			var pos := Vector3(fc, FENCE_H * 0.5, mid) if along_z else Vector3(mid, FENCE_H * 0.5, fc)
			var size := Vector3(0.14, FENCE_H, sl) if along_z else Vector3(sl, FENCE_H, 0.14)
			var fb := _add_climbable_box(pos, size, wood)
			# Palang atas & bilah pagar kayu
			var top_sz := Vector3(0.18, 0.07, sl + 0.06) if along_z else Vector3(sl + 0.06, 0.07, 0.18)
			_add_vis_box(Vector3(0, FENCE_H * 0.5 - 0.02, 0), top_sz, wood_dark, fb)


# ================================================================ JALAN BATU & AIR FATAL
func _build_paths_and_water() -> void:
	var stone_dark := LevelPropKit.get_stone_material(true)
	var stone_light := LevelPropKit.get_stone_material(false)

	# Jalur batu pijakan organik sepanjang 6 babak
	LevelPropKit.add_cobble_path_batch(level_props, [
		# Babak 1
		Vector3(0, 0.02, 5.2), Vector3(0, 0.02, 2.2), Vector3(0, 0.02, -0.8), Vector3(0, 0.02, -3.8),
		Vector3(0.55, 0.02, -6.8), Vector3(0.0, 0.02, -10.0), Vector3(0.0, 0.02, -13.4), Vector3(0.0, 0.02, -16.8),
		Vector3(0.0, 0.02, -18.6),
		# Babak 2
		Vector3(3.2, 0.02, -18.5), Vector3(6.4, 0.02, -18.5), Vector3(9.8, 0.02, -18.5), Vector3(13.2, 0.02, -18.5),
		Vector3(16.6, 0.02, -18.5), Vector3(20.0, 0.02, -18.5), Vector3(22.5, 0.02, -19.2),
		# Babak 3 (Rumah Kaca & Pohon Tumbang)
		Vector3(22.5, 0.02, -22.8), Vector3(22.5, 0.02, -26.2), Vector3(22.5, 0.02, -29.8), Vector3(22.5, 0.02, -33.4),
		Vector3(22.5, 0.02, -37.2), Vector3(22.5, 0.02, -41.0), Vector3(22.5, 0.02, -44.8),
		# Babak 4 (Plaza Air Mancur)
		Vector3(22.5, 0.02, -47.8), Vector3(22.8, 0.02, -51.6), Vector3(22.8, 0.02, -55.4),
		Vector3(20.4, 0.02, -58.2), Vector3(16.6, 0.02, -58.2), Vector3(13.0, 0.02, -57.5),
		# Babak 5 (Pantai Barat -> Belokan Babak 6)
		Vector3(-8.2, 0.02, -57.5), Vector3(-8.2, 0.02, -61.5), Vector3(-7.4, 0.02, -66.0),
		Vector3(-3.8, 0.02, -67.2), Vector3(0.0, 0.02, -67.2),
		# Babak 6 (Teras Beringin Tua -> Mansion)
		Vector3(0, 0.02, -71.5), Vector3(0, 0.02, -75.5), Vector3(0, 0.02, -79.5), Vector3(0, 0.02, -83.5),
		Vector3(0, 0.02, -91.8), Vector3(0, 0.02, -96.0), Vector3(0, 0.02, -100.2), Vector3(0, 0.02, -104.2),
	], 1.38)

	# 1. Palung Air Koi kecil di Babak 1 (dekat Timun Kaget non-fatal!)
	_add_fatal_water(Vector3(-1.65, 0.0, -5.4), Vector2(1.4, 2.8), false)

	# 2. Plaza Air Mancur & Kolam Koi Timur (Babak 4)
	LevelPropKit.add_cylinder_mat(level_props, Vector3(19.5, 0.015, -53.2), 4.3, 4.4, 0.05, stone_dark, false)
	LevelPropKit.add_fountain(level_props, Vector3(19.5, 0.02, -53.2))
	_add_fatal_water(Vector3(19.5, 0.0, -53.2), Vector2(3.6, 3.6), true)
	_add_fatal_water(Vector3(26.8, 0.0, -53.2), Vector2(3.4, 10.6), false)

	# 3. Danau Teratai Babak 5 (x: -6.8..10.0, z: -63.4..-51.6)
	_add_fatal_water(Vector3(1.6, 0.0, -57.5), Vector2(16.8, 11.8), false)

	# Tanjakan batu landai di kedua bibir pantai danau (0.0 -> deck_y 0.30)
	_add_ramp(Vector3(10.45, 0.15, -57.5), Vector3(1.15, 0.3, 2.5), deg_to_rad(-15.0), stone_light)
	_add_ramp(Vector3(-7.25, 0.15, -57.5), Vector3(1.15, 0.3, 2.5), deg_to_rad(15.0), stone_light)

	# Pulau Batu Tengah (titik istirahat stamina Sprint di tengah danau!)
	var island := StaticBody3D.new()
	island.position = Vector3(1.6, 0.15, -57.5)
	var ics := CollisionShape3D.new()
	var ish := BoxShape3D.new()
	ish.size = Vector3(3.2, 0.3, 3.6)
	ics.shape = ish
	island.add_child(ics)
	LevelPropKit.add_box_mat(island, Vector3.ZERO, Vector3(3.2, 0.3, 3.6), stone_dark, false)
	LevelPropKit.add_box_mat(island, Vector3(0, 0.16, 0), Vector3(2.8, 0.04, 3.2), LevelPropKit.get_grass_material(), false)
	level_props.add_child(island)
	var isl_bench := LevelPropKit.add_bench(level_props, Vector3(1.6, 0.32, -58.65), 0.0)
	isl_bench.add_to_group("climbable")

	# Daun Teratai risiko di samping jembatan (tempat Fish #7) + daun teratai hias di permukaan danau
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

	# Batu alam NatureKit di sudut-sudut tepi danau & kolam koi (visual saja)
	for rp in [
		Vector3(-6.8, 0.0, -51.8), Vector3(9.8, 0.0, -51.9), Vector3(-6.8, 0.0, -63.1),
		Vector3(9.8, 0.0, -63.0), Vector3(25.1, 0.0, -48.0), Vector3(25.1, 0.0, -58.4),
	]:
		var rock := NatureKit.make_model("kay_Rock_2_B", 0.95, rp.x * 0.7 + rp.z, true)
		rock.position = rp - Vector3(0, 0.12, 0)
		level_props.add_child(rock)


func _add_ramp(pos: Vector3, size: Vector3, rot_z: float, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation.z = rot_z
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	level_props.add_child(sb)


func _add_fatal_water(pos: Vector3, size: Vector2, round_shape: bool) -> void:
	# Warna asli shaders/realistic_water.gdshader (serasi dengan langit sore WorldLook!)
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


# ================================================================ RUMAH KACA (BABAK 3) & GAZEBO (BABAK 6)
func _build_greenhouse_and_gazebo() -> void:
	# --- Mini Greenhouse di F2_GH (x: 25.0..28.8, z: -33.6..-26.4) ---
	var gh := Node3D.new()
	gh.name = "MiniGreenhouse"
	gh.position = Vector3(26.8, 0.0, -30.0)
	level_props.add_child(gh)

	var paving := LevelPropKit.get_paving_material()
	var frame := LevelPropKit.get_wood_plank_material(Color(0.84, 0.82, 0.76))
	var wood := LevelPropKit.get_wood_plank_material(Color(0.56, 0.38, 0.22))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.86, 0.95, 0.96, 0.28)
	glass.roughness = 0.08
	glass.metallic = 0.15
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.84, 0.56)
	glass.emission_energy_multiplier = 0.18

	_add_vis_box(Vector3(0, 0.015, 0), Vector3(4.0, 0.03, 7.2), paving, gh)
	_extra_floor_rects.append(Rect2(Vector2(24.6, -33.8), Vector2(4.4, 7.6)))

	# Tiang & rangka atap kaca tinggi (y = 3.5 agar kamera Stray lega!)
	for gx in [-1.75, 1.75]:
		for gz in [-3.4, 0.0, 3.4]:
			LevelPropKit.add_box_mat(gh, Vector3(float(gx), 1.8, float(gz)), Vector3(0.14, 3.6, 0.14), frame, false)
	for gz in [-3.4, 0.0, 3.4]:
		LevelPropKit.add_box_mat(gh, Vector3(0.0, 3.6, float(gz)), Vector3(3.7, 0.12, 0.14), frame, false)
	LevelPropKit.add_box_mat(gh, Vector3(0.0, 3.66, 0.0), Vector3(3.7, 0.06, 7.0), glass, false, 0.0, false)
	LevelPropKit.add_box_mat(gh, Vector3(1.78, 1.9, 0.0), Vector3(0.06, 3.4, 6.8), glass, false, 0.0, false)
	var gh_lamp := OmniLight3D.new()
	gh_lamp.position = Vector3(0.0, 2.9, 0.0)
	gh_lamp.light_color = Color(1.0, 0.86, 0.58)
	gh_lamp.light_energy = 1.4
	gh_lamp.omni_range = 7.0
	gh_lamp.shadow_enabled = false
	gh.add_child(gh_lamp)

	# 3 Meja bibit bertingkat (climbable E ala Stray! Fish #4 di meja tengah atas)
	var clay := TrapMesh.mat("gh_clay", Color(0.72, 0.34, 0.19), 0.78)
	var t_lo1 := _add_climbable_box(Vector3(26.8, 0.34, -27.4), Vector3(1.8, 0.68, 1.5), wood)
	var t_mid := _add_climbable_box(Vector3(26.8, 0.62, -30.0), Vector3(1.85, 1.24, 1.9), wood)
	var t_lo2 := _add_climbable_box(Vector3(26.8, 0.38, -32.4), Vector3(1.8, 0.76, 1.5), wood)
	for tb in [t_lo1, t_mid, t_lo2]:
		TrapMesh.cyl(tb, Vector3(0.55, 0.45, 0.35), 0.12, 0.09, 0.2, clay, Vector3.ZERO, 8)
		TrapMesh.sphere(tb, Vector3(0.55, 0.6, 0.35), 0.14, DecorTree._leaf_mat(0), Vector3.ONE, 8)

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


# ================================================================ STRAY CLIMBABLES & CERITA LINGKUNGAN
func _build_story_and_climbables() -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.58, 0.39, 0.22))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.4, 0.25, 0.14))
	var stone := LevelPropKit.get_stone_material(false)
	var clay := TrapMesh.mat("story_clay", Color(0.74, 0.36, 0.2), 0.78)
	var metal := TrapMesh.mat("story_metal", Color(0.24, 0.38, 0.46), 0.4, 0.65)
	var cloth := LevelPropKit.get_fabric_material(Color(0.92, 0.88, 0.78))

	# --- Babak 1: Rak Pot Bertingkat & Peti Kebun ala Stray (x = 1.92, z = -8.6..-13.0) ---
	# Kucing bisa panjat E melompati Akar Nongol dan mengambil Fish #1 di rak paling atas!
	_add_climbable_box(Vector3(1.92, 0.28, -8.8), Vector3(1.05, 0.56, 1.15), wood)
	_add_climbable_box(Vector3(1.92, 0.55, -10.0), Vector3(1.1, 1.1, 1.25), wood_dark)
	_add_climbable_box(Vector3(1.92, 0.72, -11.3), Vector3(1.1, 1.44, 1.35), wood)
	_add_climbable_box(Vector3(1.92, 0.42, -12.6), Vector3(1.05, 0.84, 1.1), wood_dark)
	# Saku buntu Babak 1 + gerobak dorong + lampu taman
	var b1 := LevelPropKit.add_bench(level_props, Vector3(-5.0, 0.02, -3.7), 0.0)
	b1.add_to_group("climbable")
	LevelPropKit.add_planter_pot(level_props, Vector3(-5.6, 0.02, -0.9))
	_add_wheelbarrow(Vector3(-1.7, 0.0, 3.8), 25.0, metal, wood_dark)
	_add_garden_lantern(Vector3(2.15, 0.0, 2.2))

	# --- Babak 2: Ceruk intip kebun buah (Pocket 1) + lampu taman ---
	var b2 := LevelPropKit.add_bench(level_props, Vector3(12.9, 0.02, -14.0), 180.0)
	b2.add_to_group("climbable")
	_add_wheelbarrow(Vector3(14.0, 0.0, -14.8), -50.0, metal, wood_dark)
	_add_garden_lantern(Vector3(6.8, 0.0, -16.5))

	# --- Babak 3: Peti panjat di samping koridor Lawnmower + saku kebun (Pocket 2) ---
	_add_climbable_box(Vector3(20.6, 0.36, -40.2), Vector3(1.0, 0.72, 1.4), wood)
	_add_climbable_box(Vector3(20.6, 0.52, -41.6), Vector3(1.0, 1.04, 1.25), wood_dark)
	LevelPropKit.add_planter_pot(level_props, Vector3(17.4, 0.02, -31.0))
	LevelPropKit.add_planter_pot(level_props, Vector3(17.6, 0.02, -33.3))
	_add_garden_lantern(Vector3(24.5, 0.0, -24.5))

	# --- Babak 4: Meja Teh Sore & Kursi Taman (climbable E) + Tempat Minum Burung ---
	var tea := _add_climbable_box(Vector3(16.0, 0.42, -56.6), Vector3(1.45, 0.84, 1.45), wood)
	_add_vis_box(Vector3(0, 0.43, 0), Vector3(1.5, 0.03, 1.5), cloth, tea)
	TrapMesh.cyl(tea, Vector3(-0.2, 0.54, 0.1), 0.14, 0.12, 0.2, clay, Vector3.ZERO, 10)
	_add_climbable_box(Vector3(14.6, 0.26, -56.6), Vector3(0.75, 0.52, 0.75), wood_dark)
	_add_climbable_box(Vector3(17.4, 0.26, -56.6), Vector3(0.75, 0.52, 0.75), wood_dark)
	var b4 := LevelPropKit.add_bench(level_props, Vector3(15.6, 0.02, -47.2), 0.0)
	b4.add_to_group("climbable")
	# Tempat minum burung (birdbath)
	TrapMesh.cyl(level_props, Vector3(14.4, 0.45, -50.2), 0.16, 0.24, 0.9, stone, Vector3.ZERO, 10)
	TrapMesh.cyl(level_props, Vector3(14.4, 0.94, -50.2), 0.52, 0.24, 0.16, stone, Vector3.ZERO, 12)
	_add_garden_lantern(Vector3(13.2, 0.0, -54.8))

	# --- Babak 5: Jalur Panjat Pergola Kayu ala Stray di Pantai Barat Danau + Pocket 3 ---
	# Memungkinkan kucing memanjat peti -> atap pergola (y = 1.32) untuk melompati Sprinkler pantai barat!
	_add_climbable_box(Vector3(-8.8, 0.3, -55.4), Vector3(1.1, 0.6, 1.25), wood)
	_add_climbable_box(Vector3(-8.8, 0.66, -57.8), Vector3(1.25, 1.32, 3.1), wood_dark)
	_add_climbable_box(Vector3(-8.8, 0.66, -60.8), Vector3(1.25, 1.32, 2.8), wood)
	_add_climbable_box(Vector3(-8.8, 0.34, -62.9), Vector3(1.1, 0.68, 1.25), wood_dark)
	var b5 := LevelPropKit.add_bench(level_props, Vector3(-12.2, 0.02, -59.4), 0.0)
	b5.add_to_group("climbable")
	_add_wheelbarrow(Vector3(-12.6, 0.0, -55.6), 40.0, metal, wood_dark)
	_add_garden_lantern(Vector3(-7.6, 0.0, -64.4))

	# --- Babak 6: Lentera koridor Teras Beringin ---
	_add_garden_lantern(Vector3(2.8, 0.0, -76.0))
	_add_garden_lantern(Vector3(-2.8, 0.0, -96.5))


func _add_wheelbarrow(pos: Vector3, rot_y_deg: float, metal: Material, wood: Material) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot_y_deg
	level_props.add_child(n)
	TrapMesh.box(n, Vector3(0, 0.42, 0), Vector3(0.68, 0.32, 0.95), metal)
	TrapMesh.cyl(n, Vector3(0, 0.2, -0.58), 0.2, 0.2, 0.1, TrapMesh.mat("wb_tire", Color(0.12, 0.12, 0.13), 0.9), Vector3(0, 0, PI * 0.5), 10)
	for sx in [-0.26, 0.26]:
		TrapMesh.cyl(n, Vector3(float(sx), 0.34, 0.58), 0.03, 0.03, 0.72, wood, Vector3(1.25, 0, 0), 8)
		TrapMesh.cyl(n, Vector3(float(sx), 0.18, 0.25), 0.03, 0.03, 0.36, wood, Vector3.ZERO, 6)


func _add_garden_lantern(pos: Vector3) -> void:
	var iron := TrapMesh.mat("gl_iron", Color(0.16, 0.17, 0.19), 0.45, 0.6)
	var glow := LevelPropKit.get_mat(Color(1.0, 0.88, 0.52), 0.2, 0.0, 1.4)
	TrapMesh.cyl(level_props, pos + Vector3(0, 0.55, 0), 0.05, 0.09, 1.1, iron, Vector3.ZERO, 8)
	TrapMesh.box(level_props, pos + Vector3(0, 1.18, 0), Vector3(0.24, 0.26, 0.24), glow)
	TrapMesh.cyl(level_props, pos + Vector3(0, 1.38, 0), 0.04, 0.24, 0.16, iron, Vector3.ZERO, 6)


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
	# --- Babak 1: Lorong Kebun Sayur & Rak Pot ---
	_spawn_trap(CUCUMBER_TRAP, "Act1_Cucumber", Vector3(0.65, 0.0, -5.2), 0.0)
	_spawn_trap(ROOT_POPUP_TRAP, "Act1_RootPopup", Vector3(-0.2, 0.0, -11.0), 0.0)

	# --- Babak 2: Kebun Buah Pendendam + Sebab-Akibat 1 ---
	var jaw_bush := _spawn_trap(JAW_BUSH_TRAP, "Act2_JawBush", Vector3(18.6, 0.0, -18.5), -90.0)
	var durian := _spawn_trap(DURIAN_DROP_TRAP, "Act2_DurianDrop", Vector3(14.2, 0.0, -18.5), 0.0)
	durian.set("jam_bush_target", jaw_bush)
	var apple := _spawn_trap(APPLE_TREE_TRAP, "Act2_AppleTree", Vector3(9.4, 0.0, -20.1), -30.0)
	apple.set("cause_target", durian)
	var d1 := _spawn_trap(JAW_BUSH_TRAP, "Act2_JawBushDecor1", Vector3(18.6, 0.0, -16.75), 0.0)
	d1.set("decor_only", true)
	var d2 := _spawn_trap(JAW_BUSH_TRAP, "Act2_JawBushDecor2", Vector3(16.6, 0.0, -20.15), 0.0)
	d2.set("decor_only", true)

	# --- Babak 3: Rumah Kaca & Lorong Pohon Tumbang ---
	_spawn_trap(HANGING_POT_TRAP, "Act3_HangingPot", Vector3(22.5, 0.0, -29.2), 0.0)
	_spawn_trap(FALLING_TREE_TRAP, "Act3_FallingTree", Vector3(20.4, 0.0, -36.6), 0.0)
	_spawn_trap(LAWNMOWER_TRAP, "Act3_Lawnmower", Vector3(22.8, 0.0, -43.2), 180.0)

	# --- Babak 4: Plaza Air Mancur & Topiari Anjing + Sebab-Akibat 2 ---
	var sprinkler_plaza := _spawn_trap(SPRINKLER_TRAP, "Act4_Sprinkler", Vector3(23.0, 0.02, -55.4), 0.0)
	sprinkler_plaza.set("push_dir_override", Vector3(1.0, 0.0, 0.0))
	var topiary := _spawn_trap(TOPIARY_DOG_TRAP, "Act4_TopiaryDog", Vector3(20.0, 0.0, -57.4), -90.0)
	topiary.set("sprinkler_target", sprinkler_plaza)

	# --- Babak 5: Danau Teratai & Jembatan Putri Malu ---
	var bridge_e := _spawn_trap(MIMOSA_BRIDGE_TRAP, "Act5_BridgeEast", Vector3(10.0, 0.0, -57.5), 0.0)
	bridge_e.set("direction_x", -1.0)
	var bridge_w := _spawn_trap(MIMOSA_BRIDGE_TRAP, "Act5_BridgeWest", Vector3(0.0, 0.0, -57.5), 0.0)
	bridge_w.set("direction_x", -1.0)
	var sprinkler_west := _spawn_trap(SPRINKLER_TRAP, "Act5_Sprinkler", Vector3(-7.6, 0.02, -59.6), 0.0)
	sprinkler_west.set("push_dir_override", Vector3(1.0, 0.0, 0.0))

	# --- Babak 6: Final Beringin Tua + Sebab-Akibat 3 (Lonceng Angin) + Gag Penutup ---
	_banyan_finale = _spawn_trap(BANYAN_FINALE_TRAP, "Act6_BanyanFinale", Vector3(-5.8, 0.0, -87.5), 0.0)
	_wind_chime = WindChimePost.new()
	_wind_chime.name = "Act6_WindChime"
	_wind_chime.position = Vector3(2.75, 0.0, -86.2)
	_wind_chime.set("banyan_target", _banyan_finale)
	traps_root.add_child(_wind_chime)


# ================================================================ MANSION & WELCOME MAT
func _upgrade_mansion_facade() -> void:
	var facade: Node3D = $GiantMansionFacade
	var stone_dark := LevelPropKit.get_stone_material(true)
	var stone_light := LevelPropKit.get_stone_material(false)
	var wood_trim := LevelPropKit.get_wood_plank_material(Color(0.64, 0.46, 0.29))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.40, 0.24, 0.13))
	var warm_glass := LevelPropKit.get_mat(Color(1.0, 0.87, 0.54), 0.08, 0.22, 0.65)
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

	LevelPropKit.add_box_mat(facade, Vector3(0, 3.48, -2.42), Vector3(5.2, 6.3, 0.32), wood_trim, false)
	for dx in [-1.05, 1.05]:
		var dxf: float = float(dx)
		LevelPropKit.add_box_mat(facade, Vector3(dxf, 4.6, -2.2), Vector3(1.55, 1.85, 0.08), wood_trim, false, 0.0, false)
		LevelPropKit.add_box_mat(facade, Vector3(dxf, 2.1, -2.2), Vector3(1.55, 2.05, 0.08), wood_trim, false, 0.0, false)
	for lx in [-3.2, 3.2]:
		var lxf: float = float(lx)
		LevelPropKit.add_box(facade, Vector3(lxf, 4.5, -2.35), Vector3(0.26, 0.46, 0.26), Color(0.18, 0.19, 0.22), false, 0.0, 0.4, 0.5, false)
		LevelPropKit.add_sphere(facade, Vector3(lxf, 4.35, -2.2), 0.18, 0.28, Color(1.0, 0.9, 0.55), 0.2, 1.2, false)

	# Karpet merah sambutan di tangga menuju pintu mansion
	LevelPropKit.add_box(facade, Vector3(0, 0.43, 1.4), Vector3(2.4, 0.025, 4.6), Color(0.58, 0.08, 0.09), false, 0.0, 0.95, 0.0, false)
	for tx in [-1.22, 1.22]:
		LevelPropKit.add_box(facade, Vector3(float(tx), 0.435, 1.4), Vector3(0.08, 0.03, 4.6), Color(0.95, 0.78, 0.24), false, 0.0, 0.35, 0.5, false)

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


# ================================================================ PAPAN KAYU & PLANG
func _build_boards_and_signs() -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.62, 0.42, 0.24))
	var frame := LevelPropKit.get_wood_plank_material(Color(0.36, 0.22, 0.12))
	for b in ACT_BOARDS:
		_make_board(b[0], float(b[1]), str(b[2]), wood, frame, Vector3(1.72, 0.68, 0.04))
	for s in CORNER_SIGNS:
		_make_board(s[0], float(s[1]), str(s[2]), wood, frame, Vector3(1.5, 0.6, 0.04))


func _make_board(pos: Vector3, rot_y_deg: float, text_str: String, wood: Material, frame: Material, sz: Vector3) -> void:
	var root := Node3D.new()
	level_props.add_child(root)
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	TrapMesh.box(root, Vector3.ZERO, sz, frame)
	TrapMesh.box(root, Vector3(0, 0, 0.02), sz - Vector3(0.12, 0.12, 0.01), wood)
	for sy in [-sz.y * 0.44, sz.y * 0.44]:
		TrapMesh.cyl(root, Vector3(0, float(sy), 0.03), 0.024, 0.024, sz.x, frame, Vector3(0, 0, PI * 0.5), 8)
	var l := Label3D.new()
	l.text = text_str
	l.font_size = 32
	l.pixel_size = 0.0033
	l.modulate = Color(0.98, 0.93, 0.8)
	l.outline_modulate = Color(0.3, 0.16, 0.06)
	l.outline_size = 8
	l.line_spacing = -3.0
	l.position = Vector3(0, 0, 0.042)
	root.add_child(l)


# ================================================================ GRAFIK RIMBUN ALA ZONA 1 (NatureScatter + DecorTree)
func _build_zone_2_nature() -> void:
	var lite := QualityPreset.detect() != QualityPreset.Preset.HIGH
	# Pohon peneduh DecorTree organik di balik pagar agar sinar matahari sore berbintik alami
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
		DecorTree.build(level_props, st[0], float(st[1]), int(st[2]), lite)

	# NatureScatter penuh: rumput 3D lebat, bunga tepi, batu alam, daun gugur, 46 pohon cakrawala, daun jatuh!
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
		"far_tree_builder": func(p: Vector3, _yaw: float, sc: float) -> void:
			DecorTree.build(level_props, p, 5.8 * sc, absi(int(p.x * 13.0) + int(p.z * 7.0) * 3), true),
		"far_tree_min_band": 10,
		"far_tree_max_band": 62,
		"falling_leaf_emitters": 14,
		"trap_clear_radius": 2.0,
		"extra_floor_rects": _extra_floor_rects,
		"extra_clear_circles": [
			Vector3(20.0, 4.8, -57.4),   # Jangkauan Topiari Anjing tetap bersih terbaca
			Vector3(0.0, 3.6, -87.5),    # Gazebo Taman
		],
	})


# ================================================================ HELPER KOTAK & CLIMBABLE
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


func _add_climbable_box(pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.add_to_group("climbable")
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	level_props.add_child(sb)
	return sb


# ================================================================ TRANSISI & INPUT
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
		for t in get_tree().get_nodes_in_group("traps"):
			if t != _banyan_finale and t.has_method("freeze_trap"):
				t.call("freeze_trap")
		if is_instance_valid(_banyan_finale) and _banyan_finale.has_method("on_cat_passed"):
			_banyan_finale.call("on_cat_passed")
		await get_tree().create_timer(1.05).timeout
		if is_inside_tree():
			GameManager.advance_to_zone(ZONE_3_SCENE)


func _return_to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
