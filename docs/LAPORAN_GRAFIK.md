# Laporan Akhir Fase Grafik — PAWS & TRAPS

Tanggal: 18 Desember 2026. Branch `mudin`. Semua perubahan fase ini sudah di-commit user dan ter-push dalam commit `7116d57` (commit dilakukan user, bukan agen). Detail teknis ada di `docs/HANDOFF_GRAFIK.md`.

Lembar bukti ada di `docs/laporan/` (JPG). Screenshot asli PNG dan log ada di `d:\tmp\paws_shots\` dan `d:\tmp\paws_tools\` (di luar repo).

## 1. Permintaan user dan statusnya

Catatan: handoff menyebut "7 poin permintaan user" tetapi tidak menuliskan daftarnya. Daftar di bawah disusun ulang dari aturan di §1 handoff dan permintaan di sesi kerja. Mohon dikoreksi bila daftar aslinya berbeda.

| #   | Permintaan                                                                                               | Status                                                                                                                            | Bukti                               |
| --- | -------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------- |
| 1   | Grafik lebih bagus, gameplay tidak diubah (trap, timing, hitbox, collision, checkpoint, kontrol, kamera) | Selesai. Script gameplay, collision, dan pivot tidak diubah. Perubahan `.tscn` hanya properti visual `TreeModel` di 2 trap pohon. | `git diff --stat`, `01_`–`04_*.jpg` |
| 2   | Aset KayKit Forest (utama) dan Quaternius Nature MegaKit (pendukung), tetap jalan tanpa file eksternal   | Selesai (commit `540bab1`). Fallback prosedural ada di `nature_kit.gd`.                                                           | `CREDITS.md`                        |
| 3   | Kucing hitam realistis berkalung merah dan lonceng emas, terbaca dari 4 arah                             | Selesai (tahap 2). Model ber-rig "Black Cat" (vinish.dev, CC BY 4.0).                                                             | `05_kucing_6_sudut.jpg`             |
| 4   | Jangan turunkan kualitas grafis                                                                          | Dipenuhi. SSAO, 4 shadow split, kepadatan rumput tetap. Tidak ada setelan kualitas yang diturunkan.                               | `world_look.gd`                     |
| 5   | Stabil di laptop Intel Iris Xe                                                                           | Dipenuhi dengan Vulkan. Playtest penuh 227 detik tanpa crash atau `DEVICE_REMOVED`.                                               | `07_playtest.jpg`, §3               |
| 6   | Visual pohon trap pas dengan hitbox                                                                      | Selesai (tahap 4). 6 trap difoto saat beraksi dari 2 sudut.                                                                       | `06_pohon_trap_hitbox.jpg`          |
| 7   | Credits lengkap, agen tidak commit                                                                       | Selesai. `CREDITS.md` dibuat. Tidak ada `git add`/commit/push.                                                                    | `CREDITS.md`, `git status`          |

## 2. Yang dikerjakan per tahap

1. **Verifikasi repo.** Import headless bersih, daftar file belum ter-commit diserahkan.
2. **Kucing.** Model realistis ber-rig dengan AnimationTree (idle/jalan/lari/lompat/duduk), kalung dan lonceng, shader bulu dan mata. Path pivot lama tetap dipakai `player_cat.gd`.
3. **Zona.** Air danau dan kolam ditulis ulang (teal gelap, riak halus, pantulan langit), tirai air mancur baru, lantai kayu, keramik dapur, dan karpet bertekstur di Zone 3, lampu interior dilembutkan.
4. **Pohon trap vs hitbox.** Lima trap sudah pas. Ground popup dan sky drop: hitbox selebar 1,25–1,35 m di level kucing, sedangkan batang hanya ~0,4 m, jadi kucing bisa mati "kena udara". Ditambah gumpalan semak dan batu di pangkal `TreeModel` (properti `extra_models`) sehingga area mematikan di tanah terlihat.
5. **Playtest dan performa.** Bot otomatis memainkan alur penuh (lihat §3 dan §4).
6. **CREDITS dan laporan ini.**

## 3. Performa (Intel Iris Xe, Vulkan, jendela 1280×720)

| Scene  | Diam, avg / 1% low | Saat main, avg / 1% low |
| ------ | ------------------ | ----------------------- |
| Menu   | 70 / 57 fps        | –                       |
| Zone 1 | 76 / 60 fps        | 59 / 33 fps             |
| Zone 2 | 58 / 50 fps        | 59 / 31 fps             |
| Zone 3 | 67 / 50 fps        | 60 / 33 fps             |

- Mematikan vsync tidak menaikkan FPS (menu 71, Zone 2 57), jadi game dibatasi GPU, bukan vsync.
- Zone 2 paling berat, 1% low saat main ~31 fps. Patah-patah kecil terasa saat trap atau respawn terjadi.
- Frame terburuk (395–912 ms) tidak bisa dipakai sebagai angka: frame itu berisi penyimpanan screenshot bot dan pergantian scene.

## 4. Daftar bug gameplay (dicatat, **tidak diperbaiki**)

1. **Kucing bisa mati setelah menang.** Setelah kartu "SELAMAT!" muncul, roomba (`Final_Roomba`) masih berjalan dan menabrak kucing yang duduk di kardus (~1 detik setelah menang). Akibatnya: counter Deaths naik (HUD 51, kartu tetap "Total Deaths: 50"), kucing di-respawn ke checkpoint/spawn, kartu kemenangan tetap tampil, dan kontrol tetap terkunci. Reproduksi: `d:\tmp\paws_tools\repro_win.gd` (terjadi 1 dari 1 percobaan, juga di playtest penuh). Bukti: `08_bug_mati_setelah_menang.jpg`. Penyebab yang paling mungkin: `hit_by_trap()` di `player_cat.gd` tidak mengecek status menang/`controls_locked`, dan roomba tidak berhenti saat menang.
2. **Error Jolt di console (136× per playtest).** `Failed to correctly scale body 'Hitbox' ... not supported by Jolt Physics`. Sumber: `sky_drop_tree_trap.gd` memberi efek squash `tree_carrier.scale = (1.2, 0.82, 1.2)` saat mendarat, dan `Hitbox` (CylinderShape) ikut terskala tidak seragam. Hitbox sedang mati saat itu, jadi tidak memengaruhi gameplay, tetapi console tidak bersih. Ada sejak commit awal `34a377f`. Usulan perbaikan satu baris: terapkan squash ke `TreeCarrier/TreeModel`, bukan ke `TreeCarrier`.
3. **Perlu keputusan desain: Continue setelah tamat.** Setelah menang lalu kembali ke menu, tombol Continue tetap aktif dan membawa pemain ke checkpoint terakhir Zone 3. Save tidak ditandai tamat.
4. **Catatan visual (di luar gameplay): semprotan botol di Zone 3** terlihat sebagai lempeng air transparan lebar dan datar (`07_playtest.jpg`, panel `zone_3_house_death_1`).

Hal yang dicek dan berfungsi:

- Tombol New Game dan Main Menu.
- 6 checkpoint di 3 zona.
- Exit Zone 1 → 2 → 3.
- FinishBox: troll 2 kali, lalu menang.
- Ke-50 respawn tepat di checkpoint/spawn (selisih 0,00 m).
- Bot tidak pernah macet, jadi tidak ditemukan lubang collision di rute.

## 5. Belum terverifikasi

- Playtest oleh manusia. Bot hanya maju lurus mengikuti rute A\* dan tidak menghindari trap, jadi tingkat kesulitan dan rasa kontrol belum dinilai. Pada segmen yang membuat bot mati 5 kali, bot dipindahkan ke tujuan segmen (10 kali total).
- Menu Checkpoints, Options/volume, pause (ESC), dan Play Again belum dites.
- FPS di layar penuh/1080p dan di laptop NVIDIA.
- Animasi kucing, gerak air, dan kemungkinan berkedip (aliasing) karpet/keramik saat kamera bergerak. Semua baru dilihat dari screenshot.
- Driver Vulkan belum dikunci di `project.godot` (menunggu keputusan user, lihat handoff §3).

## 6. File yang berubah (sudah masuk commit `7116d57`)

- Diubah:
  - `scripts/visual/cat_rig.gd`
  - `scripts/level_prop_kit.gd`
  - `scripts/zone_3_house.gd`
  - `scripts/visual/world_look.gd`
  - `shaders/realistic_water.gdshader`
  - `scenes/traps/ground_popup_tree_trap.tscn`
  - `scenes/traps/sky_drop_tree_trap.tscn`
- Baru:
  - `assets/characters/cat/`
  - `scripts/visual/cat_pose_modifier.gd`
  - `shaders/characters/cat_*_model*.gdshader`
  - `shaders/interior/` (3 shader)
  - `shaders/water_veil.gdshader`
  - `tools/cat/prepare_black_cat.py`
  - `CREDITS.md`
  - `docs/`
