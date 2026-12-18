# PAWS & TRAPS — Basis Pengetahuan Proyek

Dokumen ini adalah bahan pengetahuan dasar untuk AI (dan developer baru) yang akan membangun, merawat, atau meng-upgrade proyek ini. Isinya diverifikasi terhadap kode dan scene di repo pada commit `c0332c4` (branch `mudin`, HEAD saat dokumen ini ditulis). Kode dan scene sama dengan `7116d57`, commit `c0332c4` hanya membersihkan dokumentasi dan file sampah.

**Urutan sumber kebenaran bila ada yang bertentangan:** kode dan scene di repo → dokumen ini → `docs/HANDOFF_GRAFIK.md` dan `docs/LAPORAN_GRAFIK.md` (riwayat fase grafik) → `README.md` (sebagian sudah usang, lihat §16).

Bahasa: komentar kode dan dokumen internal memakai Bahasa Indonesia, identifier memakai Inggris. Pertahankan kebiasaan ini.

---

## 1. Identitas proyek

| Item                             | Nilai                                                                                                                                            |
| -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| Judul game                       | PAWS & TRAPS (nama internal "Troll Cat Adventure")                                                                                               |
| `config/name` di `project.godot` | `THU - Troll Cat Adventure`                                                                                                                      |
| Genre                            | 3D third-person troll adventure, terinspirasi _Trees Hate You_                                                                                   |
| Premis                           | Kucing hitam kecil berkalung merah dan lonceng emas mencari jalan pulang ke kardusnya di dalam rumah raksasa, lewat 3 zona penuh jebakan "troll" |
| Engine                           | Godot 4.8 (Standard), renderer Forward Plus, fisika **Jolt Physics**, `physics_interpolation=true`                                               |
| Viewport                         | 1280×720, stretch `canvas_items`, aspect `expand`                                                                                                |
| Main scene                       | `res://scenes/main_menu.tscn`                                                                                                                    |
| Repo                             | https://github.com/cendol-dawet/paws-and-traps (branch kerja `mudin`, `main` = `b25bcef`)                                                        |
| Folder user data                 | `%APPDATA%\Godot\app_userdata\THU - Troll Cat Adventure\`                                                                                        |
| Dokumen lain di luar repo        | `Storyboard_PAWS_and_TRAPS.docx` (storyboard 16 panel, di root repo)                                                                             |

Kontrol: W/A/S/D atau panah (gerak relatif kamera, 8 arah), mouse atau Q/E (putar kamera), Space (lompat), ESC (kembali ke menu utama, **bukan pause**).

---

## 2. Aturan emas (jangan dilanggar tanpa izin eksplisit user)

1. **Commit hanya dilakukan user.** Agen tidak boleh `git add`, `git commit`, atau `git push`.
2. **Jangan menurunkan kualitas grafis**: SSAO, 4 shadow split, kepadatan rumput, fog, glow harus tetap. Ini permintaan eksplisit user.
3. **Jangan kembalikan driver ke D3D12.** D3D12 di Intel Iris Xe (laptop user) memicu `DEVICE_REMOVED`/hang acak. Vulkan stabil.
4. **Gameplay dibekukan** kecuali user meminta: timing, kecepatan, trigger, hitbox, collision, checkpoint, save, kontrol, kamera gameplay. Bila visual tidak pas dengan collision, sesuaikan **visualnya**.
5. **Path pivot kucing tidak boleh berubah**: `VisualRoot`, `BodyPivot`, `HeadPivot`, `TailPivot`, `LegFL/FR/BL/BR`. `player_cat.gd` dan `main_menu.gd` bergantung padanya.
6. **Jalankan Godot selalu dengan timeout.** Proses Godot pernah hang. Lihat §14.
7. Sebelum perubahan besar: cek `git status` dan `git log --oneline -3`. Jangan menimpa perubahan user yang tidak berkaitan.
8. Game harus tetap jalan tanpa file model eksternal (ada fallback prosedural, §9).
9. Ujung baris LF, UTF-8 tanpa BOM (`.gitattributes`: `* text=auto eol=lf`).

---

## 3. Struktur repo

```
project.godot            konfigurasi, autoload, setelan display dan fisika
CREDITS.md               atribusi aset (Black Cat CC BY 4.0 wajib dicantumkan)
README.md                ringkasan (sebagian usang)
scenes/
  main_menu.tscn         menu 3D (papan petunjuk kayu, panel checkpoint, panel volume)
  zone_1_street.tscn     Zone 1: jalan perumahan
  zone_2_garden.tscn     Zone 2: taman rumah besar
  zone_3_house.tscn      Zone 3: interior rumah (tampilan rumah boneka)
  player_cat.tscn        pemain
  checkpoint.tscn        bendera checkpoint
  finish_box.tscn        kardus tujuan + kartu kemenangan
  traps/                 17 scene trap
scripts/
  game_manager.gd        autoload: progres, checkpoint, respawn, input map, volume
  audio_manager.gd       autoload: SFX dan BGM sintesis (tanpa file audio)
  player_cat.gd          gerak, kamera, mati, respawn
  main_menu.gd           logika menu
  zone_1_street.gd / zone_2_garden.gd / zone_3_house.gd   builder zona
  checkpoint.gd / finish_box.gd
  level_prop_kit.gd      pustaka material dan prop prosedural (±72 KB, file terbesar)
  traps/                 satu script per trap
  visual/                cat_rig, cat_mesh_builder, cat_pose_modifier, nature_kit,
                         nature_scatter, trap_tree_visual, world_look
