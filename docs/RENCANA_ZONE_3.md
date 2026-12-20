# Rencana Peningkatan Visual Zone 3 — Interior Rumah Raksasa

Dokumen ini adalah rencana kerja untuk mengubah Zone 3 dari "rumah boneka tanpa atap" menjadi interior rumah raksasa yang terasa nyata, hangat, dan menyatu dengan sore keemasan Zone 2. Hanya rencana — belum ada file game yang diubah. Aturan di `docs/PROJECT_KNOWLEDGE.md` berlaku penuh (gameplay beku, Vulkan, commit hanya oleh user, wajib ada fallback prosedural).

Ringkasnya: tutup langit dengan plafon tinggi, jual skala raksasa lewat cahaya dan detail arsitektur, ganti perabot kotak dengan model CC0 berkualitas, dan buat keempat trap "terbaca" tanpa menyentuh gameplay. Semua dikerjakan bertahap, tiap tahap bisa dites sendiri.

---

## 1. Konsep final: "Si kucing kecil di rumah raksasa, saat sore"

Kucing hitam masuk lewat pintu teras dari Zone 2 (sore keemasan) ke dalam rumah manusia yang, dari sudut pandangnya, berukuran raksasa. Ia menyusuri:

**Ruang tamu → lorong → dapur → ruang akhir (kamar/ruang kerja)** tempat kardus finish menunggu, disorot cahaya hangat sebagai "hadiah pulang".

Perasaan yang dikejar: langit-langit menjulang ~8 m, perabot menjulang di atas kepala, berkas matahari sore miring menembus jendela besar penuh debu melayang (dust motes), bayangan panjang furnitur, dan kontras cahaya hangat (matahari + lampu rumah) lawan bayangan sejuk. Skala raksasa dijual lewat detail "sepele manusia" yang jadi besar bagi kucing: skirting board / baseboard, crown molding, outlet listrik di dinding, serat karpet, kaki furnitur setinggi kucing.

**Keputusan menantang konsep awal.** Ide "rumah boneka" ditinggalkan: dinding setinggi 3.2 m dan langit terlihat membuat ruangan terasa seperti set terbuka, bukan interior. Perbaikan terbesar dan termurah bukan menambah perabot, melainkan **menutup langit dan menegakkan skala vertikal** — itulah Tahap 1.

**Koreksi hasil review (art direction + tech art).**

- **Plafon sederhana, detail di setinggi mata.** Kamera gameplay (pivot 0.7 m, spring 3.9 m, FOV vertikal 58°, pitch −44…+6°) berada di y ≈ 0.3–3.4 m (≈ 1.8 m pada pitch default −16°). Pada pitch default, tepi atas frame hanya 13° di atas horizon: plafon 8 m baru tampil sebagai pita tipis di kejauhan > ~25 m, sedangkan tepi atas dinding 3.2 m sudah tampil dari ~6 m (itulah sumber langit terlihat). Saat pemain mendongak (+6°), plafon mengisi banyak frame. Jadi plafon wajib ada dan rapi (plester polos, crown molding, lampu gantung), tapi **anggaran detail dipusatkan di 0–3.2 m**: wainscoting/panel kayu bawah, chair rail, skirting, outlet, kaki meja/kursi, bayangan kontak di bawah perabot, tepi karpet.
- **Pintu raksasa, bukan pintu kucing.** Dengan skala 3×, kusen pintu nyata 2.1 m = **±6.3 m**. Mengisi atas pintu mulai 3.2 m akan membuat pintu terbaca setinggi ±1 m nyata dan merusak ilusi raksasa. Header pintu dipasang **6.3–8 m**.
- **Interior harus memblokir matahari sejak Tahap 1.** Plafon dan `Dinding_Visual` langsung `cast_shadow` ON, tebal (bukan plane), plus atap _shadow-only_ di atas seluruh rumah; tanpa itu lantai di bawah plafon tetap tersinari matahari seperti di luar dan screenshot Tahap 1 menyesatkan.

---

## 2. Keputusan kunci

