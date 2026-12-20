# Requirements Document

## Introduction

Fitur ini menghasilkan dokumen rencana `docs/RENCANA_ZONE_3.md` untuk peningkatan visual interior Zone 3 (rumah) di proyek Godot "Paws and Traps". Sesi ini hanya menghasilkan rencana. File game (`scripts/`, `scenes/`, `assets/`, `project.godot`) tidak diubah dan tidak ada operasi git add/commit/push.

Keputusan hasil clarify yang menjadi dasar rencana:
- Gaya semi-realistis PBR hangat (kayu, plester, kain, keramik) dengan proporsi furnitur sedikit dilebihkan agar menyatu dengan kucing semi-realistis dan alam stylized Zone 1–2. Trap tetap mudah dibaca.
- Cahaya sore keemasan lanjutan Zone 2: sinar matahari miring lewat jendela besar dan pintu teras, debu di berkas cahaya, lampu rumah menyala lembut.
- Langit diganti plafon tinggi dan dinding visual setinggi kurang lebih 8 m. Collider dinding tetap 3,2 m.
- Penyesuaian kecil collider furnitur diperbolehkan, lalu dites ulang dengan bot playtest. Jalur, posisi 16 trap, checkpoint, dan FinishBox tetap.
- Aturan `docs/PROJECT_KNOWLEDGE.md` berlaku.

## Glossary

- **Rencana_Zone_3**: Dokumen `docs/RENCANA_ZONE_3.md` yang menjadi deliverable sesi ini.
- **Zone_3**: Level rumah yang diimplementasikan oleh `scripts/zone_3_house.gd` dan `scenes/zone_3_house.tscn`.
- **Item_Prioritas**: Salah satu dari sepuluh area kerja berurutan: (1) langit tanpa plafon, (2) arsitektur dan pencahayaan interior, (3) furnitur, (4) dapur, (5) ruang akhir, (6) kardus finish, (7) visual office chair, (8) spray bottle, (9) roomba, (10) toaster.
- **Trap**: Rintangan Zone_3 berjumlah 16: office chair 5, spray bottle 5, roomba 4, toaster 2.
- **Elemen_Gameplay_Tetap**: Jalur pemain, posisi 16 Trap, checkpoint, FinishBox, dan path pivot kucing.
- **Collider_Dinding**: Collider dinding Zone_3 setinggi 3,2 m.
- **Dinding_Visual**: Geometri dinding non-kolisi setinggi kurang lebih 8 m, termasuk kusen/dinding di atas pintu.
- **Preset_Kualitas**: Konfigurasi grafis bernama, minimal satu untuk GPU NVIDIA yang lebih kuat dan satu fallback untuk Intel Iris Xe.
- **Fitur_Mahal**: SDFGI, VoxelGI, lightmap baking, dan volumetric fog.
- **Fallback_Prosedural**: Geometri atau material prosedural yang dipakai saat file asset eksternal tidak ditemukan.
- **Bot_Playtest**: Bot otomatis proyek yang memainkan Zone_3 untuk memverifikasi jalur dan collider.
- **CREDITS**: File `CREDITS.md` yang mencatat sumber dan lisensi setiap asset.

## Requirements

### Requirement 1: Lingkup dan batasan sesi

**User Story:** Sebagai pengembang, saya ingin sesi ini hanya menghasilkan rencana, agar game tidak berubah sebelum rencana disetujui.

#### Acceptance Criteria

1. THE Rencana_Zone_3 SHALL tersimpan di path `docs/RENCANA_ZONE_3.md` dan ditulis dalam Bahasa Indonesia.
2. WHEN sesi selesai, THE Rencana_Zone_3 SHALL menjadi satu-satunya file baru di luar `.kiro/`, dengan `git status` hanya menunjukkan `docs/RENCANA_ZONE_3.md` dan file `.kiro/specs/zone-3-interior-upgrade/` sebagai perubahan dari sesi ini.
3. WHEN sesi selesai, THE Rencana_Zone_3 SHALL berstatus untracked atau modified tanpa commit baru, tanpa entri staging, dan tanpa push yang dibuat oleh sesi ini.
4. THE Rencana_Zone_3 SHALL memuat bagian "Kondisi Saat Ini" yang mencatat `scripts/zone_3_house.gd`, `scenes/zone_3_house.tscn`, furnitur kotak prosedural LevelPropKit, 4 OmniLight dan 1 DirectionalLight, shader `wood_floor`, `ceramic_tile`, `rug_fabric`, serta jumlah Trap per jenis.

### Requirement 2: Struktur rencana per Item_Prioritas

**User Story:** Sebagai pengembang, saya ingin setiap area kerja punya keputusan yang jelas, agar implementasi bisa dikerjakan bertahap sesuai prioritas.

#### Acceptance Criteria

1. THE Rencana_Zone_3 SHALL memuat sepuluh Item_Prioritas dengan urutan sama seperti di Glossary.
2. THE Rencana_Zone_3 SHALL mencantumkan untuk setiap Item_Prioritas: keputusan visual, pendekatan produksi (asset eksternal, model Blender custom, shader, atau prosedural), node atau file yang terdampak, Fallback_Prosedural, dan kriteria selesai yang dapat diverifikasi.
3. THE Rencana_Zone_3 SHALL menandai setiap Item_Prioritas yang menyentuh collider dan menyebutkan uji Bot_Playtest yang wajib dijalankan setelah perubahan.

### Requirement 3: Arah visual dan pencahayaan

**User Story:** Sebagai pemain, saya ingin interior rumah terasa hangat dan menyambung dari Zone 2, agar transisi antar zona terasa wajar.

