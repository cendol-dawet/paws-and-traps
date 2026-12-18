# Design Document

## Overview

Dokumen desain ini merinci bagaimana peningkatan visual interior Zone 3 ("rumah raksasa") disusun dan diverifikasi, serta bagaimana deliverable utama `docs/RENCANA_ZONE_3.md` dihasilkan. Sesi ini hanya menghasilkan rencana: tidak ada file game yang diubah, tidak ada operasi git add/commit/push. Semua aturan di `docs/PROJECT_KNOWLEDGE.md` (aturan emas §2, pembekuan gameplay, Vulkan, fallback prosedural) berlaku penuh.

Desain ini menerjemahkan requirements menjadi arsitektur teknis Godot 4.8 (Forward+, Vulkan, Jolt) yang dapat dikerjakan bertahap. Bahasa dokumen Bahasa Indonesia; identifier tetap Inggris, sesuai konvensi proyek.

## Kondisi Saat Ini (baseline)

Diverifikasi terhadap repo:

- **Script builder:** `scripts/zone_3_house.gd` — `_ready()` memanggil `WorldLook.apply_indoor`, memasang material lantai, `_tune_indoor_lights()`, lalu `_build_zone_3_dollhouse()` yang menata dinding `add_trimmed_wall` (tinggi 3.2 m), karpet, ubin dapur, dan perabot LevelPropKit.
- **Scene:** `scenes/zone_3_house.tscn` — `WorldEnvironment` (Environment_indoor: BG_SKY `ProceduralSkyMaterial`, tonemap Filmic/mode 2, SSAO off, glow tipis), 1 `DirectionalLight3D` (warna 1,0.894,0.71; energi 1.12; shadow on; max distance 42), `IndoorLights` berisi **4 OmniLight3D** (LivingRoom, HallBranch, Kitchen, FinalRoom; y=8.5; range 24–26), `FloorBody/WoodFloorMesh` (BoxMesh 68×90), `LevelProps`, `Traps`, `Checkpoints`, `FinishBox`, HUD.
- **Pencahayaan:** `scripts/visual/world_look.gd` `get_indoor_environment()` hanya dipakai Zone 3 (ambient color 0.98,0.86,0.70 energi 0.48; Filmic; exposure 1.02; SSAO radius 1.2).
- **Perabot prosedural:** semua dari `scripts/level_prop_kit.gd` (`add_sofa`, `add_tv_stand`, `add_coffee_table`, `add_fridge`, `add_dining_set`, `add_bed`, `add_bookshelf`, `add_kitchen_counter_with_sink`, `add_indoor_window`, `add_floor_lamp`, `add_indoor_plant`, `add_ottoman`, `add_nightstand_with_lamp`, `add_wall_painting`, `add_patterned_rug`) — box/cylinder bertekstur, sebagian dengan `StaticBody3D`.
- **Shader interior:** `shaders/interior/wood_floor.gdshader`, `ceramic_tile.gdshader`, `rug_fabric.gdshader` (prosedural world-space).
- **Trap Zone 3 (16):** spray_bottle 5, office_chair 5, roomba 4, toaster 2. Koordinat & parameter per instance ada di `.tscn`.
- **FinishBox:** di (−1.2, 0.03, −55.8); `TrollApproachZone` silinder r 3.5; `GoalTouchZone` box 1.6×1.4×1.6; visual kardus BoxMesh + flap.
- **Bug terbuka:** `Final_Roomba` menabrak kucing di kardus setelah menang (PROJECT_KNOWLEDGE §15 butir 1).
- **Collider dinding:** 3.2 m. Collider lantai BoxShape 68×1×90.

## Architecture

### Lapisan dan tanggung jawab

```
Sesi rencana (TIDAK menyentuh game)
  └─ docs/RENCANA_ZONE_3.md            deliverable keputusan (Bahasa Indonesia)

Implementasi nanti (di luar sesi ini, per tahap):
  WorldLook (environment + preset)     SDFGI/fog/tonemap/SSAO/SSIL per preset
  QualityPreset (baru, usulan)         deteksi GPU → terapkan Fitur_Mahal on/off
  zone_3_house.gd (builder)            memanggil arsitektur + perabot + reflection probe
  LevelPropKit (perluasan)             loader asset eksternal + fallback prosedural
  AssetLoader (pola baru, usulan)      load_or_fallback(path, builder_callable)
  scenes/traps/*                       visual trap (mesh/partikel) TANPA ubah hitbox/timing
```