| #   | Keputusan                  | Nilai                                                                                                                                                                                                                                                                                                                                                                                                          |
| --- | -------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| K1  | Gaya                       | Semi-realistis PBR hangat (kayu, plester, kain, keramik), proporsi furnitur dilebihkan. Trap tetap mudah dibaca.                                                                                                                                                                                                                                                                                               |
| K2  | Faktor pembesaran furnitur | **±3× skala nyata (rentang 2.5–3.5×)**. Mengikuti collider perabot yang sudah ada (mis. sofa collider 2.5 m ≈ 3× sofa nyata ~0.8 m; meja makan 2.4 m ≈ 3.2×). Model CC0 (skala meter asli) di-scale ~3× saat impor.                                                                                                                                                                                            |
| K3  | Plafon & dinding visual    | Plafon y ≈ 8 m (box tebal ≥ 0.4 m); `Dinding_Visual` non-kolisi 3.2–8 m di atas collider, setebal collider (0.7 m); header pintu 6.3–8 m; atap _shadow-only_ menutup seluruh denah. Semua `cast_shadow` ON sejak Tahap 1. **Collider dinding tetap 3.2 m.**                                                                                                                                                    |
| K4  | Tonemap                    | Tetap **Filmic** agar konsisten dengan Zone 1–2. Migrasi ke AgX/ACES ditunda (butuh ubah semua zona → keputusan user, lihat §11).                                                                                                                                                                                                                                                                              |
| K5  | Renderer                   | **Vulkan**. Tidak menulis section `[rendering]`/D3D12 (D3D12 bikin Iris Xe hang).                                                                                                                                                                                                                                                                                                                              |
| K6  | GI preset tinggi           | **SDFGI**, karena geometri Zone 3 dibangun **saat runtime** oleh builder; LightmapGI dan VoxelGI butuh bake di editor atas geometri statis yang tersimpan di scene, jadi tidak dipakai kecuali builder dipindah ke scene ter-bake (lihat §11). Anti-bocor: dinding 0.7 m, plafon ≥ 0.4 m, atap shadow-only, `sdfgi_use_occlusion = true`, `sdfgi_read_sky_light = false`. FALLBACK memakai _fake bounce_ (§7). |
| K7  | Gameplay                   | Jalur, 16 posisi trap, checkpoint, FinishBox, path pivot kucing **tidak berubah**. Hitbox & timing trap tidak berubah.                                                                                                                                                                                                                                                                                         |
| K8  | Aset                       | Prioritas **CC0** (Poly Haven Models, ambientCG). Tiap aset eksternal wajib ada **Fallback_Prosedural** dan entri `CREDITS.md`.                                                                                                                                                                                                                                                                                |
| K9  | Bug Final_Roomba           | Dicatat sebagai keputusan user; tidak diperbaiki tanpa izin (lihat §10 & §11).                                                                                                                                                                                                                                                                                                                                 |
| K10 | Bahasa bahaya              | Satu bahasa untuk 4 trap: **merah jenuh emissive** (bukan oranye, karena oranye = kayu + cahaya sore), telegraph seragam, cue audio. Detail §4.3.                                                                                                                                                                                                                                                              |
| K11 | Eksposur                   | Eksposur tetap (tanpa auto exposure), disetel per preset agar luminans kucing di spawn Zone 3 setara akhir Zone 2 (±15%). Jendela/pintu teras boleh lebih terang dari interior (wajar).                                                                                                                                                                                                                        |

---

## 3. Kondisi Saat Ini

Diverifikasi terhadap repo (lihat juga `docs/PROJECT_KNOWLEDGE.md`):

- **`scripts/zone_3_house.gd`**: builder; `_ready()` → `WorldLook.apply_indoor`, material lantai, `_tune_indoor_lights()`, `_build_zone_3_dollhouse()` (dinding `add_trimmed_wall` tinggi 3.2 m, karpet, ubin dapur, perabot).
- **`scenes/zone_3_house.tscn`**: `WorldEnvironment` (BG langit prosedural, Filmic, SSAO off, glow tipis), **1 `DirectionalLight3D`** (warna 1,0.894,0.71; energi 1.12; shadow on; max dist 42), **4 `OmniLight3D`** di `IndoorLights` (LivingRoom, HallBranch, Kitchen, FinalRoom; y 8.5; range 24–26), `FloorBody/WoodFloorMesh`, `LevelProps`, `Traps`, `Checkpoints`, `FinishBox`, HUD.
- **Perabot kotak prosedural LevelPropKit**: `add_sofa`, `add_tv_stand`, `add_coffee_table`, `add_fridge`, `add_dining_set`, `add_bed`, `add_bookshelf`, `add_kitchen_counter_with_sink`, `add_indoor_window`, `add_floor_lamp`, `add_indoor_plant`, `add_ottoman`, `add_nightstand_with_lamp`, `add_wall_painting`, `add_patterned_rug`.
- **Shader interior**: `shaders/interior/wood_floor.gdshader`, `ceramic_tile.gdshader`, `rug_fabric.gdshader` (prosedural world-space).
- **Trap Zone 3 (16)**: office_chair **5**, spray_bottle **5**, roomba **4**, toaster **2**.
- **FinishBox**: (−1.2, 0.03, −55.8); `TrollApproachZone` r 3.5; `GoalTouchZone` 1.6×1.4×1.6.
- **Collider dinding 3.2 m; collider lantai BoxShape 68×1×90.**
- **Bug terbuka**: `Final_Roomba` menabrak kucing di kardus setelah menang.

---

## 4. Arah visual & pencahayaan

### 4.1 Material (semi-realistis PBR hangat)

| Material                   | Sumber utama                                                                                         | Catatan                                       |
| -------------------------- | ---------------------------------------------------------------------------------------------------- | --------------------------------------------- |
| Kayu (lantai)              | Poly Haven `oak_wood_planks` atau `laminate_floor_02`; `herringbone_parquet` untuk aksen ruang akhir | Fallback: shader `wood_floor` yang sudah ada. |
| Plester dinding            | Poly Haven `beige_wall_001`, `plastered_wall_04`, `painted_plaster_wall`                             | Fallback: `get_wall_plaster_material`.        |
| Kain (sofa, kasur, gorden) | Poly Haven `fabric_pattern_05`/`fabric_pattern_07`, `quatrefoil_jacquard_fabric` (karpet)            | Fallback: `get_fabric_material`.              |
| Keramik (dapur)            | Poly Haven `floor_tiles_06` / `interior_tiles` / `marble_01`                                         | Fallback: shader `ceramic_tile`.              |
| Kardus (finish)            | ambientCG `Paper005` (kategori cardboard/packaging)                                                  | Fallback: material kardus prosedural.         |

