# Credits — PAWS & TRAPS

Aset pihak ketiga yang dipakai di game ini. Semua diunduh pada 17 Desember 2026.

## Model 3D

### Black Cat — vinish.dev (CC BY 4.0, atribusi wajib)

- Pembuat: vinish.dev
- Sumber: https://vinish.dev/free-3d-models/cats (file `https://vinish-models.pages.dev/cats/black-cat.glb`)
- Lisensi: Creative Commons Attribution 4.0 International, https://creativecommons.org/licenses/by/4.0/
- Dipakai sebagai: kucing pemain (`assets/characters/cat/black_cat.glb`).
- Perubahan: kalung merah ditambahkan di Blender (`tools/cat/prepare_black_cat.py`), lonceng emas, shader bulu dan mata baru, skala dan orientasi disesuaikan.

### Anjing Rantai "Si Manis" — buatan sendiri (tanpa sumber luar)

- Dibuat di Blender dari primitif elipsoid yang dilebur (voxel remesh), dihaluskan, didesimasi (±10k tris), warna bulu sebagai vertex color: `tools/dog/build_chained_dog.py` → `assets/characters/dog/chained_dog.glb`.
- Dipakai sebagai: anjing rantai Zone 1 (`scripts/traps/chained_dog_trap.gd`). Fallback prosedural tersedia bila file model tidak ada.

### KayKit : Forest Nature Pack (FREE 1.0) — Kay Lousberg (CC0)

- Pembuat: Kay Lousberg, https://www.kaylousberg.com
- Sumber: https://kaylousberg.itch.io/kaykit-forest
- Lisensi: CC0 1.0 Universal, https://creativecommons.org/publicdomain/zero/1.0/ (atribusi tidak wajib)
- Model yang dipakai (19): Tree_1_A, Tree_1_B, Tree_1_C, Tree_4_A, Tree_4_B, Tree_Bare_1_B, Bush_1_B, Bush_1_C, Bush_1_D, Bush_1_E, Bush_1_F, Bush_3_A, Bush_3_B, Rock_2_B, Rock_2_C, Rock_3_A, Rock_3_E, Grass_1_C, Grass_2_B.

### Stylized Nature MegaKit (Standard / FREE) — Quaternius (CC0)

- Pembuat: Quaternius, https://quaternius.com
- Sumber: https://quaternius.com/packs/stylizednaturemegakit.html
- Lisensi: CC0 1.0 Universal, https://creativecommons.org/publicdomain/zero/1.0/ (atribusi tidak wajib)
- Model yang dipakai (22): Flower_3_Group, Flower_3_Single, Flower_4_Group, Flower_4_Single, Bush_Common_Flowers, Fern_1, Plant_1, Plant_7, Clover_1, Grass_Wispy_Short, Mushroom_Common, Rock_Medium_1, Rock_Medium_2, Pebble_Round_1, Pebble_Round_2, Pebble_Round_3, RockPath_Round_Small_1, RockPath_Round_Small_2, RockPath_Round_Small_3, RockPath_Round_Wide, CommonTree_1, CommonTree_3.
- Tekstur dari pack yang sama (6, di `assets/nature/quaternius/textures/`), termasuk tekstur kulit kayu dan daun.

## Aset interior Zone 3 (Poly Haven, CC0)

Semua diunduh 20 Desember 2026 dari Poly Haven. Lisensi CC0 1.0 Universal, https://creativecommons.org/publicdomain/zero/1.0/ (atribusi tidak wajib, tetap dicatat). Bila file tidak ada, game memakai fallback prosedural yang disebut di tiap entri.

### Chandelier 03 (`Chandelier_03`) — Kirill Sannikov

- Sumber: https://polyhaven.com/a/Chandelier_03 (glTF 1k)
- Dipakai sebagai: lampu gantung ruang tamu, dapur, kamar jebakan, ruang akhir (skala 2.8x)
- Path lokal: `assets/interior/models/Chandelier_03/`
- Fallback: lampu gantung prosedural (`_make_fallback_chandelier()` di `scripts/zone_3_house.gd`)

### Oak Wood Planks (`oak_wood_planks`) — Dimitrios Savva