shaders/
  nature/                kaykit_nature, foliage_card, ground_terrain, world_surface, hedge
  characters/            cat_fur(+_shell), cat_eye, cat_fur_model(+_shell), cat_eye_model
  interior/              wood_floor, ceramic_tile, rug_fabric
  realistic_water, water_veil, sky_afternoon, wind_grass
assets/
  characters/cat/        black_cat.glb + tekstur ekstrak
  nature/kaykit/, nature/quaternius/ (+ textures/)
  textures/              tekstur seamless buatan sendiri (street, ground, nature, characters, common)
tools/                   skrip Python (di-.gdignore): cat/, texture_gen/
docs/                    dokumentasi (di-.gdignore, tidak diimpor Godot)
```

Folder `tools/` dan `docs/` memiliki `.gdignore`. Jangan hapus, agar Godot tidak membuat `.import` untuk isinya.

---

## 4. Arsitektur runtime

### 4.1 Autoload

- `GameManager` (`scripts/game_manager.gd`):
  - Mendaftarkan input map lewat kode (`move_left/right/forward/back`, `jump`, `pause_menu`). **Tidak ada di `project.godot`.**
  - State: `deaths`, `current_checkpoint_pos`, `has_checkpoint`, `current_scene_path`, `initial_spawn_pos`, `master_volume`, `unlocked_checkpoints: Array[Dictionary]`.
  - Sinyal: `deaths_changed(int)`, `checkpoint_reached(Vector3)`, `player_respawned(Node3D)`.
  - API: `set_checkpoint`, `select_checkpoint_by_id`, `advance_to_zone`, `respawn_player`, `save_progress`, `load_progress`, `has_save_file`, `reset_progress`, `set_master_volume`.
- `AudioManager` (`scripts/audio_manager.gd`): semua suara disintesis saat start (`AudioStreamWAV`, 22050 Hz): `play_jump/checkpoint/hit/tree_fall/troll/victory`, ditambah BGM loop. **Tidak ada file audio di repo.**

### 4.2 Alur game

```
main_menu ──New Game──> reset_progress() ──> zone_1_street
                                              │ ZoneExit (GrandEstateGate) -> advance_to_zone
                                              v
                                          zone_2_garden
                                              │ ZoneExit (GiantMansionFacade) -> advance_to_zone
                                              v
                                          zone_3_house ── FinishBox: 2× troll, lalu menang
                                              │ kartu: Play Again (reset + Zone 1) / Main Menu
```

- Menu: New Game, Continue (nonaktif bila tidak ada save), Checkpoints (daftar `unlocked_checkpoints`), Options (slider volume master), Quit.
- ESC di zona memanggil `_return_to_main_menu()` (pindah ke menu, tidak pause).
- `advance_to_zone`: `has_checkpoint=false`, `current_scene_path` diganti, save, lalu `change_scene_to_file` dipanggil deferred.

### 4.3 Save / settings

- `user://savegame.cfg` (ConfigFile): `[progress]` `deaths`, `current_checkpoint_pos`, `has_checkpoint`, `current_scene_path`; `[checkpoints]` `unlocked` (Array of `{id, label, scene_path, position}`).
- `user://settings.cfg`: `[audio] master_volume`.
- `reset_progress()` menghapus `savegame.cfg`. Run tes otomatis menulis ulang file ini (counter Deaths ikut naik). Hapus atau pulihkan setelah tes bila perlu.

### 4.4 Respawn

`GameManager.respawn_player(player)`: `deaths += 1`; posisi = `current_checkpoint_pos` bila `has_checkpoint`, selain itu `initial_spawn_pos` (diisi tiap zona di `_ready`); `y = max(base.y + (0.8 bila checkpoint), 0.85)`; velocity di-nol-kan; sinyal `player_respawned`; save bila perlu.

### 4.5 Checkpoint

`scenes/checkpoint.tscn` (Area3D, script `checkpoint.gd`): box trigger selebar `trigger_width=7.5`. `checkpoint_id`/`checkpoint_label` boleh kosong, id otomatis `"<nama_scene>_<x>_<z>"`. Saat aktif: bendera hijau, popup, SFX, `GameManager.set_checkpoint(...)`, simpan. Saat Continue tepat di checkpoint, ia langsung ditandai aktif tanpa popup.

### 4.6 FinishBox (Zone 3)

`finish_box.gd`: `max_trolls=2`. Dua kali kucing mendekat, kardus melompat menjauh (`troll_offset (4.2,0,-1.8)`, `second_troll_offset (-4.2,0,3.8)`) dengan toast "EITS!". Setelah troll ke-2, menyentuh `GoalTouchZone` memicu `_trigger_victory`: kontrol dikunci, kucing diposisikan di kardus, konfeti, kartu "SELAMAT! KUCING BERHASIL PULANG!" dengan Total Deaths.

---

## 5. Pemain dan kamera (`scripts/player_cat.gd`, `scenes/player_cat.tscn`)

`CharacterBody3D` di grup `"player"`, nama node `PlayerCat`. Kapsul collision r 0.18, tinggi 0.58.