Prinsip arsitektur:

1. **Visual-only boundary.** Semua perubahan masuk ke jalur visual (mesh, material, cahaya, partikel). Node yang memuat `CollisionShape3D` gameplay (trap hitbox, FinishBox zone, dinding collider, lantai) tidak digeser. Penyesuaian collider furnitur diperbolehkan terbatas (Req 5.2) dan selalu diikuti Bot_Playtest.
2. **Preset sebagai konfigurasi, bukan cabang kode tersebar.** Satu titik (`QualityPreset`) memilih Fitur_Mahal; preset tinggi tidak pernah diturunkan untuk preset fallback (Req 7.4).
3. **Degradasi anggun.** Setiap objek berbasis file eksternal melewati `load_or_fallback`; bila file hilang, versi prosedural LevelPropKit dipakai (Req 8.4, PROJECT_KNOWLEDGE §2 butir 8).
4. **Zona terisolasi.** `get_indoor_environment()` hanya dipakai Zone 3, sehingga perubahan environment tidak merembes ke Zone 1–2.

### Diagram alur environment per preset

```
_ready() Zone3
  → QualityPreset.detect()            → {HIGH | FALLBACK}
  → WorldLook.apply_indoor(env, sun, preset)
        HIGH     : SDFGI on (use_occlusion, read_sky_light off), Volumetric Fog on, SSAO+SSIL on, ReflectionProbe/room, Filmic, eksposur tetap
        FALLBACK : SDFGI off, Fog off (god-ray cone mesh/billboard), fake bounce OmniLight, SSAO low, SSIL off, 1 ReflectionProbe, Filmic, eksposur tetap
  → build arsitektur (plafon box 8 m + atap shadow-only, header pintu 6.3–8 m, wainscoting + chair rail, skirting, outlet, crown molding)
  → build/perabot (asset eksternal → fallback prosedural)
  → build cahaya (pendant/chandelier, DirectionalLight god ray dari jendela)
```

## Components and Interfaces

### 1. `QualityPreset` (usulan, static; bukan autoload agar `project.godot` tidak berubah)

```gdscript
# Memilih preset berdasar GPU; dipanggil sekali di _ready() Zone 3.
enum Preset { HIGH, FALLBACK }

static func detect() -> Preset:
    var name := RenderingServer.get_video_adapter_name().to_lower()
    # NVIDIA → HIGH; Intel/Iris/UHD → FALLBACK. Default aman = FALLBACK.
    if name.contains("nvidia") or name.contains("geforce") or name.contains("rtx"):
        return Preset.HIGH
    return Preset.FALLBACK

static func apply(env: Environment, sun: DirectionalLight3D, p: Preset) -> void:
    # Mengatur sdfgi_enabled, volumetric_fog_enabled, ssao, ssil sesuai preset.
    ...
```

Kontrak: tidak menyentuh fisika; hanya properti `Environment` dan `DirectionalLight3D`. Renderer tetap Vulkan (tidak menulis section `[rendering]` driver D3D12).

### 2. `WorldLook.apply_indoor(env, sun, preset)` (perluasan)

Menambah parameter preset. Preset HIGH mengaktifkan SDFGI, volumetric fog untuk god rays, SSAO + SSIL. SDFGI dipilih karena geometri Zone 3 dibangun saat runtime oleh builder; LightmapGI/VoxelGI butuh bake editor atas geometri statis tersimpan di scene (opsi hanya bila builder dipindah ke scene ter-bake, keputusan user). Anti-bocor: `sdfgi_use_occlusion = true`, `sdfgi_read_sky_light = false`, dinding 0.7 m, plafon box ≥ 0.4 m, atap shadow-only. Ambient bersumber warna, bukan sky. Eksposur tetap per preset (tanpa auto exposure), disetel agar luminans kucing di spawn Zone 3 setara akhir Zone 2 (±15%) di kedua preset. Preset FALLBACK mematikan Fitur*Mahal dan mengandalkan ambient + OmniLight + \_fake bounce* (2–3 OmniLight hangat tanpa bayangan di dekat kolam sinar matahari) + ReflectionProbe + mesh/billboard cone sebagai pengganti god ray. Tonemap tetap **Filmic** agar konsisten dengan Zone 1–2 (migrasi ke AgX/ACES = keputusan user karena harus menyentuh semua zona).