- Sumber: https://polyhaven.com/a/oak_wood_planks (diffuse, normal GL, ARM, 2k)
- Dipakai sebagai: lantai kayu Zone 3
- Path lokal: `assets/interior/materials/oak_wood_planks/`
- Fallback: shader `shaders/interior/wood_floor.gdshader` (`LevelPropKit.get_wood_floor_material()`)

### Beige Wall 001 (`beige_wall_001`) — Dimitrios Savva, Rico Cilliers

- Sumber: https://polyhaven.com/a/beige_wall_001 (normal GL, ARM, 2k; warna dari tint ruangan, diffuse tidak dipakai)
- Dipakai sebagai: dinding, header pintu, dan plafon Zone 3
- Path lokal: `assets/interior/materials/beige_wall_001/`
- Fallback: `LevelPropKit.get_wall_plaster_material()`

### Rosendal Park Sunset (`rosendal_park_sunset`) — Dimitrios Savva, Jarod Guest

- Sumber: https://polyhaven.com/a/rosendal_park_sunset (HDRI 2k)
- Dipakai sebagai: pemandangan luar di balik jendela Zone 3 (shader `shaders/interior/window_backdrop.gdshader`)
- Path lokal: `assets/interior/backdrop/rosendal_park_sunset_2k.hdr`
- Fallback: gradien langit sore prosedural di shader yang sama

Entri Tahap 3 berikut diunduh 21 Desember 2026 (glTF 1k). Semua dipasang lewat `_swap_visual()` / `_add_counter_decor()` di `scripts/zone_3_house.gd`; collider perabot lama tetap, dan bila file tidak ada visual prosedural lama yang tampil.

### Sofa 03 (`sofa_03`) — Fran Calvente

- Sumber: https://polyhaven.com/a/sofa_03
- Dipakai sebagai: sofa ruang tamu (skala 2.5x)
- Path lokal: `assets/interior/models/sofa_03/`
- Fallback: `LevelPropKit.add_sofa()`

### Television 01 (`Television_01`) — Gabriel Radić

- Sumber: https://polyhaven.com/a/Television_01
- Dipakai sebagai: TV tabung di atas meja TV ruang tamu dan ruang akhir (skala 3.2x, meja tetap prosedural)
- Path lokal: `assets/interior/models/Television_01/`
- Fallback: layar TV prosedural di `LevelPropKit.add_tv_stand()`

### Wooden Bookshelf Worn (`wooden_bookshelf_worn`) — Ulan Cabanilla

- Sumber: https://polyhaven.com/a/wooden_bookshelf_worn
- Dipakai sebagai: rangka 4 rak buku (ruang tamu, kamar jebakan, 2 di ruang akhir; skala 3x, buku prosedural tetap)
- Path lokal: `assets/interior/models/wooden_bookshelf_worn/`
- Fallback: `LevelPropKit.add_bookshelf()`

### Classic Nightstand 01 (`ClassicNightstand_01`) — Kirill Sannikov

- Sumber: https://polyhaven.com/a/ClassicNightstand_01
- Dipakai sebagai: 2 nakas ruang akhir (skala 2.5x, lampu meja prosedural tetap)
- Path lokal: `assets/interior/models/ClassicNightstand_01/`
- Fallback: `LevelPropKit.add_nightstand_with_lamp()`

### Vintage Microwave (`vintage_microwave`) — Adam Nekola

- Sumber: https://polyhaven.com/a/vintage_microwave
- Dipakai sebagai: dekorasi konter dapur tanpa collider (skala 2.5x)
- Path lokal: `assets/interior/models/vintage_microwave/`
- Fallback: tidak ditampilkan (konter prosedural apa adanya)

### Vintage Electric Kettle (`vintage_electric_kettle`) — SV Garip

- Sumber: https://polyhaven.com/a/vintage_electric_kettle
- Dipakai sebagai: dekorasi konter dapur tanpa collider (skala 3x)
- Path lokal: `assets/interior/models/vintage_electric_kettle/`
- Fallback: tidak ditampilkan

### Brass Pan 01 (`brass_pan_01`) — Rico Cilliers