| Parameter                   | Nilai                                                                                                                                     |
| --------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| `move_speed`                | 5.4                                                                                                                                       |
| `acceleration` / `friction` | 22 / 20                                                                                                                                   |
| `jump_velocity`             | 5.6                                                                                                                                       |
| Gravitasi                   | default project × 1.45 (di udara), × 1.5 saat mati                                                                                        |
| Kamera                      | `CameraPivot` (`top_level`) → `SpringArm3D` (panjang 3.9, pitch −16°) → `Camera3D` (fov 58), `pivot_height` 0.7, `camera_follow_speed` 12 |
| Putar kamera                | mouse sens 0.22, Q/E 115°/detik                                                                                                           |

**Kontrak yang dipakai semua trap:**

- `hit_by_trap(knockback_dir: Vector3 = Vector3.UP)`: diabaikan bila `is_dead` atau `_respawn_grace > 0`. Efek: mati, kamera bergetar, SFX. Arah horizontal → terpental `horiz*6.4 + (0, 7.6, 0)`. `Vector3.DOWN` (komponen horizontal < 0.3) → jatuh ke lubang (collision dimatikan, `velocity.y = -7.2`). Setelah 0.6 detik: respawn lewat `GameManager`, lalu `_respawn_grace = 0.25`.
- `apply_push(force: Vector3)`: dorongan non-fatal (air/semprotan); redam 24/detik; komponen Y hanya bila di lantai.
- Jatuh di bawah `y < -6` otomatis memanggil `hit_by_trap(Vector3.DOWN)`.
- Properti yang dibaca script lain: `is_dead`, `controls_locked`, `snap_camera()` (wajib dipanggil setelah memindahkan pemain), `trigger_camera_shake()`, `_cam_yaw_deg`.

---

## 6. Sistem trap

### 6.1 Konvensi

- Root `Node3D` + script. Area deteksi (`TriggerZone`/`DetectZone`/`ProximityZone`) `monitorable=false`. Hitbox berupa `Area3D` yang `monitoring`-nya dinyalakan hanya saat bahaya aktif.
- Pola umum: state machine (`enum State`), `_physics_process` hanya aktif selama trap bekerja (`set_physics_process(false)` saat idle), cooldown lalu reset. Setiap trap punya `_is_player(body)` yang mengecek grup `"player"` atau nama `PlayerCat`.
- Parameter timing dan kecepatan adalah `@export` di script, dan sebagian dioverride per instance di `.tscn` zona. **Jangan ubah nilainya di fase grafik.**
- Trap berbasis pohon memasang node `TreeModel` (`trap_tree_visual.gd`) sebagai anak pivot/carrier lama, sehingga hitbox dan animasi tidak berubah. Pohon trap dan pohon dekorasi memakai model yang sama (pemain tidak boleh bisa membedakan).
- Semua fisika memakai layer default. Hanya ada satu pengaturan layer di seluruh proyek (`collision_mask = 1` di `player_cat.tscn`). Area apa pun mendeteksi body apa pun, jadi filter dilakukan lewat `_is_player()`.
- Tidak ada pause atau waktu global yang diubah oleh trap.

### 6.2 Daftar 17 trap

| Trap (`scenes/traps/…`)  | Perilaku                                                                                               | Parameter utama (default script)                                           | Cara membunuh                                           |
| ------------------------ | ------------------------------------------------------------------------------------------------------ | -------------------------------------------------------------------------- | ------------------------------------------------------- |
| `falling_tree_trap`      | Pohon bergetar lalu tumbang (rotasi Z −90°), terbaring jadi penghalang padat sesaat, lalu berdiri lagi | shake 0.12 s, fall 0.18 s, linger 1.2 s, reset 2.8 s                       | `FallHitbox` Area3D                                     |
| `ground_popup_tree_trap` | Tanah bergetar (partikel) lalu pohon menyembul dari tanah                                              | warning 0.12, popup 0.12, stay 2.5 s; carrier y −4.8→0                     | `Hitbox` pada carrier                                   |
| `sky_drop_tree_trap`     | Bayangan membesar di tanah lalu pohon jatuh dari langit, squash saat mendarat                          | telegraph 0.16, drop_height 28, fall_speed 78, reset 2.8                   | `Hitbox` saat jatuh                                     |
| `wall_shoot_tree_trap`   | Pohon (horizontal) melesat sepanjang +X lokal                                                          | speed 23, jarak 11, reset 2.4                                              | `Hitbox`                                                |
| `moving_tree_trap`       | Pohon mengejar pemain (IDLE→CHASE→HEADBUTT→RECOVER→RETURN) lalu menyundul                              | chase 3.6, range 3.45, pitch −70°, headbutt 0.18 s, pause 1.05 s, leash 13 | `Hitbox` bola r 1.25 saat headbutt                      |
| `apple_tree_trap`        | Pohon apel menembak 2 apel per burst ke pemain dalam radius 7.4                                        | apple_speed 14.8, burst_interval 0.18, cooldown 1.55, nyawa apel 1.65 s    | Apel (Area3D dibuat saat runtime)                       |
| `cucumber_trap`          | Mentimun muncul dari tanah                                                                             | popup 0.09, stay 2.2                                                       | Hitbox                                                  |
| `falling_pot`            | Pot jatuh dari braket                                                                                  | perch_height 3.5, telegraph 0.16, fall_speed 28, reset 2.4                 | Hitbox, pecah di tanah                                  |
| `lawnmower_trap`         | Mesin pemotong rumput menyerbu lurus                                                                   | rev 0.14, speed 17.6, jarak 12.5, reset 2.6                                | Hitbox                                                  |
| `manhole_trap`           | Tutup got bergeser, kucing jatuh                                                                       | slide 1.75 m, open 0.13 s, terbuka 2.6 s                                   | `hit_by_trap(Vector3.DOWN)` bila `rel_y < 0.30`         |
| `rolling_trash_can`      | Tong sampah menggelinding                                                                              | speed 15.4, jarak 11.6, reset 2.0                                          | Hitbox                                                  |
| `water_hose_trap`        | Selang menyemprot, mendorong                                                                           | spray 1.5 s, cooldown 1.75, push 11.4                                      | **Non-fatal**, `apply_push`                             |
| `sprinkler_trap`         | Sprinkler berputar terus                                                                               | spin 2.05 rad/s, push 10.6                                                 | **Non-fatal**, `apply_push`                             |
| `office_chair_trap`      | Kursi kantor meluncur sambil berputar                                                                  | speed 15.2, jarak 11.2, spin 15, reset 2.2                                 | Hitbox                                                  |
| `roomba_trap`            | Robot pembersih patroli lalu mengejar                                                                  | patrol 4.2/2.8, chase 4.4, leash 10.5, pause 0.85                          | Hitbox                                                  |
| `spray_bottle_trap`      | Botol semprot menyemprot, mendorong                                                                    | spray 1.25, cooldown 1.5, push 12.6                                        | **Non-fatal**, `apply_push`                             |
| `toaster_trap`           | Pemanggang roti menembakkan roti panggang                                                              | speed 16, interval 1.35, nyawa 1.35                                        | Roti kena pemain; bagian atas toaster `hit_by_trap(UP)` |