URL & lisensi lengkap di §6.

### 4.2 Cahaya sore keemasan

- **DirectionalLight (matahari sore):** arah miring, warna hangat (±1.0, 0.89, 0.71 — selaras baseline & Zone 2). Diposisikan agar sinarnya **masuk lewat jendela besar dan pintu teras**, menimbulkan "kolam cahaya" miring di lantai ruang tamu dan ruang akhir. Shadow aktif.
- **Jendela besar & pintu teras sebagai jalur sinar:** tiap ruangan punya minimal satu bukaan besar menghadap matahari; di belakangnya **backdrop pemandangan luar** (lihat §6, HDRI panorama/emissive card) agar interior "menyatu dengan grafik luar".
- **Debu di berkas cahaya (dust motes):** `GPUParticles3D` partikel kecil melayang pelan di dalam volume berkas (preset tinggi; dimatikan/diganti partikel ringan di fallback).
- **Lampu rumah:** 4 OmniLight yang ada diperhalus + ditambah **pendant/chandelier** tergantung dari plafon per ruangan sebagai sumber cahaya hangat lembut pengisi bayangan.
- **God rays:** volumetric fog tipis (preset tinggi) di volume berkas jendela; fallback memakai mesh cone / billboard transparan beremisi.
- **Anti-bocor cahaya:** plafon dan `Dinding_Visual` berupa box tebal (bukan plane satu sisi, yang tidak menahan bayangan dari arah matahari), ditambah atap `SHADOW_CASTING_SETTING_SHADOWS_ONLY` yang menutup seluruh denah agar sambungan antar-panel tidak bocor. `directional_shadow_max_distance` dinaikkan bila sightline terpanjang (lorong ±32 m) masih memperlihatkan lantai tersinari di bawah plafon.
- **Eksposur & tonemap:** Filmic dan white point sama dengan Zone 1–2; eksposur tetap per preset (K11). Kucing dipakai sebagai _grey card_: luminans rata-rata kucing di spawn Zone 3 setara akhir Zone 2 (±15%) di kedua preset. Ambient interior memakai warna (bukan sky) agar biru langit tidak merembes ke dalam.

### 4.3 Bahasa bahaya & keterbacaan trap (dapat diperiksa dari screenshot)

- **Warna:** satu warna bahaya untuk semua trap, **merah jenuh + emissive** pada bagian mematikan (roda/dudukan kursi, nozzle, bumper roomba, slot toaster). Oranye dihindari karena menyatu dengan kayu dan cahaya sore. Emissive tidak bergantung cahaya, jadi tetap terbaca di sudut gelap. Dekorasi interior **dilarang** memakai merah jenuh. Teal/biru pastel = pijakan aman (ottoman).
- **Telegraph seragam:** di dalam jendela waktu yang sudah ada (timing tidak berubah), emissive naik dan berdenyut makin cepat, disertai gerak antisipasi (getar kursi, bodi toaster memantul, LED roomba berubah).
- **Audio:** tiap trap punya cue telegraph + cue aktif (`AudioStreamPlayer3D`, SFX CC0, entri `CREDITS.md`).
- **Latar tenang di jalur trap:** dalam ±2 m dari lintasan trap, tekstur lantai berkontras albedo rendah (detail di roughness/normal). Karpet berpola tidak diletakkan di bawah lintasan trap.
- Satu helper bersama (`DangerLook`) menyimpan material, denyut, dan cue agar keempat trap konsisten.
- **Verifikasi:** screenshot tiap trap saat idle dan aktif, berwarna **dan grayscale**; bahaya harus terbaca < 1 detik di keduanya (grayscale memastikan beda value, bukan hanya beda hue).

---

## 5. Rencana per Item_Prioritas

Setiap item: keputusan visual · pendekatan produksi · node/file terdampak · fallback · kriteria selesai. Tanda **[COLLIDER]** = menyentuh collider → wajib Bot_Playtest spawn→FinishBox.

### Item 1 — Langit tanpa plafon

- **Keputusan:** plafon y ≈ 8 m + `Dinding_Visual` 3.2–8 m + header di atas tiap pintu mulai **6.3 m** (kusen pintu raksasa, bukan 3.2 m) + atap shadow-only. Semua `cast_shadow` ON; cahaya diseimbangkan ulang agar interior tidak gelap.
- **Produksi:** perluas `add_trimmed_wall` jadi dua lapis (collider 0–3.2 m tetap; mesh visual 3.2–8 m setebal collider, tanpa collision); trim atas yang ada dipertahankan di 3.2 m sebagai **chair rail** (menutup sambungan; 3.2 m ÷ 3 ≈ 1.07 m nyata = tinggi chair rail); plafon box tebal per ruangan dengan material plester; turunkan 4 OmniLight ke bawah plafon.
- **Terdampak:** `zone_3_house.gd` (`_build_ceiling_and_highwalls`), `LevelPropKit`.
- **Fallback:** mesh plafon/dinding prosedural (tak butuh file eksternal).
- **Selesai:** dari semua titik kamera di §8 pada pitch default (−16°) **dan** mendongak (+6°), tidak ada langit terlihat; tidak ada lantai tersinari matahari di bawah plafon kecuali di depan bukaan; luminans kucing setara baseline (±15%). Tidak ada collider baru (bukan [COLLIDER]).

