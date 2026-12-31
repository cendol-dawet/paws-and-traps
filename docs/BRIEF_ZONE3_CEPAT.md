# Brief Eksekusi Cepat — Sisa Zone 3 (Tahap 3–4)

**Brief ini menggantikan sisa `.kiro/specs/zone-3-interior-upgrade/tasks.md` (task 5–14) dan §9 `docs/RENCANA_ZONE_3.md`.** Tahap 1 (plafon, dinding visual, header pintu) dan Tahap 2 (QualityPreset, PBR, jendela HDRI, sinar, lampu gantung) sudah selesai dan ter-commit. Agent tidak perlu membaca PROJECT_KNOWLEDGE, RENCANA, atau tasks.md secara penuh.

## Aturan tetap (wajib)

- Gameplay beku: jalur, 16 trap (posisi, hitbox, timing, `@export`), 2 checkpoint, FinishBox (+ `TrollApproachZone` r 3.5, `GoalTouchZone`), pivot kucing (`VisualRoot/BodyPivot/HeadPivot/TailPivot/Leg*`) tidak berubah. Collider furnitur **dipertahankan** (lihat pola di bawah).
- Vulkan; jangan ubah `project.godot`. FALLBACK tetap tanpa ReflectionProbe. Kualitas HIGH tidak diturunkan. SDFGI HIGH dibiarkan apa adanya sampai diuji di NVIDIA.
- Tiap aset eksternal: CC0, ada fallback prosedural, entri `CREDITS.md` (pola section "Aset interior Zone 3").
- Bug Final_Roomba (kucing tertabrak setelah menang) **tidak** diperbaiki tanpa izin user.
- Jangan `git add/commit/push`. File LF, UTF-8 tanpa BOM. Jangan tulis file lewat `Get-Content`/`WriteAllText` PowerShell (merusak karakter non-ASCII); pakai tool edit atau Python.
- Komentar kode Bahasa Indonesia, identifier Inggris.

## Aturan hemat

- Pekerjaan rutin memakai model Sonnet.
- Tanpa riset ulang aset: pakai pilihan di brief ini. Tanpa property test, tanpa audit panjang.
- Screenshot: **satu contact sheet** per tahap (before/after, FALLBACK). Maksimal **dua kali** putaran perbaikan visual, lalu laporkan apa adanya.
- Verifikasi hanya: import headless bersih, Zone 3 jalan tanpa `SCRIPT ERROR`/`SHADER ERROR`, dan snapshot gameplay bila collider disentuh.

## Keadaan kode saat ini (yang perlu diketahui)

- `scripts/zone_3_house.gd`: `_build_zone_3_dollhouse()` memanggil `LevelPropKit.add_*` per perabot (blok "--- 3. PERABOTAN"), lalu `_build_ceiling_and_highwalls`, `_build_windows`, `_build_crown_and_baseboard`, `_build_contact_shadows` (decal dari `_furniture`), `_place_ceiling_lights`, `_build_sun_beams`, `_place_reflection_probes` (HIGH saja). `_preset` = `QualityPreset.Preset`.
- `scripts/level_prop_kit.gd`: `load_or_fallback(path, Callable) -> Node3D` (tidak pernah error), `apply_visual_scale(node, f)` (dibatasi 2.5–3.5×, menolak node ber-CollisionShape3D), `get_interior_floor_material()`, `get_interior_wall_material(tint)`.
- `scripts/visual/world_look.gd`: indoor eksposur 2.0 (dua preset), ambient HIGH 0.45 / FALLBACK 0.7, matahari indoor ×1.9.
- Aset ada di `assets/interior/{materials,models,backdrop}/<id>/`. Setelan impor tekstur baru: jalankan `d:\tmp\paws_tools\fix_interior_imports.py` (VRAM + mipmap, normal map untuk `nor_gl`) lalu import ulang.
- Unduhan Poly Haven: `https://api.polyhaven.com/files/<id>` → `gltf."1k".gltf.url` + `include` (model), `<Map>."2k".jpg.url` (tekstur). Pivot model biasanya di dasar; ukuran asli meter → skala ~3×.