#### Acceptance Criteria

1. THE Rencana_Zone_3 SHALL menetapkan gaya semi-realistis PBR hangat dengan daftar material kayu, plester, kain, dan keramik beserta sumber asset tiap material.
2. THE Rencana_Zone_3 SHALL menetapkan faktor pembesaran proporsi furnitur sebagai angka atau rentang angka terhadap skala nyata.
3. THE Rencana_Zone_3 SHALL menetapkan setup cahaya sore keemasan yang mencakup arah dan warna DirectionalLight, posisi jendela besar dan pintu teras sebagai jalur sinar, efek debu di berkas cahaya, dan peran lampu rumah.
4. THE Rencana_Zone_3 SHALL menetapkan aturan keterbacaan Trap, berupa kontras warna atau bentuk Trap terhadap latar interior yang dapat diperiksa dari screenshot.

### Requirement 4: Plafon dan dinding visual

**User Story:** Sebagai pemain, saya ingin tidak melihat langit terbuka di dalam rumah, agar ruangan terasa seperti interior sungguhan.

#### Acceptance Criteria

1. THE Rencana_Zone_3 SHALL menetapkan plafon tinggi dan Dinding_Visual setinggi kurang lebih 8 m yang menutup seluruh pandangan langit dari posisi kamera gameplay.
2. THE Rencana_Zone_3 SHALL menyatakan bahwa Collider_Dinding tetap 3,2 m dan Dinding_Visual tidak memiliki collision.
3. THE Rencana_Zone_3 SHALL menetapkan pengisian ruang di atas setiap pintu dengan kusen atau Dinding_Visual.
4. THE Rencana_Zone_3 SHALL menetapkan metode verifikasi tidak adanya langit yang terlihat, berupa daftar titik kamera di sepanjang jalur pemain untuk pengambilan screenshot.

### Requirement 5: Collision dan elemen gameplay

**User Story:** Sebagai pemain, saya ingin jalur dan rintangan tetap sama, agar tingkat kesulitan tidak berubah akibat peningkatan visual.

#### Acceptance Criteria

1. THE Rencana_Zone_3 SHALL menyatakan bahwa Elemen_Gameplay_Tetap tidak berubah posisi maupun jumlah.
2. THE Rencana_Zone_3 SHALL membatasi penyesuaian collider furnitur pada bentuk yang mengikuti mesh baru, seperti sofa berlengan dan meja berkaki terbuka, dan mencantumkan setiap collider yang akan disesuaikan.
3. WHEN collider furnitur diubah, THE Rencana_Zone_3 SHALL mewajibkan Bot_Playtest menyelesaikan Zone_3 dari spawn hingga FinishBox sebelum perubahan dianggap selesai.
4. THE Rencana_Zone_3 SHALL mencatat bug "kucing mati setelah menang" (Final_Roomba menabrak kucing di kardus) sebagai keputusan user yang tidak diperbaiki tanpa izin.

### Requirement 6: Visual Trap

**User Story:** Sebagai pemain, saya ingin Trap terlihat meyakinkan namun tetap jelas, agar saya bisa membaca bahaya dengan cepat.

#### Acceptance Criteria

1. THE Rencana_Zone_3 SHALL menetapkan desain visual untuk office chair, spray bottle, roomba, dan toaster tanpa mengubah hitbox atau timing Trap.
2. THE Rencana_Zone_3 SHALL menetapkan pengganti efek semprotan spray bottle yang saat ini tampak seperti lempeng air datar, berupa efek partikel atau mesh kerucut volumetrik dengan butiran yang terlihat dari samping dan dari belakang kucing.
3. THE Rencana_Zone_3 SHALL menetapkan desain kardus finish yang tetap selaras dengan posisi dan ukuran FinishBox.

### Requirement 7: Preset kualitas dan performa

**User Story:** Sebagai pemain dengan GPU yang berbeda, saya ingin Zone 3 tetap berjalan, agar kualitas tinggi di NVIDIA tidak membuat Intel Iris Xe tidak dapat dimainkan.

#### Acceptance Criteria

1. THE Rencana_Zone_3 SHALL menetapkan Preset_Kualitas untuk GPU NVIDIA dan untuk Intel Iris Xe beserta status aktif atau nonaktif setiap Fitur_Mahal di tiap preset.
2. THE Rencana_Zone_3 SHALL menetapkan target frame rate dalam angka FPS untuk setiap Preset_Kualitas.
3. THE Rencana_Zone_3 SHALL menyatakan penggunaan renderer Vulkan dan tidak menggunakan D3D12, sesuai `docs/PROJECT_KNOWLEDGE.md`.
4. THE Rencana_Zone_3 SHALL menyatakan bahwa kualitas visual preset NVIDIA tidak diturunkan untuk mengakomodasi Intel Iris Xe.

### Requirement 8: Asset, lisensi, dan fallback

**User Story:** Sebagai pengembang, saya ingin semua asset legal dan tercatat, agar proyek aman didistribusikan.

#### Acceptance Criteria

1. THE Rencana_Zone_3 SHALL mencantumkan daftar asset kandidat dengan nama, sumber URL, dan lisensi untuk setiap asset.
2. THE Rencana_Zone_3 SHALL memprioritaskan asset berlisensi CC0, dengan Poly Haven dan ambientCG sebagai sumber utama material.
3. THE Rencana_Zone_3 SHALL mewajibkan entri CREDITS untuk setiap asset eksternal yang ditambahkan.
4. IF sebuah file asset eksternal tidak ditemukan saat runtime, THEN THE Rencana_Zone_3 SHALL menetapkan Fallback_Prosedural yang dipakai untuk objek tersebut.
