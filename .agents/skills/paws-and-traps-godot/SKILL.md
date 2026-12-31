---
name: paws-and-traps-godot
description: >-
  Project-specific game design, trap rhythm, level blockout, visual polish, and
  Godot 4.8 verification workflow for PAWS & TRAPS (Troll Cat Adventure).
  Activate whenever creating or editing zones, traps, player mechanics, cameras,
  visuals, shaders, or playtest checks in this repository.
---

# PAWS & TRAPS — Godot 4.8 Development Skill

Panduan eksekusi standar agar seluruh zona, trap, visual, dan kualitas teknis **PAWS & TRAPS** konsisten setinggi standar **Zona 1 (5 Babak)**.

## 1. Sumber Kebenaran & Aturan Emas

Sebelum mengubah kode atau scene, selalu cek `git status` dan `git log --oneline -3`. Urutan sumber kebenaran bila ada konflik: **kode & scene di repo** → `docs/BRIEF_GAMEPLAY_TRAP.md` → `docs/PROJECT_KNOWLEDGE.md`.

Aturan yang **tidak boleh dilanggar** tanpa izin eksplisit user:
1. **Renderer Vulkan (Forward+)** — jangan kembalikan ke D3D12 (memicu hang di Intel Iris Xe).
2. **Jangan turunkan kualitas render** (SSAO, shadow split, fog, glow, kepadatan rumput/dekor tetap terjaga).
3. **Path pivot kucing terkunci:** `VisualRoot`, `BodyPivot`, `HeadPivot`, `TailPivot`, `LegFL`, `LegFR`, `LegBL`, `LegBR`.
4. **Kamera POV gaya *Stray* terkunci:** jarak `2.7 m`, pitch `-12°`, spring arm bola `r = 0.16` (hanya tabrakan kamera yang boleh diperbaiki; dilarang auto-framing/shake berlebihan).
5. **Kontrol & skill terkunci:**
   - Jalan `WASD`: `3.8 m/s` | Sprint tahan `Shift`: `5.2 m/s` (stamina `3.5s`, lockout `25%`)
   - **Meong Pancingan `F`**: radius `5 m`, cooldown `8s`, memancing 1 trap
   - **Panjat `E`**: hanya untuk objek grup `climbable` | Lompat `Space` | `ESC` ke Main Menu
   - Tanpa bar stamina teks; gunakan lingkaran HUD + kelelahan diegetik (napas, telinga turun, lidah, lonceng, vignette).
6. **Fallback prosedural wajib ada** jika aset `.glb`/eksternal tidak ditemukan.
7. **Bahasa & format:** komentar & dokumen Bahasa Indonesia, identifier kode Inggris, LF / UTF-8 tanpa BOM.
8. **Git:** jangan `git add`, `commit`, atau `push` kecuali user meminta secara eksplisit.

---

## 2. Standar Desain Trap (`TrapRhythm`)

Filosofi inti: *"Kota, taman, dan rumah ramah ke semua orang, kecuali ke satu kucing kecil."* Pemain menang dengan **membaca tipuan dan lolos**, bukan mengalahkan trap.

Setiap trap baru atau revisi trap **wajib** memenuhi kontrak berikut (detail checklist di [references/trap-rhythm-checklist.md](./references/trap-rhythm-checklist.md)):
1. **Ritme 5 Fase:** `Umpan` → `Tell` (diegetik khas benda, **tanpa tanda seru universal**) → `Wind-up` (**minimal `0.7s`** via `TrapRhythm.MIN_WINDUP`) → `Commit` (**hitbox tidak lebih besar dari visual**) → `Recovery` (jendela lewat sempit atau *fake recovery* dengan serangan susulan).
2. **Satu Kebohongan Unik + Dekorasi Kembar:** Sediakan mode `decor_only = true` agar objek kembar non-trap ikut menyamarkan bahaya.
3. **Reaksi Meong (`lure_mode`):** Tentukan perilaku per instance — `ATTACK` (terpancing langsung), `IGNORE` (pura-pura tuli dengan gerak kecil khas), atau `LATE` (diam lalu menyerang terlambat).
4. **Prediksi & Reset:** Gunakan `TrapRhythm.predict_player_pos` untuk trap berproyektil/intersep, dan pastikan trap ikut **reset saat respawn** serta **beku saat menang**.
5. **Tingkat Kesulitan Adil:** Lari lurus tanpa baca *tell* harus berisiko mati; jalan sambil membaca *tell* harus bisa lolos; selalu ada **minimal 1 jalur aman yang terlihat**; kombo maksimal 2 trap berurutan dengan jeda `≥ 0.6s`.

