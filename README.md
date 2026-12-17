# PAWS & TRAPS (Troll Cat Adventure)

Game **3D Third-Person Troll Adventure** yang dibangun menggunakan **Godot Engine 4.8** (Jolt Physics, 60+ FPS).  
Pemain berperan sebagai kucing hitam mungil berkalung lonceng merah yang berusaha pulang ke kardus nyamannya di dalam rumah raksasa, melewati 3 zona penuh jebakan tak terduga dengan gaya visual *stylized matte* sore hangat ala *Trees Hate You*.

## Cara Menjalankan Proyek (Untuk Kolaborator)
1. Install **Godot Engine 4.8 (Standard)**.
2. Clone repositori ini:
   ```bash
   git clone https://github.com/cendol-dawet/paws-and-traps.git
   ```
3. Buka Godot Project Manager → **Import** → pilih file `project.godot`.
4. Jalankan proyek (`F5`) — Main Scene otomatis membuka `scenes/main_menu.tscn`.

## Kontrol
- **W / A / S / D** atau **Arrow Keys**: Gerak 8 arah (*camera-relative*)
- **Mouse** atau **Q / E**: Putar kamera *third-person*
- **Space**: Lompat
- **ESC**: Kembali ke Main Menu

## Struktur Utama Proyek
- `scenes/main_menu.tscn` — Main Menu 3D (papan petunjuk kayu, *Select Checkpoint*, *Settings* volume audio)
- `scenes/zone_1_street.tscn` — **Zona 1: Jalanan Perumahan Raksasa** (mobil parkir, jebakan jalanan & pohon, percabangan 3 jalur tipuan)
- `scenes/zone_2_garden.tscn` — **Zona 2: Halaman & Kebun Raksasa** (timun pop-up, air mancur & danau shader realistis, AI pohon pengejar nyundul)
- `scenes/zone_3_house.tscn` — **Zona 3: Interior Rumah (*Dollhouse*)** (ruang tamu, lorong 2 pintu, dapur toaster, ruang akhir + 2 ottoman aman & `finish_box.tscn` 2× troll)
- `scenes/traps/` & `scripts/traps/` — 13 jenis jebakan interaktif
- `scripts/game_manager.gd` & `scripts/audio_manager.gd` — Autoload sistem save (`user://savegame.cfg`), checkpoint, dan audio SFX/BGM prosedural
- `shaders/` — `wind_grass.gdshader` (rumput 3D bergoyang angin) & `realistic_water.gdshader` (air beriak transparan)
- `Storyboard_PAWS_and_TRAPS.docx` — Dokumen storyboard resmi (16 panel in-game) & panduan presentasi
