# Credits — PAWS & TRAPS

Aset pihak ketiga yang dipakai di game ini. Semua diunduh pada 17 Desember 2026.

## Model 3D

### Black Cat — vinish.dev (CC BY 4.0, atribusi wajib)

- Pembuat: vinish.dev
- Sumber: https://vinish.dev/free-3d-models/cats (file `https://vinish-models.pages.dev/cats/black-cat.glb`)
- Lisensi: Creative Commons Attribution 4.0 International, https://creativecommons.org/licenses/by/4.0/
- Dipakai sebagai: kucing pemain (`assets/characters/cat/black_cat.glb`).
- Perubahan: kalung merah ditambahkan di Blender (`tools/cat/prepare_black_cat.py`), lonceng emas, shader bulu dan mata baru, skala dan orientasi disesuaikan.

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

## Tekstur dan shader buatan sendiri

- Tekstur di `assets/textures/` (aspal, paving, tanah, rumput, batu, pagar semak, kanopi, bulu, kalung, noise) dibuat secara prosedural oleh `tools/texture_gen/generate_textures.py`.
- Shader di `shaders/` (langit sore, air, tirai air mancur, lantai kayu, keramik, karpet, bulu dan mata kucing, vegetasi) ditulis untuk proyek ini.

## Engine

- Godot Engine 4.8, https://godotengine.org (lisensi MIT), dengan Jolt Physics.