---

## 3. Standar Level Design & Visual

- **Batas Jujur:** Gunakan dinding/fasad/pagar tampak (`≥ 3 m`, collider = visual). Hindari *invisible wall* melayang di tengah jalur.
- **Ikan (`FishPickup`) = Jalur Risiko & Umpan Troll:** Letakkan ikan di halaman saku buntu, atap mobil (`climbable`), atau jalur risiko untuk memberi insentif eksplorasi.
- **Sebab-Akibat Antar Benda:** Bila cocok, rancang interaksi lucu antar trap/lingkungan (seperti Meong → Si Manis → tong menutup kotak surat, atau alarm mobil → Emak melempar sandal).
- **Kualitas Visual Spesifik (Bukan "Make It Realistic"):** Gunakan teknik render terukur — *procedural noise*, *normal mapping*, *roughness map*, *ambient occlusion*, *soft directional shadows* (sore hangat oranye), *fresnel rim light* agar kucing hitam selalu terbaca di bayangan, *emissive bloom* lembut, dan *ACES filmic tone mapping*.
- **Target Tema Tiap Zona:**
  - **Zona 1 (Jalanan):** Benda kota iseng & sok sibuk (5 babak + Perang Sandal).
  - **Zona 2 (Taman Mansion):** Pohon & tanaman pendendam (Pohon Tumbang, Akar Nongol, Durian Jatuh, Pohon Apel, Timun Kaget non-fatal, Semak Rahang, Topiari Anjing, Jembatan Putri Malu, Sprinkler, air = mati, gag Beringin Tua, 4 checkpoint).
  - **Zona 3 (Rumah Raksasa):** Perabot iri (Sofa Penelan, Laci Penjegal, Pintu Kulkas, kursi kantor, botol semprot, roomba, toaster, bos **Roomba Raja** membawa kardus).

---

## 4. Catatan Teknis Godot 4.8 (Anti-Bug)

- `Transform3D` di `.tscn` ditulis **row-major** (`xx, xy, xz, yx, yy, yz, zx, zy, zz, ox, oy, oz`).
- Selalu beri tipe eksplisit (`var x: float = ...` atau `Array[float]`) saat mengambil elemen dari array literal agar tidak memicu *GDScript parser type inference error*.
- `CylinderMesh` menggunakan `cap_top = false` / `cap_bottom = false` (bukan `open_ended`).
- `ShaderMaterial` pada `MultiMeshInstance3D` dipasang lewat `material_override` agar render konsisten.
- Folder non-aset (`tools/`, `docs/`, `.agents/`) wajib memiliki `.gdignore` agar tidak diimpor Godot.

---

## 5. Prosedur Verifikasi Wajib

Setelah setiap perubahan scene, script, atau shader:
1. Jalankan Godot **selalu dengan batas waktu (timeout)** lewat Godot MCP (`run_project` → `get_debug_output` → `stop_project`) pada `main_menu.tscn` dan seluruh zona yang disentuh.
2. Pastikan **0 `SCRIPT ERROR` dan 0 `SHADER ERROR`**.
3. Jika melakukan uji visual/screenshot otomatis, hapus skrip sementara setelah selesai agar repo tetap bersih.
4. Laporkan ringkas hasil perubahan dan keputusan desain yang perlu persetujuan user.