### 3. `zone_3_house.gd` builder (perluasan bertahap)

Fungsi baru (usulan, visual-only), dipanggil dari `_build_zone_3_dollhouse()`:

- `_build_ceiling_and_highwalls()` — plafon box tebal y≈8 m + atap `SHADOWS_ONLY` di atas seluruh denah + perluasan `add_trimmed_wall` menjadi dua lapis: collider 0–3.2 m (tetap) + `Dinding_Visual` non-kolisi 3.2–8 m setebal collider. Header di atas setiap pintu mulai 6.3 m (kusen nyata 2.1 m × 3), bukan 3.2 m, agar pintu terbaca raksasa. Semua `cast_shadow` ON sejak Tahap 1. Trim atas yang ada tetap di 3.2 m sebagai chair rail.
- `_build_crown_and_baseboard()` — detail dipusatkan setinggi mata kucing (kamera y ≈ 0.3–3.4 m, FOV vertikal 58°): wainscoting di bawah chair rail, skirting ±0.35 m, outlet (pelat ±0.24×0.36 m di y ≈ 0.9 m), decal bayangan kontak di bawah perabot; crown molding sederhana di plafon.
- `_place_reflection_probes()` — satu `ReflectionProbe` (interior, update ONCE) per ruangan.
- `_place_ceiling_lights()` — pendant/chandelier tergantung dari plafon di tiap ruangan.

### 4. `LevelPropKit.load_or_fallback(path, fallback_builder)` (pola baru)

```gdscript
static func load_or_fallback(glb_path: String, fallback: Callable) -> Node3D:
    if ResourceLoader.exists(glb_path):
        var packed := load(glb_path)
        if packed is PackedScene:
            return (packed as PackedScene).instantiate()
    return fallback.call()   # mis. add_sofa(...) prosedural yang sudah ada
```

Kontrak: tidak pernah melempar; selalu mengembalikan `Node3D`. Objek dekorasi tanpa collider; objek dengan collider memakai shape yang mengikuti mesh baru dan harus lolos Bot_Playtest.

### 5. Visual trap (per scene, TANPA ubah hitbox/timing)

- **Office chair** (`office_chair_trap`): tambah 5 roda (caster) berputar + telegraph (kursi berderit/bergetar sebelum meluncur). Hitbox `CylinderShape3D` (h 1.4, r 0.68) dan `slide_speed/slide_distance/spin_speed/reset_delay` TETAP.
- **Spray bottle** (`spray_bottle_trap`): ganti lempeng air datar `MistCone` + CPUParticles menjadi `GPUParticles3D` mist cone (butiran terlihat dari samping & belakang) + decal basah di lantai. `SprayArea` (BoxShape 7.6×1.4×2.1) dan `push_strength/spray_duration/cooldown_time` TETAP. Model botol: Poly Haven `multi_cleaner_bottle` (fallback: botol prosedural saat ini).
- **Roomba** (`roomba_trap`): LED status (sudah ada `_led_mat` berdenyut) diperjelas, sikat berputar di bawah, cone deteksi visual (billboard transparan) selaras `DetectZone` (silinder r 10.2) — murni visual, tidak mengubah deteksi. Hitbox TETAP.
- **Toaster** (`toaster_trap`): glow merah elemen pemanas, roti "meloncat" saat telegraph, bodi memantul (sudah ada). Roti `BoxMesh` + `toast_speed/fire_interval/toast_lifetime` dan `TopHazardZone` TETAP.