### Item 2 — Arsitektur & pencahayaan interior

- **Keputusan:** detail dipusatkan setinggi mata kucing: wainscoting/panel kayu 0–3.2 m di bawah chair rail, skirting ±0.35 m, outlet listrik (pelat ±0.24×0.36 m di y ≈ 0.9 m), bayangan kontak di bawah perabot (SSAO + decal gelap lembut). Plafon cukup crown molding + pendant/chandelier. SDFGI + volumetric fog (preset tinggi), ReflectionProbe per ruangan, SSAO+SSIL; FALLBACK memakai _fake bounce_ (§7).
- **Produksi:** fungsi builder visual baru + `QualityPreset` + perluasan `WorldLook.apply_indoor(env, sun, preset)`.
- **Terdampak:** `world_look.gd`, `zone_3_house.gd`, scene (ReflectionProbe, lampu), `QualityPreset` (baru).
- **Fallback:** fog off → cone/billboard god ray; GI off → ambient + OmniLight.
- **Selesai:** ruangan tidak rata terang, ada god ray & bayangan terbaca, FPS sesuai target §7. Bukan [COLLIDER].

### Item 3 — Furnitur **[COLLIDER]**

- **Keputusan:** ganti box prosedural dengan model CC0 (sofa, kursi, rak, meja, TV, kasur, nakas) skala ~3×.
- **Produksi:** `load_or_fallback(glb, add_*)`; collider disesuaikan mengikuti mesh (mis. sofa berlengan, meja berkaki terbuka).
- **Terdampak:** `zone_3_house.gd`, `LevelPropKit`, `assets/interior/` (baru).
- **Fallback:** fungsi `add_sofa`/`add_bed`/dll. yang sudah ada.
- **Selesai:** model tampil & ternaungi cahaya; **Bot_Playtest spawn→FinishBox lolos**; daftar collider yang disesuaikan ada di §8.

### Item 4 — Dapur **[COLLIDER]**

- **Keputusan:** konter + sink lebih meyakinkan, kompor/microwave, peralatan (panci, mangkuk, talenan) sebagai dekorasi skala.
- **Produksi:** model CC0 dapur + dekorasi tanpa collider; konter/kulkas tetap rapat dinding (anti-cheat).
- **Terdampak:** `zone_3_house.gd`, `LevelPropKit`, `assets/interior/`.
- **Fallback:** `add_kitchen_counter_with_sink`, `add_fridge`, `add_dining_set`.
- **Selesai:** dapur terbaca sebagai dapur; **Bot_Playtest lolos** bila collider konter/kulkas berubah.

### Item 5 — Ruang akhir (kamar/ruang kerja) **[COLLIDER]**

- **Keputusan:** ruang klimaks hangat: kasur/meja kerja, rak, dan komposisi yang mengarahkan mata ke kardus. Kardus terlihat langsung dari ambang pintu koridor→ruang akhir (perabot tinggi di sisi, bukan di sightline). Ruang akhir sedikit lebih gelap dari kardus agar kardus jadi titik paling terang.
- **Produksi:** model CC0 + **satu** key light hangat ke area kardus (idealnya kolam sinar matahari dari jendela ruang akhir, diperkuat `SpotLight3D` lebar). Tidak ada spotlight kedua yang bersaing.
- **Terdampak:** `zone_3_house.gd`, scene (spotlight), `assets/interior/`.
- **Fallback:** perabot prosedural + OmniLight.
- **Selesai:** mata langsung tertuju ke kardus; **Bot_Playtest lolos** bila collider berubah.

### Item 6 — Kardus finish

- **Keputusan:** kardus sebagai "rumah kecil" si kucing: tekstur kardus PBR, flap terbuka, label tulisan tangan + gambar jejak kaki, selimut/bantal lembut dan bola benang di dalamnya, debu melayang di berkas key light. Semua dekorasi tanpa collider.
- **Produksi:** perbaiki `BoxVisual` di `finish_box.tscn` + material ambientCG `Paper005` (atau model Poly Haven `cardboard_box_01`); isi dalam kardus memakai OmniLight kecil hangat tanpa bayangan agar bagian dalam tidak hitam. Key light tetap satu (Item 5). Opsional: saat menang, key light menghangat pelan (visual saja, tanpa ubah logika menang).
- **Terdampak:** `finish_box.tscn`.
- **Fallback:** material kardus prosedural.
- **Selesai:** kardus menjadi titik paling terang dan terbaca dari ambang pintu ruang akhir; posisi/ukuran `FinishBox`, `TrollApproachZone`, `GoalTouchZone` tidak bergeser. Bukan [COLLIDER].

### Item 7 — Visual office chair