### 6.3 Distribusi di zona (jumlah instance di `.tscn`)

- **Zone 1 (21):** ground_popup_tree 3, sky_drop_tree 3, manhole 3, moving_tree 3, water_hose 2, rolling_trash_can 2, falling_tree 2, falling_pot 2, wall_shoot_tree 1.
- **Zone 2 (20):** sky_drop_tree 3, lawnmower 3, cucumber 3, apple_tree 2, moving_tree 2, falling_tree 2, sprinkler 2, ground_popup_tree 2, wall_shoot_tree 1.
- **Zone 3 (16):** spray_bottle 5, office_chair 5, roomba 4, toaster 2.

Total 57 trap. README menyebut 13 jenis, yang benar 17.

Hitbox pohon trap lebih lebar daripada batang visualnya (mis. ground_popup r 1.25, sky_drop r 1.35). Karena itu, pangkal pohon diberi semak dan batu agar area mematikan terbaca. Lihat §8.4.

---

## 7. Zona

Tiap zona = scene `.tscn` (node tetap, trap, checkpoint, HUD) + script builder yang membangun lingkungan secara prosedural di `LevelProps`.

### 7.1 Node wajib di scene zona

`PlayerCat` (instance `player_cat.tscn`), `SpawnPoint` (Marker3D), `WorldEnvironment`, `DirectionalLight3D`, `LevelProps` (Node3D, tempat builder menaruh prop), `Traps` (Node3D, anak = instance trap), `Checkpoints` (anak = instance checkpoint), `HUD/TopLeftBar/DeathsCard/DeathsLabel`, `HUD/TopLeftBar/BtnMenu`, node lantai/tanah (`GroundBody/GrassMesh` untuk luar ruangan, `FloorBody/WoodFloorMesh` untuk Zone 3), dan penanda keluar (`ZoneExit`) atau `FinishBox`.

### 7.2 Pola `_ready()` zona

1. `Input.mouse_mode = CAPTURED`; `GameManager.current_scene_path = <path>`; `GameManager.initial_spawn_pos = spawn_point.global_position`.
2. `WorldLook.apply_outdoor(...)` (Zone 3: `apply_indoor`).
3. Pasang material ke mesh dasar, lalu `_build_zone_N_environment()` dan `_build_zone_N_nature()` (hanya zona luar ruangan).
4. Bila `GameManager.has_checkpoint`, tempatkan pemain di checkpoint (`y = max(cp.y + 0.9, 1.0)`), selain itu di spawn; panggil `snap_camera()`.
5. Hubungkan `deaths_changed` ke label HUD, tombol menu, dan `ZoneExit.body_entered`.

### 7.3 Koordinat penting (dunia, jalur utama menuju −Z)

| Zona   | Spawn       | Checkpoint 1       | Checkpoint 2      | Tujuan                                                            |
| ------ | ----------- | ------------------ | ----------------- | ----------------------------------------------------------------- |
| Zone 1 | (0, 1, 6.2) | (0, 0.02, −18.5)   | (26, 0.02, −23.5) | `GrandEstateGate` di (4, 0, −70), `ZoneExit` offset z +1.45       |
| Zone 2 | (0, 1, 6)   | (−16, 0.02, −12.5) | (−6, 0.02, −32.5) | `GiantMansionFacade` di (0, 0, −70), `ZoneExit` offset (0,1.6,−1) |
| Zone 3 | (0, 1, 4)   | (16.5, 0.02, −9)   | (−5.8, 0.02, −41) | `FinishBox` di (−1.2, 0.03, −55.8)                                |

Zone 1 punya percabangan 3 jalur dengan jalur tipuan (decoy). Zone 2 punya air mancur, danau (`add_garden_lake`) dan kolam. Zone 3 adalah rumah boneka tanpa atap (ruang tamu, lorong, dapur berubin, kamar akhir), dengan `IndoorLights` (OmniLight3D) yang dilembutkan lewat `_tune_indoor_lights()`.