Bahasa bahaya bersama lewat helper `DangerLook` (`scripts/traps/danger_look.gd`): merah jenuh emissive pada bagian mematikan (oranye dihindari karena menyatu dengan kayu dan cahaya sore; dekorasi dilarang merah jenuh), teal/biru pastel untuk pijakan aman, telegraph seragam (emissive berdenyut makin cepat + gerak antisipasi) di dalam jendela waktu yang ada, dan cue audio telegraph/aktif (`AudioStreamPlayer3D`, SFX CC0). Dalam ±2 m dari lintasan trap tekstur lantai berkontras albedo rendah. Office chair, roomba, toaster memakai model Blender custom ber-bevel + material PBR ambientCG agar setara furnitur foto-scan; versi prosedural jadi fallback. Keterbacaan dicek dari screenshot berwarna dan grayscale.

### 6. Kardus finish (`finish_box.tscn`, visual-only)

Kardus sebagai "rumah kecil" kucing: tekstur kardus PBR, flap terbuka, label tulisan tangan + jejak kaki, selimut/bantal dan bola benang di dalam (tanpa collider), OmniLight isi kecil tanpa bayangan. Hanya **satu** key light (kolam sinar matahari ruang akhir + `SpotLight3D` lebar, task 7.4); kardus terlihat dari ambang pintu ruang akhir dan menjadi titik paling terang. Tidak menggeser `FinishBox` (−1.2,0.03,−55.8), `TrollApproachZone`, `GoalTouchZone`, atau offset troll.

## Data Models

### Manifes aset (dicatat di RENCANA_ZONE_3.md dan CREDITS.md)

```
AssetEntry {
    nama: String            # mis. "Sofa 03"
    id: String              # mis. "sofa_03"
    sumber_url: String      # https://polyhaven.com/a/sofa_03
    lisensi: String         # CC0 | CC BY 4.0 | ...
    dipakai_sebagai: String # sofa ruang tamu
    path_lokal: String      # assets/interior/...
    fallback: String        # LevelPropKit.add_sofa(...)
}
```

### Konfigurasi preset

```
QualityPresetConfig {
    nama: "HIGH" | "FALLBACK"
    sdfgi: bool
    volumetric_fog: bool
    lightmap_baking: bool
    ssao: bool
    ssil: bool
    reflection_probes: int
    target_fps: int
    resolusi_acuan: "1920x1080" | "1280x720"
}
```

### Dinding (dua lapis)

```
WallLayer {
    collider:  { tinggi: 3.2 m, tebal: 0.7 m, collision: true }                 # TETAP
    visual:    { tinggi: 3.2–8.0 m, tebal: 0.7 m, collision: false, shadow: on } # baru, Dinding_Visual
    header:    { tinggi: 6.3–8.0 m, collision: false, shadow: on }              # di atas tiap pintu
    ceiling:   { y: 8.0 m, tebal: >= 0.4 m, shadow: on } + roof { shadows_only }
}
```

## Error Handling

- **File asset hilang saat runtime:** `load_or_fallback` memilih jalur prosedural; scene tetap berjalan tanpa `SCRIPT ERROR`/`SHADER ERROR` (PROJECT_KNOWLEDGE §2 butir 8, §17 butir 2).
- **GPU tidak dikenali:** `QualityPreset.detect()` default ke FALLBACK (aman untuk Iris Xe).
- **Skala non-uniform pada node ber-shape:** dilarang (jebakan Jolt, PROJECT_KNOWLEDGE §14). Squash/efek diterapkan ke anak visual, bukan node collider.
- **Dinding visual dianggap penghalang:** `Dinding_Visual` tanpa collision; gameplay tetap memakai collider 3.2 m. MultiMesh/visual tidak diandalkan sebagai penghalang.
- **Regresi jalur akibat collider furnitur:** setiap perubahan collider wajib diikuti Bot_Playtest spawn→FinishBox sebelum dianggap selesai (Req 5.3).
- **Verifikasi tanpa commit:** sesi hanya menulis `docs/RENCANA_ZONE_3.md`; `git status` diperiksa, tidak ada add/commit/push.

## Correctness Properties