- **Keputusan:** 5 roda caster yang **berputar** saat meluncur + telegraph (bergetar/berderit sebelum melaju).
- **Produksi:** tambah mesh roda + animasi pada anak visual (bukan node hitbox). Poly Haven tidak punya kursi kantor beroda yang pas → **Blender custom / prosedural**.
- **Terdampak:** `scenes/traps/office_chair_trap.tscn`, `scripts/traps/office_chair_trap.gd` (hanya visual/telegraph).
- **Fallback:** kursi prosedural yang ada.
- **Selesai:** roda berputar & telegraph terbaca; **hitbox `CylinderShape3D` (h 1.4, r 0.68) dan `slide_speed/slide_distance/spin_speed/reset_delay` TIDAK berubah.**

### Item 8 — Spray bottle

- **Keputusan:** ganti lempeng air datar jadi **`GPUParticles3D` mist cone** (butiran terlihat dari samping & dari belakang kucing) + **decal basah** di lantai.
- **Produksi:** ganti `MistCone`/CPUParticles dengan GPUParticles3D + `Decal`; model botol Poly Haven `multi_cleaner_bottle`.
- **Terdampak:** `scenes/traps/spray_bottle_trap.tscn`, `scripts/traps/spray_bottle_trap.gd` (visual).
- **Fallback:** CPUParticles mist + botol prosedural (versi sekarang).
- **Selesai:** semprotan terbaca volumetrik dari dua sudut; **`SprayArea` (7.6×1.4×2.1) dan `push_strength/spray_duration/cooldown_time` TIDAK berubah.**

### Item 9 — Roomba

- **Keputusan:** LED status lebih jelas (sudah berdenyut), sikat bawah berputar, cone deteksi visual (billboard transparan) selaras radius deteksi.
- **Produksi:** tambah mesh sikat + billboard cone murni visual. Tidak ada model Poly Haven → prosedural/Blender.
- **Terdampak:** `scenes/traps/roomba_trap.tscn`, `scripts/traps/roomba_trap.gd` (visual).
- **Fallback:** disc prosedural yang ada.
- **Selesai:** status & arah deteksi terbaca; **hitbox & `DetectZone` (r 10.2) tidak berubah secara gameplay.**

### Item 10 — Toaster

- **Keputusan:** glow merah elemen pemanas, roti "meloncat" + bodi memantul saat telegraph.
- **Produksi:** material emissive elemen + animasi visual. Tidak ada model Poly Haven → prosedural/Blender.
- **Terdampak:** `scenes/traps/toaster_trap.tscn`, `scripts/traps/toaster_trap.gd` (visual).
- **Fallback:** toaster prosedural yang ada.
- **Selesai:** telegraph & bahaya terbaca; **roti `BoxMesh`, `toast_speed/fire_interval/toast_lifetime`, `TopHazardZone` tidak berubah.**

---

## 6. Aset pilihan, sumber & lisensi

Semua kandidat CC0 kecuali disebut lain. Model Poly Haven berskala meter asli → di-scale ~3× (K2). **Tiap aset yang jadi dipakai wajib dicatat di `CREDITS.md`.** Verifikasi ketersediaan via API Poly Haven/ambientCG sudah dilakukan; URL halaman berpola `polyhaven.com/a/<id>`.

**Aturan gaya satu rumah:** rumah hangat bergaya vintage/klasik (kayu hangat, kain, kuningan, enamel), selaras dengan kompor/microwave/ketel vintage dan panci kuningan di daftar dapur. Kandidat dipilih per objek dengan aturan ini; kandidat berlabel _modern_ hanya dipakai bila tampilannya tetap hangat. `steel_frame_shelves_01` dan `hanging_industrial_lamp` **dicoret** (gaya industrial/baja, bertabrakan dengan rumah hangat).

### Furnitur (Poly Haven Models, CC0)