### 7.4 Menambah zona baru (resep)

1. Duplikasi scene zona terdekat dan script builder-nya. Pertahankan nama node di §7.1 karena script memakai `@onready` dengan path tetap.
2. Set `GameManager.current_scene_path` dan `initial_spawn_pos` di `_ready`.
3. Ubah konstanta `*_SCENE` di zona sebelumnya, atau `advance_to_zone(...)`, agar mengarah ke zona baru.
4. Beri `checkpoint_id`/`checkpoint_label` unik bila ingin label rapi di menu Checkpoints (menu membaca `unlocked_checkpoints`, tidak mengenal zona secara hardcode).
5. Jalankan import headless dan capture (§14). Cek spawn, checkpoint, dan exit.

---

## 8. Sistem visual

### 8.1 `WorldLook` (`scripts/visual/world_look.gd`)

- `apply_outdoor(world_env, sun)` / `apply_indoor(...)`; `get_outdoor_environment()` / `get_indoor_environment()`.
- Langit memakai `shaders/sky_afternoon.gdshader`. Matahari: rotasi (−34°, 62°, 0), warna (1.0, 0.86, 0.66), energi 1.55 (×0.82 di dalam ruangan), 4 shadow split (0.08/0.22/0.5), jarak 60 m, blend split aktif.
- Tonemap Filmic. Luar ruangan: exposure 1.04, SSAO radius 1.1 / intensity 1.6, glow softlight 0.35. Dalam ruangan: ambient 0.48, exposure 1.02, SSAO radius 1.2 / intensity 1.4, glow 0.32. Fog eksponensial tipis dengan perspektif udara (`HAZE_COLOR`).
- `get_indoor_environment()` **hanya dipakai Zone 3**, jadi mengubahnya tidak memengaruhi zona luar.

### 8.2 `NatureKit` (`nature_kit.gd`) dan `NatureScatter` (`nature_scatter.gd`)

- `NatureKit.make_model(name, scale, yaw, cast_shadow)` mengembalikan `MeshInstance3D`. Nama model berprefiks `kay_` (KayKit, file `assets/nature/kaykit/<nama>.glb`) atau `quat_` (Quaternius, file `assets/nature/quaternius/<nama>.glb`); bila GLB tidak ada, otomatis memakai mesh prosedural (`build_procedural_tree/bush/rock/flower`). Material: `kaykit_material()` (shader membaca kelas daun/kayu/batu dari pita UV atlas), `card_material`, `ground_material`, `surface_material(kind)`, `hedge_material`.
- `NatureScatter.scatter(scene_root, out_parent, cfg)` menyebar rumput, tanaman tepi, batu, daun gugur, pohon latar memakai `MultiMesh` per chunk (tanpa collision). Grid 0.25 m; area trap, checkpoint, dan jalur dikosongkan (flood-fill dari spawn). Kunci `cfg`: `seed, bounds, spawn, lawn_density, lawn_far_density, lawn_band, lawn_open_height, lawn_edge_height, verge_density, verge_max, verge_min, verge_floor_max, verge_on_floor, verge_models, verge_weights, rock_density, litter_per_tree, far_tree_count, far_tree_min_band, far_tree_max_band, far_tree_models, falling_leaf_emitters, trap_clear_radius, reach_band, grass_visibility, extra_clear_circles, extra_floor_rects`. Waktu build ±0.4–0.6 detik per zona.

### 8.3 `LevelPropKit` (`level_prop_kit.gd`)

Pustaka `static func` untuk material dan prop prosedural, dipakai semua zona. Cache material di `_mat_cache` / `_tex_mat_cache` (kunci string).

- Material: `get_mat`, `get_grass_material`, `get_asphalt_material`, `get_paving_material`, `get_stone_material`, `get_wall_plaster_material`, `get_roof_tile_material`, `get_fabric_material`, `get_wood_plank_material`, `get_bark_material`, `get_water_material`, `get_wood_floor_material`, `get_tile_material`, `get_rug_material(color, size_xz)`, `get_path_stone_material`, `get_terracotta_material`.
- Primitif: `add_box`, `add_box_mat(parent, pos, size, mat, with_collider, rot_y_deg, cast_shadow)`, `add_cylinder(_mat)`, `add_sphere`, `add_trimmed_wall`.
- Prop luar ruangan: `add_tree`, `add_hedge`, `add_garden_boulder`, `add_wooden_arch`, `add_parked_car`, `add_street_lamp`, `add_mailbox`, `add_bench`, `add_mansion`, `add_fountain`, `add_pond`, `add_garden_lake`, `add_wood_fence`, `add_fire_hydrant`, `add_traffic_cone`, `add_zebra_crossing`, `add_cobble_path_batch`, `add_decoy_gate`, `add_signpost_arrow`, dan lainnya.
- Prop interior: `add_sofa`, `add_tv_stand`, `add_coffee_table`, `add_fridge`, `add_dining_set`, `add_bed`, `add_bookshelf`, `add_kitchen_counter_with_sink`, `add_patterned_rug`, `add_indoor_window`, `add_wall_painting`, `add_floor_lamp`, `add_indoor_plant`, `add_ottoman`, `add_nightstand_with_lamp`.
- `add_*` dengan `with_collider=true` membuat `StaticBody3D` + shape; dekorasi memakai `false`. **Prop dengan collider memengaruhi gameplay.**
- `apply_tree_textures(root)` dipanggil di `_ready()` tiap trap pohon.