- Sumber: https://polyhaven.com/a/brass_pan_01
- Dipakai sebagai: wajan di atas kompor konter dapur, tanpa collider (skala 3x)
- Path lokal: `assets/interior/models/brass_pan_01/`
- Fallback: tidak ditampilkan

### Coffee Table 01 (`CoffeeTable_01`) — Fernando Quinn

- Sumber: https://polyhaven.com/a/CoffeeTable_01
- Dipakai sebagai: 2 meja kopi (ruang tamu, ruang akhir; skala 1.82x, pengecualian K2 disetujui user)
- Path lokal: `assets/interior/models/CoffeeTable_01/`
- Fallback: `LevelPropKit.add_coffee_table()`

### Dining Table (`dining_table`) — Aron Łyczek

- Sumber: https://polyhaven.com/a/dining_table
- Dipakai sebagai: meja makan dapur dengan taplak (skala 1.9x, pengecualian K2 disetujui user)
- Path lokal: `assets/interior/models/dining_table/`
- Fallback: `LevelPropKit.add_dining_set()`

### Dining Chair 02 (`dining_chair_02`) — James Ray Cock

- Sumber: https://polyhaven.com/a/dining_chair_02
- Dipakai sebagai: 4 kursi makan dapur (skala 1.9x, pengecualian K2 disetujui user)
- Path lokal: `assets/interior/models/dining_chair_02/`
- Fallback: `LevelPropKit.add_dining_set()`

### Marble 01 (`marble_01`) — Rob Tuytel

- Sumber: https://polyhaven.com/a/marble_01 (diffuse, normal GL, ARM, 2k)
- Dipakai sebagai: permukaan konter dapur vintage (`_upgrade_counter()`)
- Path lokal: `assets/interior/materials/marble_01/`
- Fallback: `LevelPropKit.get_stone_material()`

### Rough Linen (`rough_linen`) — colormass, Rico Cilliers

- Sumber: https://polyhaven.com/a/rough_linen (normal GL, ARM, 2k; warna dari tint, diffuse tidak dipakai)
- Dipakai sebagai: kasur, selimut, dan bantal kasur king prosedural (`_swap_bed()`)
- Path lokal: `assets/interior/materials/rough_linen/`
- Fallback: `LevelPropKit.get_fabric_material()`

Tekstur `oak_wood_planks` (di atas) juga dipakai untuk rangka kasur king dan serat cat kabinet konter.

### Multi Cleaner Bottle (`multi_cleaner_bottle`) — James Ray Cock

- Sumber: https://polyhaven.com/a/multi_cleaner_bottle (glTF 1k), diunduh 21 Desember 2026
- Dipakai sebagai: botol trap semprotan Zone 3 (skala 3.5x, di bawah `BottlePivot`; kepala semprot prosedural tetap)
- Path lokal: `assets/interior/models/multi_cleaner_bottle/`
- Fallback: botol prosedural lama di `scenes/traps/spray_bottle_trap.tscn`

## Tekstur kardus finish (ambientCG, CC0)

### Paper 005 (`Paper005`) — ambientCG (Lennart Demes)

- Sumber: https://ambientcg.com/a/Paper005 (2K-JPG: Color, NormalGL, Roughness), diunduh 21 Desember 2026, lisensi CC0 1.0
- Dipakai sebagai: material kardus `FinishBox` (dipasang saat runtime di `scripts/finish_box.gd`)
- Path lokal: `assets/interior/materials/Paper005/`
- Fallback: material kardus lama di `scenes/finish_box.tscn`

## Tekstur dan shader buatan sendiri

- Tekstur di `assets/textures/` (aspal, paving, tanah, rumput, batu, pagar semak, kanopi, bulu, kalung, noise) dibuat secara prosedural oleh `tools/texture_gen/generate_textures.py`.
- Shader di `shaders/` (langit sore, air, tirai air mancur, lantai kayu, keramik, karpet, bulu dan mata kucing, vegetasi) ditulis untuk proyek ini.

## Engine

- Godot Engine 4.8, https://godotengine.org (lisensi MIT), dengan Jolt Physics.
