# Handoff Fase Grafik — PAWS & TRAPS

## 1. Tujuan & aturan utama

- Godot 4.8, Forward+, Jolt. Fase ini hanya **grafik dan presentasi**. Gameplay dibekukan: jangan ubah trap, timing, kecepatan, trigger, hitbox, collision, checkpoint, save, kontrol, atau kamera gameplay. Kalau visual tidak pas dengan collision, sesuaikan **visualnya**.
- Asset: KayKit Forest (utama, CC0) dan Quaternius Stylized Nature MegaKit (pendukung, CC0). Game tetap harus jalan tanpa file eksternal, karena ada fallback prosedural di `nature_kit.gd`.
- Kucing hitam memakai model ber-rig "Black Cat" (vinish.dev, **CC BY 4.0, wajib dicantumkan di CREDITS**). Rig prosedural lama tetap ada sebagai fallback. Harus terbaca sebagai kucing dari 4 arah, dengan kalung merah dan lonceng emas.
- **Commit hanya dilakukan user.** Agen tidak boleh `git add`, commit, atau push.
- **Jangan menurunkan kualitas grafis** (permintaan user).

## 2. Sudah ter-commit

- Branch `mudin`, tiga commit dari user. Dua commit pertama diverifikasi tahap 1, commit ketiga adalah HEAD saat cleanup ini dikerjakan:
  - `540bab1`: aset KayKit/Quaternius + tekstur, `nature_kit.gd`, `nature_scatter.gd`, `trap_tree_visual.gd`, `world_look.gd`, shader `nature/*` dan `sky_afternoon`, 6 scene pohon trap, `level_prop_kit.gd`, zone 1/2/3, `tools/texture_gen/`. 183 file.
  - `534fbd0` (commit kedua, bukan lagi HEAD): kucing prosedural (`cat_rig.gd`, `cat_mesh_builder.gd`, 3 shader kucing), `foliage_card.gdshader`, `player_cat.tscn` disederhanakan, tuning air, `nature_kit.gd`, `world_look.gd`, dan **penghapusan section `[rendering]` dari `project.godot`** (lihat §3).
  - `7116d57` (HEAD, sama dengan `origin/mudin`, sudah ter-push): hasil tahap 2 sampai 6. Isinya model kucing "Black Cat" (`assets/characters/cat/`, `cat_pose_modifier.gd`, perubahan `cat_rig.gd`, shader `cat_*_model*`, `tools/cat/prepare_black_cat.py`), shader interior (`shaders/interior/`) dan air (`realistic_water.gdshader`, `water_veil.gdshader`) beserta perubahan `level_prop_kit.gd`, `zone_3_house.gd`, `world_look.gd`, dekorasi visual dua pohon trap (`ground_popup_tree_trap.tscn`, `sky_drop_tree_trap.tscn`), `CREDITS.md`, `docs/HANDOFF_GRAFIK.md`, `docs/LAPORAN_GRAFIK.md`, dan 8 lembar bukti `docs/laporan/*.jpg`.
- `main` = `b25bcef` (versi asli).

## 3. Status working tree (diverifikasi tahap 1)

Semua perubahan kode di bawah **sudah ter-commit** (`540bab1`, `534fbd0`, dan sesudahnya `7116d57`). Saat tahap 1, `git status` hanya menampilkan `docs/` (folder ini) sebagai untracked. Status sesudah `7116d57` ada di paragraf "Sudah ter-commit di `7116d57`" di bawah. Tidak ada `savegame.cfg`. `SH_CARD` dipakai di `nature_kit.gd` baris 16 dan 98, dan `foliage_card.gdshader` ada.