### 8.4 `TreeModel` (`trap_tree_visual.gd`, `@tool`)

Properti: `model`, `world_height` (tinggi di dunia, meter), `yaw_deg`, `compensate_parent_scale`, `extra_models`, `extra_offsets`, `extra_scales`. Skala non-uniform milik parent (mis. `FallPivot` 1.12×1.48×1.12) dikompensasi agar model tidak gepeng. Gunakan `extra_*` untuk menambah semak/batu di pangkal tanpa menyentuh hitbox (dipakai di `ground_popup` dan `sky_drop`).

### 8.5 Kucing (`cat_rig.gd`, dipasang di node `VisualRoot`)

Dua mode, dipilih di `_ready()`:

- **Mode model** bila `res://assets/characters/cat/black_cat.glb` ada (`CAT_MODEL`): "Black Cat" (vinish.dev), ber-rig, `MODEL_SCALE=1.35`, diputar π di Y. `AnimationTree` dengan BlendSpace1D kecepatan (Idle 0, Walk 0.7, Trot 2.0, Run 4.0), lompat dari pose frame Run pada `LEAP_T=0.19`, duduk (menu dan saat menang). `cat_pose_modifier.gd` (`SkeletonModifier3D`) membaca rotasi `HeadPivot`/`TailPivot` yang ditulis `player_cat.gd`/`main_menu.gd`, lalu menerapkannya ke tulang `Neck1`, `Head`, `Tail1–4`, `Ear_L/R`. Lonceng emas dipasang lewat `BoneAttachment3D` di `Neck1`. Shader: `cat_fur_model` + `cat_fur_model_shell` (bulu), `cat_eye_model`.
- **Mode prosedural (fallback)** bila GLB tidak ada: tubuh dari `cat_mesh_builder.gd`, shader `cat_fur`, `cat_fur_shell`, `cat_eye`.
- Rig berjalan setelah `player_cat.gd` (`process_physics_priority = 10`). Di menu (parent bukan `CharacterBody3D`) rig masuk `_menu_mode` dengan `MENU_SCALE=1.6`.
- Kalung dibuat di Blender oleh `tools/cat/prepare_black_cat.py`. Build ulang: `blender -b --factory-startup --python tools\cat\prepare_black_cat.py -- <black-cat.glb asli> assets\characters\cat\black_cat.glb`, lalu `godot --headless --import`.

### 8.6 Shader

| Shader                                              | Fungsi dan catatan                                                                                                          |
| --------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| `nature/kaykit_nature`                              | Pohon/semak/batu KayKit, triplanar object-space, angin kecil                                                                |
| `nature/world_surface`                              | Aspal, paving, batu: triplanar dunia + anti-tiling                                                                          |
| `nature/ground_terrain`, `hedge`, `foliage_card`    | Tanah, pagar semak (box dibulatkan di vertex, collider tetap), kartu daun                                                   |
| `wind_grass`                                        | Rumput 3D beranimasi angin                                                                                                  |
| `sky_afternoon`                                     | Langit sore                                                                                                                 |
| `realistic_water`                                   | Air (danau, kolam). **Semua pola di world-space.** Gelombang arah + noise, fresnel, teal gelap, faktor `top` untuk sisi box |
| `water_veil`                                        | Tirai air mancur. UV dari posisi vertex lokal, noise periodik tanpa seam                                                    |
| `interior/wood_floor`, `ceramic_tile`, `rug_fabric` | Lantai kayu, keramik dapur, karpet, semuanya prosedural world-space (karpet memakai uniform `rug_half` untuk tepi tenun)    |
| `characters/*`                                      | Bulu, bulu shell, mata (versi prosedural dan versi model)                                                                   |

Aturan shader: hindari `inverse()`. UV `BoxMesh`/`CylinderMesh` tidak 0..1 di permukaan atas, jadi pola ditaruh di world-space atau posisi vertex lokal.

---

## 9. Aset dan lisensi

- KayKit Forest Nature Pack (FREE 1.0), Kay Lousberg, CC0: 19 model dipakai.
- Quaternius Stylized Nature MegaKit (Standard), CC0: 22 model dan 6 tekstur.
- Black Cat, vinish.dev, **CC BY 4.0 (wajib atribusi)**, dimodifikasi (kalung, lonceng, shader).
- Tekstur di `assets/textures/` dibuat prosedural oleh `tools/texture_gen/generate_textures.py` (seamless). `fix_import_settings.py` mengatur kompresi VRAM. `gltf_to_glb.py` menghasilkan GLB tanpa tekstur bawaan.
- Daftar model dan URL lengkap ada di `CREDITS.md`. **Perbarui `CREDITS.md` setiap menambah aset pihak ketiga.**

---

## 10. Performa dan kualitas (Intel Iris Xe, Vulkan, 1280×720, hasil tahap 5)

| Scene  | Diam (rata-rata fps) | Saat main (rata-rata / 1% low) |
| ------ | -------------------- | ------------------------------ |
| Menu   | 70                   | –                              |
| Zone 1 | 76                   | 59 / 33                        |
| Zone 2 | 58                   | 59 / 31                        |
| Zone 3 | 67                   | 60 / 33                        |