- Sofa: [sofa_03](https://polyhaven.com/a/sofa_03), [sofa_02](https://polyhaven.com/a/sofa_02), [Sofa_01](https://polyhaven.com/a/Sofa_01)
- Kursi: [modern_arm_chair_01](https://polyhaven.com/a/modern_arm_chair_01) (tag office), [GreenChair_01](https://polyhaven.com/a/GreenChair_01), [dining_chair_02](https://polyhaven.com/a/dining_chair_02)
- Meja: [CoffeeTable_01](https://polyhaven.com/a/CoffeeTable_01), [modern_coffee_table_01](https://polyhaven.com/a/modern_coffee_table_01), [dining_table](https://polyhaven.com/a/dining_table)
- Rak: [wooden_bookshelf_worn](https://polyhaven.com/a/wooden_bookshelf_worn), [steel_frame_shelves_01](https://polyhaven.com/a/steel_frame_shelves_01), [Shelf_01](https://polyhaven.com/a/Shelf_01)
- TV: [Television_01](https://polyhaven.com/a/Television_01), [television_02](https://polyhaven.com/a/television_02)
- Kasur & nakas: [old_bed_frame](https://polyhaven.com/a/old_bed_frame), [ClassicNightstand_01](https://polyhaven.com/a/ClassicNightstand_01), [painted_wooden_nightstand](https://polyhaven.com/a/painted_wooden_nightstand)

### Dapur (Poly Haven Models, CC0)

- [electric_stove](https://polyhaven.com/a/electric_stove), [vintage_microwave](https://polyhaven.com/a/vintage_microwave), [vintage_electric_kettle](https://polyhaven.com/a/vintage_electric_kettle)
- Peralatan: [brass_pan_01](https://polyhaven.com/a/brass_pan_01), [brass_pot_01](https://polyhaven.com/a/brass_pot_01), [wooden_bowl_01](https://polyhaven.com/a/wooden_bowl_01), [wooden_cutting_board](https://polyhaven.com/a/wooden_cutting_board), [pot_enamel_01](https://polyhaven.com/a/pot_enamel_01)

### Pencahayaan & dekorasi (Poly Haven Models, CC0)

- Pendant/chandelier: [Chandelier_03](https://polyhaven.com/a/Chandelier_03), [modern_ceiling_lamp_01](https://polyhaven.com/a/modern_ceiling_lamp_01), [hanging_industrial_lamp](https://polyhaven.com/a/hanging_industrial_lamp)
- Lampu/meja: [desk_lamp_arm_01](https://polyhaven.com/a/desk_lamp_arm_01)
- Bingkai & jam: [fancy_picture_frame_01](https://polyhaven.com/a/fancy_picture_frame_01), [wall_clock](https://polyhaven.com/a/wall_clock)
- Tanaman/pot: [ceramic_pot](https://polyhaven.com/a/ceramic_pot), [planter_pot_clay](https://polyhaven.com/a/planter_pot_clay)
- Bantal: [throw_pillows_01](https://polyhaven.com/a/throw_pillows_01)

### Trap

- Spray bottle: [multi_cleaner_bottle](https://polyhaven.com/a/multi_cleaner_bottle) (Poly Haven Models, CC0). Office chair, roomba, toaster: **Blender custom** (tidak ada padanan Poly Haven yang tepat), mesh ber-bevel + material PBR ambientCG (plastik, logam) agar setara furnitur foto-scan; tanpa itu trap kotak prosedural akan tampak seperti mainan di tengah perabot PBR. Versi prosedural yang ada tetap jadi fallback. Model buatan sendiri dicatat di `CREDITS.md` sebagai karya proyek.

### Kardus finish

- Tekstur: [ambientCG Paper005](https://ambientcg.com/a/Paper005) (CC0). Alternatif model: [cardboard_box_01](https://polyhaven.com/a/cardboard_box_01) (Poly Haven, CC0).

### Material PBR (tekstur, CC0)

- Lantai: [oak_wood_planks](https://polyhaven.com/a/oak_wood_planks), [laminate_floor_02](https://polyhaven.com/a/laminate_floor_02), [herringbone_parquet](https://polyhaven.com/a/herringbone_parquet)
- Dinding: [beige_wall_001](https://polyhaven.com/a/beige_wall_001), [plastered_wall_04](https://polyhaven.com/a/plastered_wall_04), [painted_plaster_wall](https://polyhaven.com/a/painted_plaster_wall)
- Keramik: [floor_tiles_06](https://polyhaven.com/a/floor_tiles_06), [interior_tiles](https://polyhaven.com/a/interior_tiles), [marble_01](https://polyhaven.com/a/marble_01)
- Kain/karpet: [fabric_pattern_05](https://polyhaven.com/a/fabric_pattern_05), [quatrefoil_jacquard_fabric](https://polyhaven.com/a/quatrefoil_jacquard_fabric)
- Sumber material umum: ambientCG (https://ambientcg.com), semua CC0.

### Backdrop pemandangan luar (HDRI panorama Poly Haven, CC1.0)

Untuk "menyatu dengan grafik luar" di balik jendela besar — dipakai sebagai panorama/emissive card, bukan skybox gameplay:

- [rooitou_park](https://polyhaven.com/a/rooitou_park), [sisulu](https://polyhaven.com/a/sisulu), [rosendal_park_sunset](https://polyhaven.com/a/rosendal_park_sunset) (taman, golden hour).

> Catatan lisensi: aset Poly Haven = CC0; HDRI Poly Haven = CC0/CC1.0; ambientCG = CC0 (atribusi tidak wajib tapi kita tetap catat di `CREDITS.md`). Kucing `black_cat.glb` yang sudah ada = CC BY 4.0 (atribusi wajib, tidak terdampak rencana ini). Nama/URL diverifikasi secukupnya terhadap API Poly Haven & ambientCG; konfirmasi ulang ketersediaan GLB saat mengunduh. (Konten disusun ulang untuk kepatuhan lisensi.)

---

## 7. Preset kualitas & performa

Dua preset. **Kualitas preset tinggi tidak diturunkan demi Iris Xe.** Renderer Vulkan di kedua preset.

| Fitur mahal               | HIGH (NVIDIA)                                      | FALLBACK (Intel Iris Xe)                                                                                            |
| ------------------------- | -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| SDFGI                     | **On** (`use_occlusion` on, `read_sky_light` off)  | Off                                                                                                                 |
| VoxelGI / LightmapGI      | Off (butuh bake editor; builder runtime, lihat K6) | Off                                                                                                                 |
| Fake bounce               | Off (GI asli)                                      | 2–3 OmniLight hangat tanpa bayangan, energi rendah, di dekat kolam sinar matahari + ambient warna + ReflectionProbe |
| Bayangan matahari         | On, 4 split                                        | On, 2 split                                                                                                         |
| Volumetric fog (god rays) | **On**                                             | Off → mesh cone/billboard emissive                                                                                  |
| SSAO                      | On                                                 | On (radius lebih kecil)                                                                                             |
| SSIL                      | **On**                                             | Off                                                                                                                 |
| ReflectionProbe           | Per ruangan (update once)                          | 1 probe (atau off)                                                                                                  |
| Dust motes                | GPUParticles3D                                     | Partikel ringan / off                                                                                               |
| Tonemap                   | Filmic                                             | Filmic                                                                                                              |
| Eksposur                  | Tetap, disetel sendiri                             | Tetap, disetel sendiri (target luminans kucing sama dengan HIGH, K11)                                               |
| **Target FPS**            | **60+ @ 1920×1080**                                | **60 @ 1280×720, 1% low ≥ 30** (setara baseline Zone 3 saat ini)                                                    |

**Anggaran aset (diputuskan, bukan lagi pertanyaan terbuka):** tekstur diunduh 2k (1k untuk prop kecil), impor dengan kompresi VRAM + mipmap; LOD otomatis importer glTF Godot dibiarkan aktif; model hero ≤ ±60k tri, prop dekorasi ≤ ±15k tri; model yang melebihi didecimate di Blender sebelum impor. Dicek dengan `model_sizes.gd` saat Tahap 3.

Deteksi: `RenderingServer.get_video_adapter_name()` → NVIDIA = HIGH, selain itu FALLBACK (default aman). Semua diterapkan di satu titik (`QualityPreset`/`WorldLook.apply_indoor`).

---

## 8. Collision & gameplay

- **Tidak berubah:** jalur pemain, 16 posisi trap, 2 checkpoint, FinishBox, path pivot kucing (`VisualRoot/BodyPivot/HeadPivot/TailPivot/Leg*`).
- **`Dinding_Visual` 3.2–8 m: tanpa collision.** Collider dinding tetap 3.2 m; collider lantai tetap.
- **Penyesuaian collider furnitur (hanya mengikuti mesh baru)** — daftar yang akan ditinjau saat Item 3–5:
  - Sofa ruang tamu → collider mengikuti badan + lengan (bukan satu box penuh).
  - Meja (coffee table, dining set) → collider kaki terbuka bila model berkaki.
  - Kulkas, konter dapur, rak, kasur, nakas, TV stand → sesuaikan footprint ke mesh baru, tetap rapat dinding (anti-cheat).
- **Wajib Bot_Playtest** (`d:\tmp\paws_tools\playtest.gd`) spawn→FinishBox tiap kali collider di atas berubah; perubahan dianggap selesai hanya bila bot tembus.

### Titik kamera verifikasi "tidak ada langit" (Item 1)

Ambil screenshot `fresh:true` dari: spawn (0,1,4) · ruang tamu tengah · ambang pintu lorong · Checkpoint 1 (16.5,·,−9) · kamar jebakan · dapur tengah · ambang pintu dapur→koridor · Checkpoint 2 (−5.8,·,−41) · ruang akhir tengah · depan FinishBox (−1.2,·,−55.8). Tak satu pun boleh memperlihatkan langit. Tiap titik difoto dua kali: pitch default −16° dan mendongak +6° (batas atas clamp kamera; di sini plafon paling banyak terlihat). Tinggi kamera maksimum ±3.4 m (pitch −44°), jadi header pintu 6.3 m dan lampu gantung (titik terendah ≥ 5 m) tidak pernah tertembus kamera.

---

## 9. Urutan tahap implementasi (tiap tahap dites sendiri)

| Tahap                  | Isi                                                                                                                                                                                          | Uji                                                                                                                                                        | Collider? |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- | --------- |
| **1. Tutup langit**    | Plafon ~8 m (box tebal) + `Dinding_Visual` 3.2–8 m + header pintu 6.3–8 m + atap shadow-only; bayangan ON; OmniLight turun ke bawah plafon & diseimbangkan                                   | Import bersih + screenshot 10 titik kamera (§8) pada pitch −16° dan +6°: nol langit, tanpa lantai tersinari di bawah plafon, luminans kucing ±15% baseline | Tidak     |
| 2. Arsitektur & cahaya | Wainscoting + chair rail, skirting, outlet, bayangan kontak, crown molding; `QualityPreset`; SDFGI+fog (HIGH) / fake bounce + cone (FALLBACK); eksposur per preset; ReflectionProbe; pendant | Import bersih + screenshot before/after + ukur FPS 2 preset + luminans kucing vs Zone 2                                                                    | Tidak     |
| 3. Furnitur            | Swap model CC0 + sesuaikan collider                                                                                                                                                          | Screenshot + **Bot_Playtest**                                                                                                                              | Ya        |
| 4. Dapur               | Model dapur + peralatan                                                                                                                                                                      | Screenshot + **Bot_Playtest**                                                                                                                              | Ya        |
| 5. Ruang akhir         | Perabot + key light ke kardus                                                                                                                                                                | Screenshot + **Bot_Playtest**                                                                                                                              | Ya        |
| 6. Kardus finish       | Label, flap, PBR, spotlight                                                                                                                                                                  | Screenshot; cek zona FinishBox tak bergeser                                                                                                                | Tidak     |
| 7. Office chair        | Roda berputar + telegraph                                                                                                                                                                    | Harness trap: foto aksi + overlay hitbox (tak berubah)                                                                                                     | Tidak     |
| 8. Spray bottle        | GPUParticles mist cone + decal basah                                                                                                                                                         | Harness trap: foto 2 sudut; cek SprayArea tetap                                                                                                            | Tidak     |
| 9. Roomba              | LED, sikat, cone deteksi                                                                                                                                                                     | Harness trap: foto; cek hitbox tetap                                                                                                                       | Tidak     |
| 10. Toaster            | Glow elemen, roti meloncat                                                                                                                                                                   | Harness trap: foto; cek hitbox/roti tetap                                                                                                                  | Tidak     |

**Tahap 1 adalah titik mulai yang jelas:** paling berdampak (menutup langit dan memblokir matahari = perbaikan "interior sungguhan"), tanpa menyentuh collider, hanya mengubah `scripts/level_prop_kit.gd` dan `scripts/zone_3_house.gd`, dan diverifikasi objektif lewat screenshot 10 titik × 2 pitch. Bayangan sengaja dinyalakan di Tahap 1, bukan ditunda, agar hasil Tahap 1 sudah terbaca sebagai ruangan tertutup dan Tahap 2 tidak perlu menyeimbangkan ulang dari nol. Setiap tahap: jalankan `godot --headless --import` dengan timeout; sehat = exit 0 tanpa `SCRIPT ERROR`/`SHADER ERROR`.

---

## 10. Risiko singkat

- **FPS Iris Xe turun** karena geometri/cahaya tambahan. Mitigasi: preset FALLBACK tanpa Fitur_Mahal; ukur tiap tahap (baseline Zone 3 ≈ 60/33).
- **Cahaya bocor** lewat sambungan plafon/dinding atau dinding tipis (bayangan matahari dan SDFGI). Mitigasi: box tebal, atap shadow-only, `sdfgi_use_occlusion`; dicek di screenshot Tahap 1–2 pada sudut ruangan dan sambungan plafon.
- **Lompatan kecerahan Zone 2 → Zone 3** terasa seperti "lampu dimatikan". Mitigasi: eksposur tetap per preset dengan kucing sebagai grey card (K11).
- **SDFGI/fog berat** meski di NVIDIA. Mitigasi: batasi jarak fog, SDFGI cascade secukupnya; LightmapGI sebagai cadangan.
- **Model CC0 skala/orientasi tak seragam** → gepeng/terbalik. Mitigasi: normalisasi di impor (~3×), uji 6 sudut seperti kucing.
- **Collider furnitur baru menutup jalur** → bot macet. Mitigasi: Bot_Playtest wajib tiap tahap collider; batasi perubahan ke footprint mesh.
- **Skala non-uniform pada node ber-shape** memicu error Jolt. Mitigasi: efek squash hanya pada anak visual (PROJECT_KNOWLEDGE §14).
- **Tambah berkas impor** `.import/.uid` untuk aset baru. Mitigasi: catat di `CREDITS.md`, pastikan `git status` bersih sebelum serahkan.

---

## 11. Keputusan yang masih perlu user putuskan

1. **Bug Final_Roomba vs kucing di kardus.** Saat ini kucing bisa "mati setelah menang" karena `Final_Roomba` masih jalan dan menabrak kucing di kardus (~1 dtk setelah kartu menang). **Rekomendasi:** hentikan semua roomba saat `_trigger_victory` (mis. `set_physics_process(false)`) dan tambahkan guard di `player_cat.hit_by_trap()` agar diabaikan bila `controls_locked`/menang. Ini menyentuh gameplay → **butuh izin eksplisit** sebelum dikerjakan. Pilihan: (a) perbaiki sesuai rekomendasi, (b) biarkan apa adanya, (c) hanya hentikan roomba tanpa ubah `hit_by_trap`.
2. **Tonemap.** Tetap Filmic (default rencana, konsisten) **atau** migrasi semua zona ke AgX/ACES (lebih sinematik, tapi mengubah Zone 1–2 juga).
3. **GI (default sudah diputuskan: SDFGI, K6).** Hanya terbuka bila user mau investasi lebih besar: memindah builder Zone 3 ke scene ter-bake di editor (geometri disimpan di `.tscn`, UV2) supaya LightmapGI bisa dipakai. Hasilnya bounce lebih bersih dan GI murah sehingga Iris Xe juga ikut dapat GI, tapi tiap ubah tata letak harus bake ulang. Rekomendasi: tidak sekarang; nilai ulang setelah Tahap 2.
4. **Backdrop jendela.** HDRI panorama Poly Haven **atau** backdrop card buatan sendiri (lebih ringan, kontrol penuh, tapi kurang realistis).
5. **Kunci renderer Vulkan** di `project.godot` (`rendering_device/driver.windows="vulkan"`) — masih menunggu keputusan user (PROJECT_KNOWLEDGE §10).
6. ~~Anggaran poligon/VRAM~~ — sudah diputuskan di §7 (2k/1k, LOD otomatis, ≤ ±60k tri hero).

---

## 12. Batasan sesi ini

Sesi ini hanya menghasilkan `docs/RENCANA_ZONE_3.md` (dan artefak spec di `.kiro/`). Tidak ada file game yang diubah. Tidak ada `git add`/`commit`/`push`. Setelah rencana disetujui, implementasi dikerjakan bertahap sesuai §9, dan saran pesan commit diserahkan ke user (gaya `feat(zone3): ...`).