- **Perhatian: `project.godot` tidak lagi memuat setelan driver.** Handoff lama menulis `driver.windows="vulkan"` + `fallback_to_d3d12=true`, tetapi `534fbd0` menghapus seluruh section `[rendering]` (pesan commit: "Remove Windows-specific graphics driver configuration"). Versi `b25bcef` punya `driver.windows="d3d12"`. Saat dijalankan di laptop user, Godot 4.8 memilih Vulkan sendiri (`Vulkan 1.3.280 - Forward+ - Intel(R) Iris(R) Xe Graphics`). Vulkan aktif secara default, tetapi tidak dikunci di project. Mengunci `rendering_device/driver.windows="vulkan"` menunggu keputusan user.
- Daftar di bawah adalah catatan lama. Kodenya sudah ter-commit, hanya hasil visualnya yang belum dilihat.
- `shaders/nature/foliage_card.gdshader` dibuat ulang. Di `scripts/visual/nature_kit.gd`, `card_material` kembali memakai shader (`SH_CARD`).
- Flag debug `PAWS_DBG_*` sudah dihapus dari `world_look.gd`, dan `_card_shader_material_unused` sudah terhapus. **Terverifikasi dengan grep (tahap 1).**
- Kepadatan rumput penuh: Zone 2 0.34/0.12, menu 0.42/0.2, mesh rumput 9/13 helai × 4 segmen.
- `shaders/realistic_water.gdshader`: air lebih gelap, buih tepi tipis, specular lebih rendah. **Hasilnya belum dilihat.**
- `level_prop_kit.gd`: `get_path_stone_material()` membuat batu pijakan lebih terang. **Hasilnya belum dilihat.**
- **Kucing:** `scenes/player_cat.tscn` (mesh lama dihapus, pivot dan transform tetap), `scripts/visual/cat_rig.gd`, `cat_mesh_builder.gd`, serta `shaders/characters/cat_fur.gdshader`, `cat_fur_shell.gdshader`, `cat_eye.gdshader`.

**Sudah ter-commit di `7116d57`** (sebelumnya dicatat sebagai belum ter-commit setelah tahap 6, diverifikasi `git status` dan `git diff --numstat`). Daftar per tahap di bawah semuanya masuk commit itu. Satu-satunya perubahan sesudahnya adalah cleanup dokumentasi dan file sampah (status docs, `docs/.gdignore`, aturan `__pycache__/` dan `*.pyc` di `.gitignore`, penghapusan `tools/texture_gen/__pycache__/gltf_to_glb.cpython-310.pyc`), yang belum di-commit sampai user melakukannya.