Game dibatasi GPU, bukan vsync (mematikan vsync tidak menaikkan FPS). Zone 2 paling berat. Penambahan efek baru harus diukur ulang. VRAM ±190 MB di Vulkan (433 MB di D3D12). Layar penuh/1080p dan GPU NVIDIA belum diukur.

Driver: `project.godot` **tidak** punya section `[rendering]` (dihapus di commit `534fbd0`). Godot 4.8 memilih Vulkan sendiri di laptop user, tetapi belum dikunci. Mengunci `rendering_device/driver.windows="vulkan"` menunggu keputusan user.

---

## 11. Konvensi kode

- GDScript bertipe (`var x: float`, `-> void`), indentasi tab, `@onready` untuk node, `@export` untuk parameter yang boleh di-tuning.
- Prop dan material dibangun lewat `static func` di `LevelPropKit`/`NatureKit`/`WorldLook` (tanpa `class_name`; dipakai dengan `const X = preload("res://…")`).
- Nama grup pemain `"player"`; semua trap cek via `_is_player()`.
- Komentar dan dokumen Bahasa Indonesia. Pesan commit mengikuti gaya `feat(scope): ...` / `chore(scope): ...`.
- Skrip sekali pakai, hasil tangkapan layar, dan log **tidak** masuk repo.
- Cache Python (`__pycache__/`, `*.pyc`) di-ignore.

---

## 12. Resep perubahan umum

**Menambah trap baru**

1. Buat `scenes/traps/<nama>.tscn` (root `Node3D`, area deteksi `monitorable=false`, hitbox `Area3D`) dan `scripts/traps/<nama>.gd` meniru trap terdekat (state machine, `_is_player`, `hit_by_trap`/`apply_push`, SFX dari `AudioManager`).
2. Matikan `monitoring` hitbox saat tidak berbahaya. Matikan `set_physics_process` saat idle.
3. Hindari skala non-uniform pada node yang punya `CollisionShape3D` (error Jolt, lihat §14).
4. Instance di bawah node bernama `Traps` pada scene zona. `NatureScatter` mengenali node itu berdasarkan nama (`Traps` dan `Checkpoints`) dan mengosongkan lingkaran di sekitar tiap anaknya (`trap_clear_radius`, 1.4 m untuk checkpoint). Jangan ganti nama kedua node itu.
5. Bila pakai pohon, pasang `TreeModel`, dan panggil `LevelPropKit.apply_tree_textures(self)` di `_ready()`.
6. Verifikasi dengan harness trap (§13): foto saat beraksi dan overlay hitbox.

**Menambah prop atau dekorasi:** tambahkan `static func add_...` di `level_prop_kit.gd`, pakai `get_mat`/material yang ada (cache!), `with_collider=false` untuk dekorasi. Jangan memindahkan collider yang sudah ada.

**Mengubah tampilan air, lantai, atau langit:** edit shader di `shaders/`, jalankan capture sebelum/sesudah. Pola harus world-space.

**Mengganti model kucing:** pertahankan path pivot (§2 butir 5) dan nama tulang yang dibaca `cat_pose_modifier.gd`, lalu cek lewat capture 6 sudut.

---

## 13. Alat bantu dev dan lokasi (di luar repo, spesifik mesin user)