## Pola ganti visual tanpa menyentuh collider

1. Panggil `add_*` lama seperti sekarang (StaticBody + shape tetap identik).
2. Sembunyikan anak `MeshInstance3D` visual lamanya (`visible = false`), jangan hapus body/shape.
3. Tambahkan model lewat `load_or_fallback(path, Callable())` sebagai node **terpisah** (bukan anak body), skala seragam dengan `apply_visual_scale` agar footprint ≈ footprint collider, `rotation_degrees.y` sama.
4. Bila file tidak ada: jangan sembunyikan mesh lama (fallback = prosedural lama).
5. Snapshot gameplay harus identik dengan `d:\tmp\paws_tools\baseline_zone3.json` (89 CollisionShape3D).

## Tahap 3 — Furnitur utama + kardus finish (satu sesi)

Fokus objek besar yang paling terlihat dari kamera kucing; lewati dekorasi kecil.

| Ruang | Objek (posisi dari kode) | Aset (Poly Haven CC0) |
| --- | --- | --- |
| Ruang tamu | sofa (−5.55, −3.0, rot 90) | `sofa_03` |
| | coffee table (−1.2, −3.0) | `CoffeeTable_01` |
| | TV + stand (6.05, −2.5, rot −90) | `Television_01` di atas stand lama (stand tetap) |
| | rak (2.8, −11.75) | `wooden_bookshelf_worn` |
| Kamar jebakan | kasur (29.55, −19.7, rot −90), rak (24.0, −24.15) | `old_bed_frame`, `wooden_bookshelf_worn` |
| Dapur | meja makan + kursi (4.4, −33.2) | `dining_table` + `dining_chair_02` |
| | konter (1.6, −25.9, panjang 14.2), kulkas (10.6, −26.15) | konter/kulkas tetap prosedural; tambah dekorasi tanpa collider di atas konter: `electric_stove`, `vintage_microwave`, `vintage_electric_kettle`, `brass_pan_01` |
| Ruang akhir | kasur (−7.45, −54.5, rot 90), 2 nakas (−9.4, −50.6/−58.4) | `old_bed_frame`, `ClassicNightstand_01` |
| | 2 rak (±4.8, −62.55), TV (9.35, −54.5) | `wooden_bookshelf_worn`, `Television_01` |
| Kardus | `BoxVisual` di `scenes/finish_box.tscn` (FinishBox di −1.2, 0.03, −55.8) | tekstur ambientCG `Paper005` |

Kardus finish:
- Pasang material `Paper005` saat runtime di `scripts/finish_box.gd` dengan `ResourceLoader.exists`, fallback material lama. Tambah `Label3D` tulisan tangan + jejak kaki di sisi kardus, selimut/bola benang di dalam (mesh tanpa collider), satu OmniLight kecil hangat tanpa bayangan di dalam.
- Satu key light: `SpotLight3D` hangat lebar dari arah jendela ruang akhir ke kardus; kardus jadi titik paling terang. Jangan ubah transform/shape FinishBox, zona, atau `troll_offset`.

Aturan gaya: vintage/klasik hangat (kayu, kain, kuningan). Dekorasi tidak boleh merah jenuh (warna bahaya trap). Anggaran: tekstur 1k–2k, hero ≤ ±60k tri.

Selesai bila: import bersih, Zone 3 jalan, snapshot gameplay identik, satu contact sheet (spawn, ruang tamu, dapur, ruang akhir, depan kardus).

## Tahap 4 — Visual trap + FPS FALLBACK + karpet (satu sesi)

Helper bersama `scripts/traps/danger_look.gd` (`DangerLook`): material merah jenuh emissive untuk bagian berbahaya, denyut makin cepat selama jendela telegraph yang **sudah ada** (tidak menambah delay).

