# Implementation Plan: Zone 3 Interior Upgrade

## Overview

Rencana ini mengikuti 10 tahap di `docs/RENCANA_ZONE_3.md` §9. Bahasa implementasi: GDScript (Godot 4.8, Forward+, Vulkan, Jolt). Setiap tahap dikerjakan dan dites sendiri sebelum lanjut. Gameplay beku: jalur, 16 posisi trap, 2 checkpoint, FinishBox, path pivot kucing, hitbox dan timing trap tidak boleh berubah. Tidak ada `git add/commit/push`; commit hanya oleh user.

Konvensi uji yang dirujuk di setiap task:

- **Import sehat**: `godot --headless --import` dengan timeout; lulus bila exit 0 dan log tanpa `SCRIPT ERROR`/`SHADER ERROR`.
- **Screenshot**: harness `d:\tmp\paws_tools\capture.gd` (lewat `run_capture.ps1`) dengan `fresh:true`, before/after pada titik kamera yang disebut.
- **10 titik kamera** (§8 rencana): spawn (0,1,4), ruang tamu tengah, ambang pintu lorong, Checkpoint 1 (16.5,·,−9), kamar jebakan, dapur tengah, ambang pintu dapur→koridor, Checkpoint 2 (−5.8,·,−41), ruang akhir tengah, depan FinishBox (−1.2,·,−55.8).
- **Bot_Playtest**: `d:\tmp\paws_tools\playtest.gd` spawn→FinishBox. Wajib (bukan opsional) setiap kali collider berubah; task dianggap selesai hanya bila bot tembus.
- **Harness trap**: `d:\tmp\paws_tools\trap_test.gd` / `run_trap.ps1`, foto aksi dengan overlay hitbox.
- **Entri CREDITS**: tambahkan ke `CREDITS.md` per asset: nama, id, URL sumber, lisensi, dipakai sebagai, path lokal (format `AssetEntry` di design).
- Skrip uji tambahan ditulis di `d:\tmp\paws_tools\` (di luar repo), bukan di repo.

## Tasks

- [ ] 1. Tahap 1 — Tutup langit (plafon ~8 m + Dinding_Visual 3.2–8 m + header pintu 6.3–8 m + atap shadow-only, bayangan ON)
  - [x] 1.1 Rekam baseline sebelum perubahan apa pun
    - Simpan definisi 10 titik kamera ke `d:\tmp\paws_tools\zone3_cams.json`; ambil screenshot "before" semua titik
    - Tulis `d:\tmp\paws_tools\snapshot_zone3.gd` yang memuat `scenes/zone_3_house.tscn` headless dan mengekspor ke `baseline_zone3.json`: posisi/jumlah 16 trap, 2 checkpoint, transform & shape `FinishBox`/`TrollApproachZone`/`GoalTouchZone`, shape hitbox + parameter timing tiap trap, jumlah dan ukuran semua `CollisionShape3D`
    - Catat FPS baseline Zone 3 (acuan ≈ 60 rata-rata / 33 1% low)
    - Catat luminans rata-rata piksel kucing di spawn Zone 3 dan di akhir Zone 2 (grey card untuk task 1.6 dan 3.3)
    - Tidak mengubah file repo
    - _Requirements: 4.4, 5.1, 6.1, 6.3_
  - [x] 1.2 Tambah lapis visual opsional di `add_trimmed_wall`
    - File: `scripts/level_prop_kit.gd`
    - Parameter baru di akhir signature, mis. `visual_top: float = 0.0`. Bila `visual_top` > tinggi collider, buat `MeshInstance3D` box setebal collider (0.7 m) dari puncak collider sampai `visual_top` dengan material plester yang sama, tanpa `StaticBody3D`/`CollisionShape3D`, `cast_shadow` ON
    - Default 0.0 menjaga Zone 1 identik (Zone 1 juga memanggil fungsi ini)
    - Uji: import sehat; screenshot 1 titik Zone 1 sama dengan before
    - _Requirements: 4.1, 4.2_
  - [x] 1.3 Naikkan semua dinding Zone 3 ke 8 m secara visual
    - File: `scripts/zone_3_house.gd` (semua panggilan `add_trimmed_wall` di `_build_zone_3_dollhouse()`) dengan `visual_top = 8.0`
    - Trim atas tetap di 3.2 m sebagai chair rail (menutup sambungan collider–visual; 3.2 m ÷ 3 ≈ tinggi chair rail nyata); pastikan tidak z-fighting dengan lapis visual
    - Uji: import sehat; screenshot spawn, Checkpoint 1, depan FinishBox
    - _Requirements: 4.1, 4.2_
  - [x] 1.4 Isi area di atas setiap pintu
    - File: `scripts/zone_3_house.gd`, fungsi baru `_build_ceiling_and_highwalls()` dipanggil dari `_build_zone_3_dollhouse()`
    - Daftar celah pintu dari tata letak dinding (pintu teras spawn, ruang tamu→lorong, percabangan kiri/kanan, dapur→koridor, koridor→ruang akhir); tiap celah diberi header 6.3–8 m (kusen pintu nyata 2.1 m × 3) + kusen kayu vertikal 0–6.3 m (`get_wood_plank_material`), tanpa collision, `cast_shadow` ON. Jangan mengisi mulai 3.2 m: pintu akan terbaca setinggi ±1 m nyata
    - Uji: screenshot ambang pintu lorong dan dapur→koridor; kamera (maks ±3.4 m) tidak menembus header saat melewati pintu
    - _Requirements: 4.2, 4.3_
  - [x] 1.5 Tambah plafon per ruangan
    - File: `scripts/zone_3_house.gd` (`_build_ceiling_and_highwalls()`)
    - Box tebal ≥ 0.4 m di y ≈ 8 m menutup footprint tiap ruangan dan lorong termasuk di atas dinding, material plester terang (`get_wall_plaster_material`, prosedural, tanpa asset), tanpa collision, `cast_shadow` ON
    - Tambah satu atap box `SHADOW_CASTING_SETTING_SHADOWS_ONLY` (y ≈ 8.5, tebal ≥ 0.5 m) yang menutup seluruh denah 68×90 agar sambungan antar-panel tidak membocorkan matahari
    - Uji: import sehat; screenshot 10 titik kamera; tidak ada lantai tersinari matahari di bawah plafon kecuali di depan pintu teras
    - _Requirements: 4.1, 4.2_
  - [x] 1.6 Turunkan 4 OmniLight interior ke bawah plafon
    - File: `scripts/zone_3_house.gd` (`_tune_indoor_lights()`); posisi y baseline 8.5 berada di atas plafon 8 m dan akan tertutup
    - Set y ≈ 7.2 untuk LivingRoom, HallBranch, Kitchen, FinalRoom; sesuaikan energi/range dan ambient agar terang sebanding baseline setelah matahari terblokir
    - Di fungsi yang sama: naikkan `directional_shadow_max_distance` bila lorong terpanjang (±32 m) masih memperlihatkan lantai tersinari di bawah plafon (lewat script, `zone_3_house.tscn` tidak disentuh)
    - Uji: screenshot before/after ruang tamu, dapur, ruang akhir; luminans kucing di spawn ±15% dari baseline task 1.1
    - _Requirements: 3.3, 4.1_
  - [x] 1.7 Verifikasi Tahap 1
    - Import sehat; screenshot 10 titik `fresh:true` pada pitch −16° dan +6°: nol langit di semua foto
    - Cek tinggi maksimum kamera gameplay ±3.4 m (pitch −44°) di bawah header 6.3 m dan plafon 8 m; cek sudut ruangan dan sambungan plafon tanpa garis cahaya bocor
    - `git status`: hanya `scripts/level_prop_kit.gd` dan `scripts/zone_3_house.gd` berubah
    - _Requirements: 4.1, 4.4_
  - [ ]\* 1.8 Property test: tidak ada langit terlihat
    - **Property 1: Tidak ada langit terlihat di jalur pemain**
    - Skrip `d:\tmp\paws_tools\sky_check.gd`: saat runtime ganti background `Environment` ke warna magenta murni, render 10 titik kamera pada pitch −16° dan +6°, hitung piksel magenta; lulus bila 0 di semua foto
    - **Validates: Requirements 4.1, 4.4**
  - [ ]\* 1.9 Property test: elemen gameplay dan collider tidak berubah
    - **Property 2: Elemen gameplay tidak berubah**
    - Jalankan `snapshot_zone3.gd`, diff terhadap `baseline_zone3.json`; termasuk jumlah `CollisionShape3D` tidak bertambah
    - **Validates: Requirements 5.1**

- [ ] 2. Checkpoint — Tahap 1 selesai
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 3. Tahap 2 — Arsitektur & cahaya
  - [x] 3.1 Buat `QualityPreset`
    - File baru: `scripts/visual/quality_preset.gd` (`class_name QualityPreset`, static; bukan autoload agar `project.godot` tidak berubah)
    - `enum Preset { HIGH, FALLBACK }`; `detect_from_name(adapter: String) -> Preset` (NVIDIA/GeForce/RTX → HIGH, lainnya FALLBACK); `detect()` memakai `RenderingServer.get_video_adapter_name()` dan menghormati override user arg `--quality=high|fallback`
    - Tidak menyentuh fisika dan tidak menulis section `[rendering]`/D3D12
    - Uji: import sehat; preset terpilih tercetak sekali di log
    - _Requirements: 7.1, 7.3_
  - [ ]\* 3.2 Unit test `QualityPreset.detect_from_name`
    - Skrip `d:\tmp\paws_tools\test_quality_preset.gd`: "NVIDIA GeForce RTX 3060" → HIGH, "Intel(R) Iris(R) Xe Graphics" → FALLBACK, "" → FALLBACK, "AMD Radeon" → FALLBACK
    - _Requirements: 7.1_
  - [x] 3.3 Perluas `WorldLook.apply_indoor` dengan parameter preset
    - File: `scripts/visual/world_look.gd`; signature `apply_indoor(world_env, sun, preset := QualityPreset.Preset.FALLBACK)`
    - Cache `Environment` per preset (sekarang satu `_indoor_env`). HIGH: SDFGI (`sdfgi_use_occlusion = true`, `sdfgi_read_sky_light = false`), volumetric fog tipis, SSAO, SSIL. FALLBACK: SDFGI/fog/SSIL off, SSAO radius kecil. Ambient sumber warna (bukan sky). Tonemap tetap Filmic dengan white point sama seperti Zone 1–2; eksposur tetap per preset, tanpa auto exposure
    - Hanya `get_indoor_environment()` yang berubah, sehingga Zone 1–2 tidak terpengaruh
    - Uji: import sehat; screenshot Zone 2 satu titik identik dengan before; luminans kucing di spawn Zone 3 ±15% dari akhir Zone 2 di kedua preset
    - _Requirements: 7.1, 7.3, 7.4_
  - [x] 3.4 Pakai preset di Zone 3
    - File: `scripts/zone_3_house.gd` (`_ready()`): `var preset := QualityPreset.detect()`, teruskan ke `WorldLook.apply_indoor` dan simpan untuk builder berikutnya
    - Uji: screenshot ruang tamu dengan `--quality=high` dan `--quality=fallback`
    - _Requirements: 7.1_
  - [x] 3.5 Material PBR lantai kayu dan dinding plester
    - Unduh `oak_wood_planks` (atau `laminate_floor_02`) dan `beige_wall_001` (atau `plastered_wall_04`) resolusi 1k–2k ke `assets/interior/materials/<id>/`
    - File: `scripts/level_prop_kit.gd` fungsi baru khusus interior (mis. `get_interior_wall_material()`), sehingga `get_wall_plaster_material` dan Zone 1 tidak berubah; lantai di `scripts/zone_3_house.gd` (`_ready()`)
    - Fallback bila file tidak ada: shader `shaders/interior/wood_floor.gdshader` dan `get_wall_plaster_material`
    - CREDITS: entri untuk kedua material
    - Uji: import sehat; screenshot ruang tamu; rename sementara folder asset → scene tetap jalan dengan fallback
    - _Requirements: 3.1, 8.1, 8.2, 8.3, 8.4_
  - [x] 3.6 Detail setinggi mata: wainscoting, skirting, outlet, bayangan kontak, crown molding
    - File: `scripts/zone_3_house.gd`, fungsi baru `_build_crown_and_baseboard()`
    - Prioritas detail di 0–3.2 m: panel kayu wainscoting di bawah chair rail, skirting ±0.35 m, outlet listrik (pelat ±0.24×0.36 m di y ≈ 0.9 m) rata dinding, decal gelap lembut di bawah perabot sebagai bayangan kontak. Crown molding sederhana di y ≈ 8 m. Semuanya tanpa collider
    - Uji: screenshot ruang tamu dan lorong pada pitch default
    - _Requirements: 3.1, 3.2_
  - [x] 3.7 Bukaan jendela besar dan backdrop luar
    - File: `scripts/level_prop_kit.gd` (opsi bukaan pada lapis visual) dan `scripts/zone_3_house.gd`
    - Buat bukaan di lapis `Dinding_Visual` (di atas 3.2 m, collider tidak disentuh) minimal satu per ruangan yang menghadap matahari; di belakangnya kartu emissive backdrop dari HDRI Poly Haven (`rosendal_park_sunset`/`rooitou_park`/`sisulu`) di `assets/interior/backdrop/`
    - Fallback: kartu warna gradien sore prosedural
    - CREDITS: entri HDRI yang dipakai
    - Uji: screenshot 10 titik; pastikan bukaan tidak memperlihatkan background langit
    - _Requirements: 3.3, 4.1, 8.3, 8.4_
  - [x] 3.8 Arah matahari dan bayangan interior
    - File: `scenes/zone_3_house.tscn` (transform `DirectionalLight3D`, warna tetap ±1.0, 0.89, 0.71); bayangan plafon/`Dinding_Visual` sudah ON sejak Tahap 1
    - Sinar masuk lewat bukaan jendela dan pintu teras, membentuk kolam cahaya di lantai ruang tamu dan ruang akhir (ruang akhir: kolam cahaya jatuh di area kardus, lihat task 7.4)
    - FALLBACK: 2–3 OmniLight hangat tanpa bayangan, energi rendah, di dekat kolam sinar sebagai _fake bounce_
    - Uji: screenshot ruang tamu dan ruang akhir di kedua preset; kolam cahaya dan bayangan terbaca, tanpa garis cahaya bocor di sambungan
    - _Requirements: 3.3_
  - [x] 3.9 God rays dan debu
    - File: `scripts/zone_3_house.gd`
    - HIGH: `FogVolume` di volume berkas jendela + `GPUParticles3D` dust motes. FALLBACK: mesh cone/billboard transparan emissive + partikel ringan atau off
    - Uji: screenshot ruang tamu di kedua preset
    - _Requirements: 3.3, 7.1_
  - [x] 3.10 ReflectionProbe per ruangan
    - File: `scripts/zone_3_house.gd`, fungsi baru `_place_reflection_probes()`
    - HIGH: satu probe per ruangan (`interior = true`, update ONCE). FALLBACK: satu probe atau off
    - Uji: screenshot dapur dan ruang akhir
    - _Requirements: 7.1_
  - [x] 3.11 Pola `LevelPropKit.load_or_fallback`
    - File: `scripts/level_prop_kit.gd`; `static func load_or_fallback(glb_path: String, fallback: Callable) -> Node3D` sesuai design; tidak pernah melempar dan selalu mengembalikan `Node3D`
    - Helper skala uniform (~3×, rentang 2.5–3.5×) diterapkan ke anak visual, bukan node ber-shape (jebakan Jolt)
    - Uji: import sehat
    - _Requirements: 3.2, 8.4_
  - [ ]\* 3.12 Property test: degradasi anggun saat aset hilang
    - **Property 6: Degradasi anggun saat aset hilang**
    - Skrip `d:\tmp\paws_tools\test_fallback.gd`: panggil `load_or_fallback` dengan path yang tidak ada dan path valid; hasil selalu `Node3D`, log tanpa `SCRIPT ERROR`
    - **Validates: Requirements 8.4**
  - [x] 3.13 Lampu gantung per ruangan
    - Unduh `Chandelier_03` atau `modern_ceiling_lamp_01` ke `assets/interior/models/<id>/` (`hanging_industrial_lamp` dicoret, aturan gaya §6 rencana)
    - File: `scripts/zone_3_house.gd`, fungsi baru `_place_ceiling_lights()` memakai `load_or_fallback` (fallback lampu prosedural), digantung dari plafon dengan cahaya hangat lembut; titik terendah lampu jauh di atas jalur kamera
    - CREDITS: entri model lampu
    - Uji: screenshot 10 titik (lampu tidak menghalangi pandangan)
    - _Requirements: 3.3, 8.3, 8.4_
  - [ ] 3.14 Ukur FPS kedua preset
    - Pakai harness perf di `d:\tmp\paws_tools\`: HIGH di NVIDIA 1920×1080 target 60+; FALLBACK 1280×720 target 60 rata-rata dan 1% low ≥ 30 (di Iris Xe bila tersedia; bila tidak, laporkan mesin yang dipakai)
    - Bila FALLBACK gagal, turunkan fitur FALLBACK saja; preset HIGH tidak diturunkan
    - _Requirements: 7.2, 7.4_
  - [ ]\* 3.15 Ulangi property test langit dan gameplay setelah bukaan jendela
    - **Property 1: Tidak ada langit terlihat di jalur pemain** dan **Property 2: Elemen gameplay tidak berubah**
    - Jalankan `sky_check.gd` dan diff `snapshot_zone3.gd`
    - **Validates: Requirements 4.1, 4.4, 5.1**

- [ ] 4. Checkpoint — Tahap 2 selesai
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 5. Tahap 3 — Furnitur [COLLIDER]
  - [ ] 5.1 Impor model furnitur ruang tamu dan kamar jebakan
    - Kandidat §6 rencana, dipilih dengan aturan gaya satu rumah (vintage/klasik hangat): sofa (`sofa_03`/`sofa_02`/`Sofa_01`), kursi (`modern_arm_chair_01`/`GreenChair_01`), meja, rak (`wooden_bookshelf_worn`/`Shelf_01`; `steel_frame_shelves_01` dicoret), TV stand, kasur (`old_bed_frame`), nakas (`ClassicNightstand_01`/`painted_wooden_nightstand`), bantal (`throw_pillows_01`)
    - Cek anggaran tri/tekstur (Notes) sebelum dipakai
    - Simpan di `assets/interior/models/<id>/`; cek ukuran dan orientasi dengan `d:\tmp\paws_tools\model_sizes.gd`/`inspect_glb.gd`
    - CREDITS: entri setiap model yang dipakai
    - Uji: import sehat
    - _Requirements: 3.2, 8.1, 8.2, 8.3_
  - [ ] 5.2 Ganti sofa dan kursi ruang tamu
    - File: `scripts/zone_3_house.gd` (dan `scripts/level_prop_kit.gd` bila perlu helper collider)
    - `load_or_fallback(glb, add_sofa)`; collider sofa mengikuti badan + dua lengan, bukan satu box penuh; posisi perabot tetap
    - Uji: screenshot ruang tamu + **Bot_Playtest**
    - _Requirements: 5.2, 5.3, 8.4_
  - [ ] 5.3 Ganti meja, TV stand, dan rak ruang tamu
    - File: `scripts/zone_3_house.gd`
    - Collider meja berkaki terbuka bila model berkaki; TV stand dan rak tetap rapat dinding (anti-cheat)
    - Uji: screenshot ruang tamu + **Bot_Playtest**
    - _Requirements: 5.2, 5.3, 8.4_
  - [ ] 5.4 Ganti kasur dan nakas kamar jebakan
    - File: `scripts/zone_3_house.gd`
    - Footprint collider mengikuti mesh baru; kain kasur/gorden memakai PBR (`fabric_pattern_05`/`fabric_pattern_07`, fallback `get_fabric_material`) dengan entri CREDITS
    - Uji: screenshot kamar jebakan + **Bot_Playtest**
    - _Requirements: 3.1, 5.2, 5.3, 8.3, 8.4_
  - [ ]\* 5.5 Property test gameplay dan fallback furnitur
    - **Property 2: Elemen gameplay tidak berubah** (diff `snapshot_zone3.gd`; perubahan collider hanya pada furnitur yang tercantum di §8 rencana)
    - **Property 6: Degradasi anggun saat aset hilang** (rename sementara `assets/interior/models/`, load Zone 3, tanpa error)
    - **Validates: Requirements 5.1, 5.2, 8.4**

- [ ] 6. Tahap 4 — Dapur [COLLIDER]
  - [ ] 6.1 Impor model dan material dapur
    - Model: `electric_stove`, `vintage_microwave`, `vintage_electric_kettle`, `brass_pan_01`, `brass_pot_01`, `wooden_bowl_01`, `wooden_cutting_board`, `pot_enamel_01`, `dining_chair_02`; material keramik `floor_tiles_06` (atau `interior_tiles`/`marble_01`)
    - Simpan di `assets/interior/models/<id>/` dan `assets/interior/materials/<id>/`
    - CREDITS: entri setiap asset yang dipakai
    - Uji: import sehat
    - _Requirements: 8.1, 8.2, 8.3_
  - [ ] 6.2 Lantai keramik PBR dapur
    - File: `scripts/zone_3_house.gd`; fallback shader `shaders/interior/ceramic_tile.gdshader`
    - Uji: screenshot dapur tengah
    - _Requirements: 3.1, 8.4_
  - [ ] 6.3 Konter + sink dan kulkas
    - File: `scripts/zone_3_house.gd`, `scripts/level_prop_kit.gd` (`add_kitchen_counter_with_sink`, `add_fridge` sebagai fallback atau diperjelas secara prosedural bila tidak ada model CC0 yang pas)
    - Tetap rapat dinding; footprint collider mengikuti mesh
    - Uji: screenshot dapur + **Bot_Playtest**
    - _Requirements: 5.2, 5.3, 8.4_
  - [ ] 6.4 Meja makan dan kursi
    - File: `scripts/zone_3_house.gd`; `load_or_fallback(..., add_dining_set)`; collider kaki terbuka bila model berkaki
    - Uji: screenshot dapur + **Bot_Playtest**
    - _Requirements: 5.2, 5.3, 8.4_
  - [ ] 6.5 Dekorasi peralatan dapur tanpa collider
    - File: `scripts/zone_3_house.gd`; kompor, microwave, ketel, panci, mangkuk, talenan di atas konter, skala ~3×, tanpa `CollisionShape3D`
    - Uji: screenshot dapur tengah dan ambang pintu dapur→koridor
    - _Requirements: 3.2, 8.4_
  - [ ]\* 6.6 Property test gameplay dapur
    - **Property 2: Elemen gameplay tidak berubah** (diff snapshot; collider baru hanya pada konter/kulkas/meja makan)
    - **Validates: Requirements 5.1, 5.2**

- [ ] 7. Tahap 5 — Ruang akhir [COLLIDER]
  - [ ] 7.1 Impor model dan material ruang akhir
    - Kandidat §6 rencana: meja kerja, rak, `desk_lamp_arm_01`; lantai aksen `herringbone_parquet`
    - CREDITS: entri setiap asset yang dipakai
    - Uji: import sehat
    - _Requirements: 8.1, 8.2, 8.3_
  - [ ] 7.2 Lantai parquet ruang akhir
    - File: `scripts/zone_3_house.gd`; fallback shader `wood_floor`
    - Uji: screenshot ruang akhir tengah
    - _Requirements: 3.1, 8.4_
  - [ ] 7.3 Ganti perabot ruang akhir
    - File: `scripts/zone_3_house.gd`; `load_or_fallback` dengan fungsi `add_*` yang ada; footprint collider mengikuti mesh, tetap rapat dinding
    - Uji: screenshot ruang akhir + **Bot_Playtest**
    - _Requirements: 5.2, 5.3, 8.4_
  - [ ] 7.4 Key light hangat ke area kardus
    - File: `scripts/zone_3_house.gd` (atau `scenes/zone_3_house.tscn`); satu-satunya key light: kolam sinar matahari dari jendela ruang akhir diperkuat satu `SpotLight3D` hangat lebar berarah ke FinishBox (−1.2, 0.03, −55.8); tidak menggeser node FinishBox
    - Jaga sightline dari ambang pintu koridor→ruang akhir ke kardus bebas perabot tinggi; ruang akhir sedikit lebih gelap dari kardus
    - Uji: screenshot ambang pintu ruang akhir, ruang akhir tengah, dan depan FinishBox; kardus menjadi titik paling terang dan paling menarik perhatian
    - _Requirements: 3.3, 6.3_
  - [ ]\* 7.5 Property test gameplay ruang akhir
    - **Property 2: Elemen gameplay tidak berubah**
    - **Validates: Requirements 5.1, 5.2**

- [ ] 8. Checkpoint — Tahap 3–5 (collider) selesai
  - Ensure all tests pass, ask the user if questions arise.
  - Jalankan ulang **Bot_Playtest** penuh dan screenshot 10 titik.

- [ ] 9. Tahap 6 — Kardus finish
  - [ ] 9.1 Impor material kardus
    - ambientCG `Paper005` ke `assets/interior/materials/Paper005/` (alternatif model Poly Haven `cardboard_box_01`)
    - CREDITS: entri asset
    - Uji: import sehat
    - _Requirements: 8.1, 8.2, 8.3_
  - [ ] 9.2 Perbarui `BoxVisual`
    - File: `scenes/finish_box.tscn` (anak `BoxVisual`: `WallNorth/South/West/East`, `Flap*`, `Floor`) dan `scripts/finish_box.gd` untuk memasang material PBR saat runtime dengan cek `ResourceLoader.exists`, fallback material kardus prosedural
    - Tambah label tulisan tangan + gambar jejak kaki (decal atau `Label3D`) di sisi kardus; flap tetap terbuka; di dalam: selimut/bantal lembut dan bola benang, semuanya mesh visual tanpa collider
    - Tidak mengubah transform/shape `FinishBox`, `TrollApproachZone`, `GoalTouchZone`, offset troll
    - Uji: screenshot depan FinishBox
    - _Requirements: 6.3, 8.4_
  - [ ] 9.3 Cahaya isi di dalam kardus
    - File: `scenes/finish_box.tscn`; satu OmniLight kecil hangat tanpa bayangan sebagai anak `BoxVisual` agar bagian dalam tidak hitam. Bukan spotlight kedua: key light tetap satu (task 7.4)
    - Selaraskan energi dengan key light task 7.4 agar tidak overexposed
    - Opsional: saat menang, key light menghangat pelan (visual saja, tanpa ubah logika menang)
    - Uji: screenshot depan FinishBox dan ruang akhir tengah
    - _Requirements: 3.3, 6.3_
  - [ ]\* 9.4 Property test kardus selaras FinishBox
    - **Property 5: Kardus finish selaras dengan FinishBox**
    - Diff `snapshot_zone3.gd` untuk `FinishBox`, `TrollApproachZone`, `GoalTouchZone`
    - **Validates: Requirements 6.3**

- [ ] 10. Tahap 7 — Visual office chair
  - [ ] 10.1 Roda caster berputar
    - File: `scenes/traps/office_chair_trap.tscn`, `scripts/traps/office_chair_trap.gd` (visual saja)
    - Buat helper bersama `scripts/traps/danger_look.gd` (`DangerLook`): material merah jenuh emissive, denyut telegraph yang makin cepat di dalam jendela waktu yang ada, pemutar cue audio telegraph/aktif (`AudioStreamPlayer3D`, SFX CC0 + entri CREDITS). Dipakai juga di task 11–13
    - Model kursi Blender custom (kaki bintang + 5 roda caster, mesh ber-bevel, material PBR ambientCG) sebagai anak visual (bukan node hitbox), fallback kursi prosedural yang ada; roda berputar sebanding kecepatan luncur; `DangerLook` pada bagian mematikan
    - Uji tambahan: screenshot berwarna dan grayscale; bahaya terbaca < 1 detik
    - Uji: harness trap, foto aksi + overlay hitbox `CylinderShape3D` (h 1.4, r 0.68) tidak berubah
    - _Requirements: 3.4, 6.1_
  - [ ] 10.2 Telegraph bergetar
    - File: `scripts/traps/office_chair_trap.gd`
    - Getaran visual di dalam jendela waktu tunggu yang sudah ada sebelum meluncur; tidak menambah delay atau menggeser awal luncur. Bila menambah SFX derit, pakai aset CC0 + entri CREDITS
    - Uji: harness trap, foto sebelum meluncur; waktu mulai luncur sama dengan baseline
    - _Requirements: 3.4, 6.1_
  - [ ]\* 10.3 Property test hitbox dan timing office chair
    - **Property 4: Hitbox dan timing trap invarian**
    - Diff snapshot: shape hitbox, `slide_speed`, `slide_distance`, `spin_speed`, `reset_delay` di kelima instance
    - **Validates: Requirements 6.1**

- [ ] 11. Tahap 8 — Spray bottle
  - [ ] 11.1 Model botol
    - Unduh `multi_cleaner_bottle` ke `assets/interior/models/multi_cleaner_bottle/`
    - File: `scenes/traps/spray_bottle_trap.tscn`, `scripts/traps/spray_bottle_trap.gd`; muat via `LevelPropKit.load_or_fallback` dengan botol prosedural saat ini sebagai fallback; `DangerLook` (task 10.1) pada nozzle
    - CREDITS: entri model
    - Uji: harness trap foto idle
    - _Requirements: 3.4, 6.1, 8.3, 8.4_
  - [ ] 11.2 Mist cone GPUParticles3D
    - File: `scenes/traps/spray_bottle_trap.tscn`, `scripts/traps/spray_bottle_trap.gd`
    - Ganti lempeng `MistCone` + CPUParticles dengan `GPUParticles3D` kerucut berbutir, sebaran visual di dalam batas `SprayArea`; fallback CPUParticles versi sekarang
    - Uji: harness trap, foto dari samping dan dari belakang kucing; butiran terbaca di kedua sudut
    - _Requirements: 6.1, 6.2_
  - [ ] 11.3 Decal basah di lantai
    - File: `scenes/traps/spray_bottle_trap.tscn`, `scripts/traps/spray_bottle_trap.gd`; `Decal` muncul saat semprot lalu memudar, tanpa collider
    - Uji: harness trap foto setelah semprot
    - _Requirements: 6.2_
  - [ ]\* 11.4 Property test hitbox dan timing spray bottle
    - **Property 4: Hitbox dan timing trap invarian**
    - Diff snapshot: `SprayArea` 7.6×1.4×2.1, `push_strength`, `spray_duration`, `cooldown_time` di kelima instance
    - **Validates: Requirements 6.1**

- [ ] 12. Tahap 9 — Roomba
  - [ ] 12.1 LED status dan sikat berputar
    - File: `scenes/traps/roomba_trap.tscn`, `scripts/traps/roomba_trap.gd` (visual saja)
    - Perjelas `_led_mat` (kontras status); tambah mesh sikat berputar di bawah; bodi Blender custom + material PBR ambientCG bila siap (fallback disc prosedural); `DangerLook` (task 10.1) pada bumper
    - Uji: harness trap foto idle dan aktif
    - _Requirements: 3.4, 6.1_
  - [ ] 12.2 Cone deteksi visual
    - File: `scripts/traps/roomba_trap.gd`; billboard/mesh transparan murni visual yang membaca radius dari shape `DetectZone` saat runtime (r 10.2), tidak di-hardcode
    - Bug Final_Roomba vs kucing di kardus tidak diperbaiki tanpa izin user
    - Uji: harness trap foto dari atas; cone selaras dengan overlay `DetectZone`
    - _Requirements: 3.4, 5.4, 6.1_
  - [ ]\* 12.3 Property test hitbox roomba
    - **Property 4: Hitbox dan timing trap invarian**
    - Diff snapshot: hitbox dan `DetectZone` keempat instance
    - **Validates: Requirements 6.1**

- [ ] 13. Tahap 10 — Toaster
  - [ ] 13.1 Glow elemen pemanas
    - File: `scenes/traps/toaster_trap.tscn`, `scripts/traps/toaster_trap.gd`; `DangerLook` (task 10.1) pada elemen pemanas, lebih terang saat telegraph; bodi Blender custom + material PBR ambientCG bila siap (fallback toaster prosedural)
    - Uji: harness trap foto idle dan telegraph
    - _Requirements: 3.4, 6.1_
  - [ ] 13.2 Roti meloncat dan bodi memantul
    - File: `scripts/traps/toaster_trap.gd`; roti "meloncat" sebagai anak visual terpisah dari proyektil roti `BoxMesh`; animasi di dalam jendela telegraph yang sudah ada
    - Uji: harness trap foto aksi; proyektil dan `TopHazardZone` tidak berubah
    - _Requirements: 3.4, 6.1_
  - [ ]\* 13.3 Property test hitbox dan timing toaster
    - **Property 4: Hitbox dan timing trap invarian**
    - Diff snapshot: roti `BoxMesh`, `toast_speed`, `fire_interval`, `toast_lifetime`, `TopHazardZone` kedua instance
    - **Validates: Requirements 6.1**

- [ ] 14. Final checkpoint — Semua tahap selesai
  - Ensure all tests pass, ask the user if questions arise.
  - Import sehat, **Bot_Playtest** penuh, screenshot 10 titik (nol langit), FPS kedua preset, setiap file di `assets/interior/` punya entri `CREDITS.md`, `git status` diperiksa tanpa commit.

## Notes

- Task bertanda `*` opsional (property test/diff tambahan). Bot_Playtest, screenshot verifikasi, dan ukur FPS tidak opsional karena diwajibkan rencana §8–§9.
- Nomor task berbeda dengan nomor tahap karena ada checkpoint; judul tiap task menyebut tahapnya.
- Material PBR §4.1 rencana tidak disebut eksplisit di tabel §9; plan ini menempatkannya di Tahap 2 (lantai kayu, dinding), Tahap 3 (kain), Tahap 4 (keramik), Tahap 5 (parquet), Tahap 6 (kardus).
- `add_trimmed_wall` juga dipakai Zone 1, jadi lapis visual dibuat lewat parameter opsional ber-default nonaktif.
- OmniLight interior baseline di y 8.5 berada di atas plafon 8 m; task 1.6 menurunkannya lewat `_tune_indoor_lights()`.
- Bug Final_Roomba dan pilihan tonemap tetap keputusan user (§11 rencana).
- Aturan bahasa bahaya (§4.3 rencana) berlaku untuk semua task material/dekorasi: dekorasi tanpa merah jenuh; dalam ±2 m dari lintasan trap tekstur lantai berkontras albedo rendah dan karpet berpola tidak diletakkan di bawah lintasan.
- Anggaran aset (§7 rencana): tekstur 2k (1k prop kecil), LOD otomatis aktif, hero ≤ ±60k tri, dekorasi ≤ ±15k tri; dicek di task 5.1.
- Graph di bawah berurutan karena hampir semua task menulis `scripts/zone_3_house.gd` dan semua uji menjalankan Godot pada folder `.godot` yang sama.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["1.3"] },
    { "id": 3, "tasks": ["1.4"] },
    { "id": 4, "tasks": ["1.5"] },
    { "id": 5, "tasks": ["1.6"] },
    { "id": 6, "tasks": ["1.7"] },
    { "id": 7, "tasks": ["1.8"] },
    { "id": 8, "tasks": ["1.9"] },
    { "id": 9, "tasks": ["2"] },
    { "id": 10, "tasks": ["3.1"] },
    { "id": 11, "tasks": ["3.2"] },
    { "id": 12, "tasks": ["3.3"] },
    { "id": 13, "tasks": ["3.4"] },
    { "id": 14, "tasks": ["3.5"] },
    { "id": 15, "tasks": ["3.6"] },
    { "id": 16, "tasks": ["3.7"] },
    { "id": 17, "tasks": ["3.8"] },
    { "id": 18, "tasks": ["3.9"] },
    { "id": 19, "tasks": ["3.10"] },
    { "id": 20, "tasks": ["3.11"] },
    { "id": 21, "tasks": ["3.12"] },
    { "id": 22, "tasks": ["3.13"] },
    { "id": 23, "tasks": ["3.14"] },
    { "id": 24, "tasks": ["3.15"] },
    { "id": 25, "tasks": ["4"] },
    { "id": 26, "tasks": ["5.1"] },
    { "id": 27, "tasks": ["5.2"] },
    { "id": 28, "tasks": ["5.3"] },
    { "id": 29, "tasks": ["5.4"] },
    { "id": 30, "tasks": ["5.5"] },
    { "id": 31, "tasks": ["6.1"] },
    { "id": 32, "tasks": ["6.2"] },
    { "id": 33, "tasks": ["6.3"] },
    { "id": 34, "tasks": ["6.4"] },
    { "id": 35, "tasks": ["6.5"] },
    { "id": 36, "tasks": ["6.6"] },
    { "id": 37, "tasks": ["7.1"] },
    { "id": 38, "tasks": ["7.2"] },
    { "id": 39, "tasks": ["7.3"] },
    { "id": 40, "tasks": ["7.4"] },
    { "id": 41, "tasks": ["7.5"] },
    { "id": 42, "tasks": ["8"] },
    { "id": 43, "tasks": ["9.1"] },
    { "id": 44, "tasks": ["9.2"] },
    { "id": 45, "tasks": ["9.3"] },
    { "id": 46, "tasks": ["9.4"] },
    { "id": 47, "tasks": ["10.1"] },
    { "id": 48, "tasks": ["10.2"] },
    { "id": 49, "tasks": ["10.3"] },
    { "id": 50, "tasks": ["11.1"] },
    { "id": 51, "tasks": ["11.2"] },
    { "id": 52, "tasks": ["11.3"] },
    { "id": 53, "tasks": ["11.4"] },
    { "id": 54, "tasks": ["12.1"] },
    { "id": 55, "tasks": ["12.2"] },
    { "id": 56, "tasks": ["12.3"] },
    { "id": 57, "tasks": ["13.1"] },
    { "id": 58, "tasks": ["13.2"] },
    { "id": 59, "tasks": ["13.3"] },
    { "id": 60, "tasks": ["14"] }
  ]
}
```