| Alat                           | Lokasi                                                                                                                                      |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------- |
| Godot console                  | `d:\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe`                                                                        |
| Python (numpy, opencv, Pillow) | `C:\laragon\bin\python\python-3.10\python.exe`                                                                                              |
| Blender                        | `d:\blender\blender-5.1\blender.exe`                                                                                                        |
| Aset asli hasil ekstrak        | `d:\tmp\paws_assets\` (kaykit, quaternius, vinish)                                                                                          |
| Harness screenshot             | `d:\tmp\paws_tools\` : `capture.gd` + `run_capture.ps1 -json <shots.json> -log <log> -timeout <s>`, `sheet.py`, `compare.py`, `compare3.py` |
| Harness trap                   | `d:\tmp\paws_tools\trap_test.gd` + `run_trap.ps1` (arena uji, kucing dummy, overlay hitbox)                                                 |
| Bot playtest                   | `d:\tmp\paws_tools\playtest.gd` (A\* di grid hasil query fisika), `repro_win.gd`                                                            |
| Screenshot                     | `d:\tmp\paws_shots\` (`before`, `zones_final`, `cat_final`, `traps_final`, `playtest`, dst.)                                                |

Folder-folder itu **tidak ada di repo** dan mungkin tidak ada di mesin lain. Bukti terpilih (JPG) disalin ke `docs/laporan/`. Bila perlu dipakai lagi dan file hilang, tulis ulang dengan pola yang sama.

Shot list capture adalah JSON array: `{"scene":"res://scenes/zone_3_house.tscn","fresh":true,"wait":60,"out":"d:/tmp/.../x.png"}`, opsi `cam_pos`, `cam_look`, `fov`, `player_pos`, `yaw`, `cat_view`, `call_node`/`call`. Kunci `"fresh": true` memulai scene tanpa checkpoint.

---

## 14. Perintah dan jebakan penting

**Import dan menjalankan (selalu dengan timeout):**

```powershell
$g = "d:\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
$p = Start-Process $g -ArgumentList @("--headless","--path","`"$PWD`"","--import") `
     -RedirectStandardOutput out.log -RedirectStandardError err.log -PassThru -NoNewWindow
if (-not $p.WaitForExit(240000)) { $p.Kill(); "TIMEOUT" }
```

Hasil sehat: exit 0, tanpa `SCRIPT ERROR` atau `SHADER ERROR`. Shell tool kadang kembali sebelum proses Godot selesai, jadi tunggu proses (`Get-Process Godot*`) sebelum membaca log.

**Jebakan yang sudah pernah terjadi:**

- **Jolt dan skala non-uniform.** `Failed to correctly scale body 'Hitbox' ... not supported by Jolt Physics`. Skala non-uniform pada node yang memuat shape (Area3D/Body) ditolak dan diganti skala seragam. Terbit dari squash `tree_carrier.scale = (1.2, 0.82, 1.2)` di `sky_drop_tree_trap.gd` (136× per playtest penuh, ada sejak commit awal). Perbaikan yang disarankan: terapkan squash ke `TreeCarrier/TreeModel`.
- **D3D12 tidak stabil di Intel Iris Xe.** Gunakan Vulkan (default Godot di mesin itu).
- **Impor otomatis.** Membuka proyek membuat `.import`/`.uid` untuk aset baru. `docs/` dan `tools/` di-`.gdignore` agar JPG/skrip tidak diimpor.
- **Edit file lewat `[IO.File]::ReadAllText(...).Replace` di PowerShell sering gagal diam-diam** (karakter khusus atau kecocokan persis). Gunakan tool edit string yang melaporkan kegagalan, lalu verifikasi dengan `Select-String`.
- **Setelah memindahkan pemain lewat kode**, panggil `snap_camera()`.
- **`cat_rig.gd` harus berjalan sesudah `player_cat.gd`** (prioritas 10). Jangan ubah.
- **MultiMesh scatter tidak punya collision.** Jangan mengandalkannya sebagai penghalang.
- **Run tes menimpa `savegame.cfg`.** Cadangkan atau hapus sesudahnya.
- **Rig kucing butuh `BodyPivot` dst. di bawah `VisualRoot`.** Bila `_body == null`, rig diam saja.

---

## 15. Status terkini, bug terbuka, dan yang belum terverifikasi

**Riwayat git (`mudin`):** `540bab1` aset alam + `nature_kit`/scatter/zona, `534fbd0` kucing prosedural + hapus `[rendering]`, `7116d57` tahap 2–6 (model kucing, shader interior/air, dekorasi trap, CREDITS, laporan), `c0332c4` cleanup dokumentasi dan cache Python (HEAD, sama dengan `origin/mudin`). Dokumen ini sendiri belum di-commit.

**Bug gameplay terbuka (dicatat, belum diperbaiki):**

1. Kucing bisa mati setelah menang: `Final_Roomba` masih berjalan dan menabrak kucing yang duduk di kardus (~1 detik setelah kartu muncul). Counter naik (HUD 51, kartu "Total Deaths: 50"), kucing di-respawn, kartu tetap tampil, kontrol tetap terkunci. Penyebab paling mungkin: `hit_by_trap()` tidak mengecek `controls_locked`/menang, dan roomba tidak berhenti saat menang. Repro: `repro_win.gd`.
2. 136 error Jolt per playtest dari squash sky drop (lihat §14).
3. Keputusan desain: tombol Continue tetap aktif setelah tamat dan membawa pemain ke Zone 3.
4. Visual: semprotan botol di Zone 3 terlihat seperti lempeng air datar yang lebar.

**Belum terverifikasi:** playtest oleh manusia (rasa kontrol, kesulitan); menu Checkpoints, Options, pause (ESC), Play Again; FPS di layar penuh/1080p dan GPU NVIDIA; animasi kucing dan gerak air saat real-time; kemungkinan aliasing/berkedip pada karpet dan nat keramik saat kamera bergerak.

**Hasil tes bot (tahap 5):** alur penuh menu → Zone 1 → 2 → 3 → menang → menu berhasil (227 detik); 6 checkpoint dan 2 exit zona bekerja; tidak ada macet di collision. Bot hanya maju mengikuti rute dan tidak menghindari trap, jadi bukan ukuran kesulitan.

---

## 16. Dokumen lain dan ketidaksesuaian

- `docs/HANDOFF_GRAFIK.md`: riwayat dan keputusan fase grafik per tahap 1–6. Baca bila perlu konteks "mengapa".
- `docs/LAPORAN_GRAFIK.md`: laporan akhir fase grafik, performa, bug. `docs/laporan/*.jpg`: 8 lembar bukti.
- `README.md` **sebagian usang**: menyebut 13 trap (aktual 17), ESC "Return to Main Menu" (benar), daftar shader hanya `wind_grass` dan `realistic_water`, dan tidak menyebut kucing model, shader interior, `CREDITS.md`. Perbarui bila user meminta.
- `Storyboard_PAWS_and_TRAPS.docx`: storyboard presentasi, bukan sumber teknis.

---

## 17. Checklist sebelum menyerahkan pekerjaan

1. `git status` dan `git diff --stat` hanya memuat file yang memang dimaksud. Tidak ada `.tscn` gameplay, collision, atau `player_cat.gd` yang berubah tanpa izin.
2. `godot --headless --import` (dengan timeout) bersih: tanpa `SCRIPT ERROR`/`SHADER ERROR`.
3. Bukti visual (screenshot sebelum/sesudah) atau output perintah untuk setiap klaim.
4. Aset baru dicatat di `CREDITS.md`; keputusan dan status baru dicatat di dokumen ini atau `HANDOFF_GRAFIK.md`.
5. Jangan commit. Beri saran pesan commit ke user.