| Trap (jumlah) | Visual | Invarian (jangan berubah) |
| --- | --- | --- |
| office_chair (5) | 5 roda caster berputar sebanding kecepatan, getar sebelum meluncur | `CylinderShape3D` h 1.4 r 0.68; `slide_speed/slide_distance/spin_speed/reset_delay` |
| spray_bottle (5) | botol `multi_cleaner_bottle` (fallback botol lama); `GPUParticles3D` kabut kerucut berbutir di dalam batas `SprayArea` (fallback CPUParticles lama); `Decal` basah memudar | `SprayArea` 7.6×1.4×2.1; `push_strength/spray_duration/cooldown_time` |
| roomba (4) | LED status kontras, sikat bawah berputar, bumper `DangerLook`, cone deteksi transparan membaca radius `DetectZone` saat runtime | hitbox, `DetectZone` r 10.2 |
| toaster (2) | elemen pemanas glow merah, roti visual meloncat + bodi memantul saat telegraph | roti `BoxMesh`, `toast_speed/fire_interval/toast_lifetime`, `TopHazardZone` |

Bodi chair/roomba/toaster: perbaiki versi prosedural (bevel, material plastik/logam). Blender custom hanya bila cepat. Semua perubahan pada anak visual, bukan node hitbox. Hindari skala non-uniform pada node ber-shape (Jolt).

FPS FALLBACK (saat ini 59.3 rata-rata / 35.4 1% low; target ≥ 60 dan 1% low naik), hanya ubah cabang FALLBACK:
- partikel debu FALLBACK 40 → 0–16; `Bayangan_Kontak` FALLBACK digabung atau dikurangi ke perabot besar;
- fake bounce OmniLight 3 → 2 bila perlu; `visibility_range_end` untuk detail kecil (outlet, debu).

Karpet nyaris putih (ruang akhir dan ruang tamu): turunkan warna krem `add_patterned_rug` **di panggilan Zone 3 saja** (mis. 0.94,0.88,0.76 → ±0.80,0.74,0.64); jangan turunkan eksposur. Luminans kucing di spawn tetap ±15% dari akhir Zone 2 (grey card: `cat_lum.py`, saat ini 0.124 vs 0.143).

Selesai bila: import bersih, Zone 3 jalan, snapshot gameplay identik (hitbox trap termasuk), FPS FALLBACK diukur sekali, satu contact sheet (tiap trap idle/aktif + karpet).

## Alat (di luar repo, `d:\tmp\paws_tools\`)

- Godot: `d:\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe`; Python: `C:\laragon\bin\python\python-3.10\python.exe`.
- Selalu lewat `job.ps1 -job <nama> [-quality high|fallback] -maxwait <s>` (Godot dengan timeout, tidak menggantung shell):
  - `import` (import headless), `snap` (→ `after2_zone3.json`, bandingkan dengan `baseline_zone3.json`), `fps` (→ `fps_t2_<q>.log`, baris `zone3fps:`), atau nama shot list `<nama>.json` (harness `capture.gd`).
- Shot list: JSON array `{"scene":"res://scenes/zone_3_house.tscn","fresh":true,"player_pos":[x,y,z],"yaw":0,"pitch":-16,"wait":40,"out":"d:/tmp/paws_shots/...png"}`; opsi `cam_pos`/`cam_look`/`fov`, `sky_check`, `player_set`.
- `grid.py <out.jpg> <kolom> <png...>` untuk contact sheet; `cat_lum.py <folder>` untuk grey card (shot dari `gen_t2_shots.py`).
- Harness trap: `trap_test.gd` + `run_trap.ps1` (foto aksi + overlay hitbox) bila perlu memeriksa trap terisolasi.

## Laporan akhir tiap tahap (singkat)

Perubahan, file berubah, hasil verifikasi + path contact sheet, sisa masalah, keputusan yang dibutuhkan, saran pesan commit (`feat(zone3): ...`).