_Properti adalah karakteristik yang harus berlaku untuk semua eksekusi valid sistem — pernyataan formal tentang apa yang harus dilakukan sistem, jembatan antara spesifikasi dan verifikasi. Properti berikut adalah kriteria verifikasi untuk tahap implementasi; pada sesi rencana, dokumen menetapkan metode verifikasinya._

### Property 1: Tidak ada langit terlihat di jalur pemain

Untuk setiap titik kamera pada daftar titik kamera di sepanjang jalur pemain Zone 3, hasil render tidak memuat piksel latar langit (tidak ada ray kamera yang menembus ke background sky).

**Validates: Requirements 4.1, 4.4**

### Property 2: Elemen gameplay tidak berubah

Untuk setiap Elemen_Gameplay_Tetap (jalur, 16 posisi Trap, checkpoint, FinishBox, path pivot kucing), posisi dan jumlah setelah peningkatan visual sama persis dengan baseline.

**Validates: Requirements 5.1**

### Property 3: Jalur tetap dapat diselesaikan setelah perubahan collider

Untuk setiap perubahan collider furnitur, Bot_Playtest menyelesaikan Zone 3 dari spawn hingga FinishBox tanpa macet.

**Validates: Requirements 5.3**

### Property 4: Hitbox dan timing trap invarian

Untuk setiap Trap (office chair, spray bottle, roomba, toaster), ukuran dan posisi shape hitbox serta seluruh parameter timing/kecepatan setelah perubahan visual sama persis dengan baseline.

**Validates: Requirements 6.1**

### Property 5: Kardus finish selaras dengan FinishBox

Untuk setiap perubahan visual kardus finish, posisi dan ukuran `FinishBox`, `TrollApproachZone`, dan `GoalTouchZone` tetap sama dengan baseline.

**Validates: Requirements 6.3**

### Property 6: Degradasi anggun saat aset hilang

Untuk setiap objek berbasis file asset eksternal, bila file tidak ditemukan saat runtime, pembangun memilih Fallback_Prosedural dan scene berjalan tanpa `SCRIPT ERROR`/`SHADER ERROR`.

**Validates: Requirements 8.4**

## Testing Strategy

**Pendekatan ganda.** Properti di atas diverifikasi lewat kombinasi:

- **Property test / harness terotomasi (saat implementasi):**
  - Property 1: harness capture (`d:\tmp\paws_tools`) merender daftar titik kamera `fresh:true` pada pitch −16° dan +6° (batas atas clamp kamera); cek buffer latar tidak memuat sky. Minimal mencakup spawn, kedua checkpoint, tiap ambang pintu, dan FinishBox.
  - Property 2 & 4 & 5: snapshot numerik posisi/jumlah/shape sebelum-sesudah dari `.tscn` (diff nilai), bukan input acak — invarian dibandingkan langsung.
  - Property 3: Bot_Playtest (`playtest.gd`) spawn→FinishBox setelah tiap perubahan collider.
  - Property 6: hapus/sembunyikan sementara file GLB, jalankan `--headless --import` + load scene, pastikan tanpa error.
- **Unit/contoh & integrasi:**
  - FPS per preset diukur (integrasi, bukan properti): HIGH di GPU NVIDIA 1080p; FALLBACK di Iris Xe 720p.
  - Keterbacaan trap & efek spray dua sudut: screenshot manual (subjektif, bukan properti).
  - Kelengkapan dokumen (Req 1, 2, 3, 7, 8): checklist terhadap `docs/RENCANA_ZONE_3.md`.

Konfigurasi property test (saat diimplementasikan sebagai tes kode): minimal 100 iterasi untuk properti yang bergenerator; properti invarian 2/4/5 bersifat perbandingan baseline (satu kali). Tag: **Feature: zone-3-interior-upgrade, Property {n}: {teks}**.

Catatan: mayoritas acceptance criteria sesi ini bersifat kelengkapan dokumen (EXAMPLE) dan diverifikasi lewat checklist, bukan property-based testing. Hanya enam properti di atas yang bermakna sebagai invarian/ketahanan universal untuk tahap implementasi.