- Diubah (tahap 2): `scripts/visual/cat_rig.gd` (+298/−6).
- Diubah (tahap 3): `scripts/level_prop_kit.gd` (+45/−5), `scripts/zone_3_house.gd` (+16/−3), `scripts/visual/world_look.gd` (+2/−2, hanya `get_indoor_environment`), `shaders/realistic_water.gdshader` (+62/−33).
- `player_cat.gd`, `main_menu.gd`, semua script trap, collision, dan pivot tidak berubah. `.tscn` yang berubah hanya 2 scene trap pohon di tahap 4 (properti visual `TreeModel`).
- Baru (tahap 2): `assets/characters/cat/` (`black_cat.glb` + 5 tekstur `.jpg` hasil ekstrak import, beserta `.import`), `scripts/visual/cat_pose_modifier.gd`, `shaders/characters/cat_fur_model.gdshader`, `cat_fur_model_shell.gdshader`, `cat_eye_model.gdshader`, `tools/cat/prepare_black_cat.py`.
- Baru (tahap 3): `shaders/interior/wood_floor.gdshader`, `ceramic_tile.gdshader`, `rug_fabric.gdshader`, `shaders/water_veil.gdshader` (beserta `.uid`).
- Diubah (tahap 4): `scenes/traps/ground_popup_tree_trap.tscn` dan `sky_drop_tree_trap.tscn` (+3 baris masing-masing, hanya `extra_models`/`extra_offsets`/`extra_scales` di node `TreeModel`).
- Baru (tahap 6): `CREDITS.md`, `docs/LAPORAN_GRAFIK.md`, `docs/laporan/*.jpg` (8 lembar bukti, total ~2 MB).
- `savegame.cfg` dikembalikan ke isi sebelum tahap 5 (cadangan di `d:\tmp\paws_backup\savegame.cfg.bak`). Isinya tetap data uji dan belum dihapus.
- `user://savegame.cfg` (`%APPDATA%\Godot\app_userdata\THU - Troll Cat Adventure\`) ditulis ulang oleh run capture (counter Deaths: 22). File ini tidak ada di repo dan belum dihapus.

## 4. Keputusan desain

- **Driver Vulkan.** D3D12 di Intel Iris Xe (laptop user) memicu `DEVICE_REMOVED` atau hang secara acak dengan beban grafis baru. Pemicunya shader foliage ber-alpha dan rumput. Di Vulkan, semua run stabil (3/3 stress run dengan 8 scene switch, plus run penuh 13 shot), dan VRAM ~190 MB vs 433 MB di D3D12. Laptop NVIDIA teman user menjalankan versi baru dengan normal.
- **Lighting** (`world_look.gd`): satu Environment untuk semua zona. Sky shader sore (`sky_afternoon.gdshader`), Filmic exposure 1.04, SSAO, glow softlight, fog tipis, matahari (-34°, 62°), 4 shadow split, jarak 60. Zone 3 memakai `apply_indoor`.
- **Material.** `kaykit_nature.gdshader` membaca kelas dari pita UV atlas KayKit (daun/kayu/batu), triplanar di object-space, angin kecil, dan variasi rona. Tanah memakai `ground_terrain`. Aspal, paving, dan batu memakai `world_surface` (triplanar dunia + anti-tiling). Pagar semak memakai `hedge.gdshader` (box dibulatkan di vertex, collider tetap).
- **Tekstur.** `tools/texture_gen/generate_textures.py` membuat tekstur seamless. Kulit kayu memakai tekstur Quaternius. `fix_import_settings.py` mengatur VRAM compression. `gltf_to_glb.py` membuat GLB tanpa tekstur bawaan. Folder `tools/` punya `.gdignore`.
- **Model dipakai.** KayKit (19): Tree_1_A/B/C, Tree_4_A/B, Tree_Bare_1_B (batang pohon apel), Bush_1_B/C/D/E/F, Bush_3_A/B, Rock_2_B/C, Rock_3_A/E, Grass_1_C, Grass_2_B. Quaternius (22): Flower_3_Group/Single, Flower_4_Group/Single, Bush_Common_Flowers, Fern_1, Plant_1, Plant_7, Clover_1, Grass_Wispy_Short, Mushroom_Common, Rock_Medium_1/2, Pebble_Round_1/2/3, RockPath_Round_Small_1/2/3, RockPath_Round_Wide, CommonTree_1/3. Ditambah 6 tekstur di `assets/nature/quaternius/textures/`.
- **Pohon trap.** Node `TreeModel` (`trap_tree_visual.gd`) dipasang di bawah pivot atau carrier lama. Hitbox dan script trap tidak diubah. Pohon dekorasi memakai model yang sama, supaya pohon jebakan tidak bisa dibedakan.
- **Scatter** (`nature_scatter.gd`): grid 0,25 m, area trap, checkpoint, dan jalur dikosongkan, flood-fill dari spawn, MultiMesh per chunk dengan visibility range, tanpa collision. Waktu build sekitar 0,4–0,6 detik per zona.
- **Kucing (tahap 2).** Model bola-bola prosedural diganti model realistis ber-rig.
  - Sumber: "Black Cat" oleh vinish.dev, https://vinish.dev/free-3d-models/cats (file `https://vinish-models.pages.dev/cats/black-cat.glb`), lisensi **CC BY 4.0**, diunduh 17 Des 2026. Asli ada di `d:\tmp\paws_assets\vinish\black-cat.glb`. Ditolak: Quaternius, Vuena, Fab "Cute Pets" (gaya mainan, tidak realistis).
  - Kalung merah dibuat di Blender oleh `tools/cat/prepare_black_cat.py` (cincin hasil raycast ke leher, skin weight disalin dari badan, Icosphere sisa dihapus). Build ulang: `blender -b --factory-startup --python tools\cat\prepare_black_cat.py -- d:\tmp\paws_assets\vinish\black-cat.glb <repo>\assets\characters\cat\black_cat.glb`, lalu `godot --headless --import`.
  - `cat_rig.gd`: kalau `CAT_MODEL` ada, `_build_model()` dipakai; kalau tidak, `_build()` prosedural lama (fallback sudah dites). Skala `MODEL_SCALE` 1.35, diputar PI di Y (model menghadap +Z, game −Z). Menu memperbesar 1.6× (`MENU_SCALE`).
  - Animasi: AnimationTree, BlendSpace1D kecepatan (Idle 0, Walk 0.7, Trot 2.0, Run 4.0), TimeScale 1.0→1.75 antara 2 dan 5.4 m/s, Blend2 "air" dengan pose "Leap" (frame Run t=0.19 s), Blend2 "sit" (klip Sit) untuk menu dan saat kontrol dikunci (menang).
  - `cat_pose_modifier.gd` (SkeletonModifier3D) membaca rotasi `HeadPivot`/`TailPivot` yang masih ditulis `player_cat.gd` dan `main_menu.gd`, lalu menerapkannya ke tulang Neck1, Head, Tail1–4, Ear_L/R. Path pivot tidak berubah.
  - Lonceng emas dipasang lewat BoneAttachment3D di tulang `Neck1`.
  - Shader: `cat_fur_model` (charcoal dingin, warm tint 0.2, sheen) + shell pass, `cat_eye_model` (iris emas, pupil hitam vertikal; menggantikan clearcoat yang membuat pupil abu-abu). Hidung matte-lembap, kalung kain merah (roughness 0.72).
- **Zona (tahap 3).** Hanya file visual. Tidak ada `.tscn` atau collision yang diubah.
  - Air (`realistic_water.gdshader`, ditulis ulang): semua pola di world-space karena UV permukaan atas BoxMesh/CylinderMesh tidak 0..1. Ada 4 gelombang arah + noise, fresnel ke warna langit, teal gelap (`deep_color` 0.030/0.150/0.165, `shallow_color` 0.075/0.290/0.270), `ripple_strength` 0.035 (0.32 terlalu kasar). Sisi box dibuat lebih terang dan semi-transparan (faktor `top`) agar tidak muncul garis gelap di antara batu tepi. Dasar kolam diganti lumpur berlumut (0.23, 0.21, 0.13).
  - Tirai air air mancur: `water_veil.gdshader` baru (u/v dari posisi vertex lokal karena UV CylinderMesh berbagi atlas dengan tutupnya, noise periodik tanpa seam), menggantikan material translusen polos.
  - Interior Zone 3: shader prosedural world-space `wood_floor` (papan 0.46 × 3.4 m, serat, sambungan), `ceramic_tile` (nat = warna digelapkan 0.38), dan `rug_fabric` (anyaman, bulu, RIM, tepi tenun ganda + motif belah ketupat dari uniform `rug_half`). Getter di `level_prop_kit.gd`: `get_wood_floor_material`, `get_tile_material`, `get_rug_material(color, size)`, semuanya lewat cache `_shader_mat`.
  - Lighting Zone 3: `_tune_indoor_lights()` di `zone_3_house.gd` mengatur OmniLight `$IndoorLights` (energy 1.35, attenuation 1.6, specular 0.25) lewat script, bukan `.tscn`. `get_indoor_environment` (hanya dipakai Zone 3): ambient 0.62→0.48, exposure 1.08→1.02.

## 5. Error / belum terverifikasi

- Masalah kucing prosedural lama (bulu beludru, badan tabung, kalung melayang) **tidak berlaku lagi** karena model diganti di tahap 2.
- Kucing model baru, belum terverifikasi:
  - Hanya dilihat lewat screenshot statis. Rasa animasi saat dimainkan real-time (sinkron langkah dengan lari 5.4 m/s, transisi lompat/mendarat, kaki meluncur) **belum dinilai**.
  - Pose kena trap (`11_hit`) dan duduk menang (`09_sit_win`) terbaca, tapi baru dilihat satu frame.
  - FPS setelah model + shell fur belum diukur (masuk tahap 5).
  - Di menu, kucing terpotong sedikit di tepi bawah frame (posisi menu tidak diubah).
- Alur penuh sudah dimainkan oleh bot (tahap 5), belum oleh manusia. Menu Checkpoints, Options, pause (ESC), dan Play Again belum dites.
- Bug gameplay (tidak diperbaiki, lihat `docs/LAPORAN_GRAFIK.md` §4): kucing bisa mati setelah menang. Ada error Jolt non-uniform scale dari squash sky drop. Continue tetap aktif setelah tamat. Visual semprotan botol Zone 3 terlihat seperti lempeng datar.
- Zona setelah tahap 3, belum terverifikasi:
  - Air dan tirai air mancur hanya dilihat di screenshot statis. Gerak gelombang dan aliran tirai secara real-time **belum dinilai**.
  - FPS setelah shader interior dan air baru belum diukur (masuk tahap 5). Saat capture, Zone 3 tercatat 48–60 fps (frame pertama 21), tapi itu bukan pengukuran.
  - Shot `07_zone3_spawn` "sebelum" (`zones_now`) memakai checkpoint lama, sehingga sudutnya berbeda dari shot "sesudah" (spawn segar).
  - Motif karpet dan nat keramik bisa berkedip (aliasing) saat kamera bergerak. Belum dicek real-time.
- FPS di Vulkan Iris Xe, 1280×720 (tahap 5), diam/saat main: menu 70, Zone 1 76/59, Zone 2 58/59 (1% low 31), Zone 3 67/60. Game dibatasi GPU (vsync off tidak menaikkan FPS). Layar penuh/1080p belum diukur.
- D3D12 di Intel tetap tidak stabil. Ini diterima karena default sekarang Vulkan.

## 6. Belum disentuh

- (`CREDITS.md`, laporan akhir, dan screenshot "sesudah" sudah dibuat di tahap 6.)
- Perabot Zone 3, rumah, mobil, prop trap dapur (memang di luar fase ini).

## 7. Tahap berikutnya (satu tahap per sesi)

1. **SELESAI (tahap 1)**: `godot --headless --import` bersih (exit 0, tanpa SCRIPT/SHADER ERROR). Run biasa `--quit-after 300` juga bersih (Vulkan, Iris Xe, exit 0). Tahap berikutnya adalah tahap 2. **Verifikasi repo** (Sonnet). Jalankan `git status`, `git show --stat 540bab1`, grep `PAWS_DBG` dan `_card_shader_material_unused`, lalu `godot --headless --import`. Selesai bila tidak ada SCRIPT ERROR atau SHADER ERROR, dan daftar file belum ter-commit sudah diserahkan ke user.
2. **SELESAI (tahap 2)**: model realistis ber-rig + kalung + lonceng (lihat §4). Bukti: `d:\tmp\paws_shots\cat_final\` (11 shot), sheet `cat_final_required.png` (depan, samping, belakang, close-up wajah, close-up badan, gameplay) dan `cat_final_extra.png` (3/4, lompat, duduk menang, menu, kena trap). Log capture `d:\tmp\paws_tools\cat_final.log` dan `.log.err` tanpa ERROR/WARN. Fallback prosedural: `d:\tmp\paws_shots\cat_fallback\`. Tahap berikutnya adalah tahap 3. **Finalisasi kucing** (Opus). File: `cat_rig.gd`, `cat_mesh_builder.gd`, `shaders/characters/`. Selesai bila 6 screenshot (depan, samping, belakang, kamera gameplay, close-up wajah, close-up badan) jelas menunjukkan kucing hitam berkalung lonceng, bulu bertekstur tapi tidak terlalu gelap, dan kalung menempel di leher.
3. **SELESAI (tahap 3)**: air, tirai air mancur, lantai kayu, keramik, karpet, dan lampu Zone 3 (lihat §4). Bukti: `d:\tmp\paws_shots\zones_final\` (10 shot: menu, Zone 1 spawn/tikungan, Zone 2 spawn/air mancur/danau, Zone 3 spawn/ruang tamu/dapur/kamar akhir) dan `zones_rug\` (Zone 3 setelah tepi karpet). Sheet sebelum/sesudah: `zones_compare_1.png` (01–03), `zones_compare_2.png` (04–06), `zones_compare_3.png` (Zone 3, "sebelum" = `zones_now\`), `zones_compare_rug.png`. Log `zones_final.log` dan `zones_rug.log` tanpa ERROR/WARN/SHADER ERROR. Rencana awal: **Review visual zona** (Opus). File: `level_prop_kit.gd`, `zone_*.gd`, `realistic_water.gdshader`. Selesai bila screenshot menu, Zone 1, Zone 2, dan Zone 3 lebih baik dari folder `before`, jalur terbaca, dan air tidak pucat.
4. **SELESAI (tahap 4)**: 6 pohon trap difoto saat beraksi (10 momen, sudut A dan B, versi bersih dan overlay hitbox) di arena uji dengan kucing dummy, sehingga kode trap asli yang berjalan. Falling, wall shoot, moving, dan apple sudah pas. Ground popup dan sky drop diberi `extra_models` (3 semak + 2 batu + 1 semak kecil) di pangkal `TreeModel`, karena hitbox radius 1,25/1,35 m jauh lebih lebar dari batang ~0,4 m di level kucing. Bukti: `d:\tmp\paws_shots\traps_final\` (40 PNG), sheet `traps_final_hitbox.png`, angka AABB `traps\report.json`. Alat: `d:\tmp\paws_tools\trap_test.gd` + `run_trap.ps1`. Rencana awal: **Pohon trap vs hitbox** (Sonnet). File: `scenes/traps/*tree*.tscn`, hanya properti `TreeModel`. Selesai bila 6 trap sudah difoto saat beraksi dari 2 sudut dan visualnya pas dengan hitbox.
5. **SELESAI (tahap 5), console belum bersih**: bot `d:\tmp\paws_tools\playtest.gd` memainkan menu → New Game → Zone 1 → 2 → 3 → menang → Main Menu (227 s, 51 mati, 10 teleport bantuan, 0 macet). FPS dan daftar bug ada di `docs/LAPORAN_GRAFIK.md` §3–§4. Console berisi 136× error Jolt dari squash `sky_drop_tree_trap.gd` (kode gameplay, sudah ada sejak commit awal), jadi dicatat dan tidak diperbaiki. Bug utama: kucing bisa mati setelah menang (repro `repro_win.gd`). Log: `playtest.log`, `repro_win.log`. Bukti: `d:\tmp\paws_shots\playtest\`, `repro_win\`. Rencana awal: **Playtest dan performa** (Sonnet). Mainkan alur normal, ukur FPS tiap zona, dan catat bug gameplay tanpa memperbaikinya. Selesai bila console bersih dan catatan lengkap.
6. **SELESAI (tahap 6)**: `CREDITS.md` (Black Cat CC BY 4.0, KayKit dan Quaternius CC0, URL, tanggal, daftar model) dan `docs/LAPORAN_GRAFIK.md` (lembar bukti JPG di `docs/laporan/`). Daftar "7 poin" tidak tertulis di handoff, jadi di laporan disusun ulang dan perlu dikonfirmasi user. Rencana awal: **CREDITS.md dan laporan akhir** (Sonnet). Selesai bila CREDITS memuat kedua pack (pembuat, CC0, URL, tanggal unduh 17 Des 2026, daftar model di §4), dan laporan memuat 7 poin permintaan user.

## 8. Urutan, peringatan & lokasi alat

Urutan: 1 → 2 → 3 → 4 → 5 → 6.

**Peringatan**

- **Jangan** kembalikan driver ke D3D12, dan jangan turunkan SSAO, shadow 4 split, atau kepadatan rumput.
- **Jangan** ubah collision, hitbox, pivot trap, atau path pivot kucing (`BodyPivot`, `HeadPivot`, `TailPivot`, `Leg*`). `player_cat.gd` dan `main_menu.gd` bergantung pada path itu.
- **Jangan** commit. Commit dilakukan user.
- Hindari `inverse()` di shader.
- Jalankan Godot selalu dengan timeout, karena prosesnya dulu sering hang.
- Hapus `savegame.cfg` hasil tes kalau ada (sebelum sesi ini file itu tidak ada).

**Lokasi alat** (semua di luar repo)

- Godot console: `d:\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe`
- Python (dengan numpy, opencv, Pillow): `C:\laragon\bin\python\python-3.10\python.exe`
- Blender: `d:\blender\blender-5.1\blender.exe`
- Asset asli hasil ekstrak (sumber untuk membuat GLB baru): `d:\tmp\paws_assets\kaykit\` dan `d:\tmp\paws_assets\quaternius\`
- Harness screenshot: `d:\tmp\paws_tools\capture.gd`, `run_capture.ps1` (pakai `-json`, `-log`, `-timeout`), `sheet.py`, shot list `shots_before.json`, `cat.json`, `cat_final.json` (11 shot kucing model), `zones_final.json` (10 shot zona), dan `zones_rug.json` (Zone 3). Key `"fresh": true` di shot list membuat scene mulai tanpa checkpoint. Sheet sebelum/sesudah dibuat dengan `compare.py` dan `compare3.py`.
- Asset kucing asli: `d:\tmp\paws_assets\vinish\black-cat.glb`
- Screenshot "before": `d:\tmp\paws_shots\before\` (01–06) dan `d:\tmp\paws_shots\zones_now\` (kondisi sebelum tahap 3, satu-satunya "before" untuk Zone 3)
