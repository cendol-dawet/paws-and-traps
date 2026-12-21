# Brief Gameplay & Trap — PAWS & TRAPS (keputusan final terkunci)

Dokumen ini membuka aturan emas #4 ("gameplay dibekukan") **hanya** untuk pekerjaan di tahap di bawah. Aturan emas lain tetap: kualitas grafis tidak turun, Vulkan, path pivot kucing tetap, fallback tanpa model eksternal, LF/UTF-8, agen tidak `git add/commit/push`. Visual trap Zone 3 hasil Tahap 4 dipertahankan.

## 1. Konsep final

**"Kota, taman, dan rumah itu ramah ke semua orang, kecuali ke satu kucing kecil."** Tiap benda berbohong bahwa ia biasa saja. Pemain menang dengan **membaca tipuan dan lolos**, bukan dengan mengalahkan benda. Trap tidak pernah kalah; ia boleh berkhianat lagi, berubah pola, atau menyerang susulan.

| Zona            | Tema                            | Kepribadian benda         |
| --------------- | ------------------------------- | ------------------------- |
| 1 Jalanan       | Benda kota membully kucing      | Iseng, sok sibuk          |
| 2 Taman mansion | Pohon & tanaman membenci kucing | Pendendam, sok anggun     |
| 3 Rumah raksasa | Perabot membenci kucing         | Iri karena kucing dimanja |

## 2. Keputusan final (terkunci)

- **Fitur Balas dihapus.** Tidak ada menerkam titik lemah, trap kalah permanen, jembatan hasil Balas, Insting Kucing, tanda seru universal, atau ikon peringatan yang sama di semua trap.
- **Skill kucing hanya dua**, masing-masing ber-cooldown dan tampil di HUD kiri bawah (abu-abu + sisa detik saat cooldown):
  - **Terkam** — `Shift` (gamepad X/RB). Dash pendek ±2 m untuk menghindar, menyeberang, mengambil jalur berisiko. Bukan serangan, tanpa i-frame, sekali di udara, cooldown 0,9 dtk.
  - **Meong Pancingan** — `F` (gamepad Y). `E`/`Q` sudah dipakai putar kamera, `Space` lompat. Kucing mengeong; trap dalam 9 m bereaksi. Cooldown 3 dtk.
- **Reaksi trap terhadap meong** (per instance, `lure_mode`): `ATTACK` terpancing langsung → pemain lewat saat recovery; `IGNORE` pura-pura tuli dengan gerak kecil khas benda; `LATE` diam dulu lalu menyerang terlambat. Trap dengan serangan susulan tetap menyerang susulan walau terpancing.
- **Collectible ikan**: di jalur berisiko dan sebagai umpan troll. Tidak ada hadiah dari mengalahkan trap.
- Durian menggantikan pohon jatuh (Z2). Timun non-fatal sebagai alat lonjakan (Z2). Jatuh ke air Z2 = mati, tepi air jelas, respawn cepat.
- Bos hanya **Roomba Raja** di Z3, dan bos itu juga tidak "dikalahkan" dengan serangan: pemain memancing dan mengakali polanya sampai kardus jatuh. Z2 ditutup **gag besar Beringin Tua**, bukan bos penuh.

## 3. Aturan trap

Ritme wajib: **Umpan → Tell → Wind-up → Commit → Recovery** (`scripts/traps/trap_rhythm.gd`).

| Fase       | Aturan                                                                                                                                                                                                                                                  |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Umpan      | Benda tampak ramah/berguna (ikan, cahaya hangat, genangan, karpet merah).                                                                                                                                                                               |
| Kebohongan | Tiap trap punya **satu kebohongan unik** (mobil "tidur", lampu "menerangi jalanmu", dst).                                                                                                                                                               |
| Tell       | **Diegetik dan khas tiap benda**: suara kecil, derit, getar, bocor, kedip lampu, bayangan, gerak mencurigakan. Tidak ada ikon/tanda universal. Boleh ada tell palsu, tapi ancaman nyata selalu punya tanda khas yang bisa dikenali setelah mati sekali. |
| Wind-up    | Ancaman nyata minimal **0,4 dtk**.                                                                                                                                                                                                                      |
| Commit     | Hitbox hanya aktif di fase ini, **tidak lebih besar dari visual**.                                                                                                                                                                                      |
| Recovery   | Hanya **jendela aman untuk lewat**. Trap tetap hidup, lalu reset.                                                                                                                                                                                       |

Kematian: kill cam ke trap yang puas + punchline, siluet kapur di titik mati, iris mata kucing, respawn di bawah ±2 dtk, bisa dilewati dengan Lompat/Terkam. Respawn aman: grace 1 dtk berkedip, trap dalam 14 m di-reset dan diblok 1 dtk. Menang: semua trap dibekukan, kucing tidak bisa mati lagi.

## 4. Roster trap per zona

**Zone 1 (selesai, Tahap A):**

| Trap                                               | Kebohongan                              | Tell khas                                                                                                             | Meong                                                                                                      |
| -------------------------------------------------- | --------------------------------------- | --------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| Mobil Alarm ×2                                     | "Mobil kosong tidur"                    | Lampu depan mengedip, lalu lampu mundur + BIP BIP; susulan: "klik" gagang pintu → pintu sopir terbanting              | Seg1 ATTACK, depan gerbang LATE                                                                            |
| Lampu Jalan ×2                                     | "Menerangi jalanmu"                     | Diam-diam menoleh ke kucing; ancaman nyata **berderit + berkedip cepat** (tipuan pertama Seg2 melengkung tanpa derit) | Seg2 ATTACK, lajur tipuan IGNORE                                                                           |
| Kotak Surat ×2                                     | "Cuma menerima surat"                   | Bendera naik-turun sendiri, decit engsel; susulan: bendera tersentak + decit                                          | Seg2 ATTACK, Seg3 LATE                                                                                     |
| Hidran ×2 (non-fatal)                              | "Cuma bocor sedikit"                    | Baut atas berputar sendiri, menggembung, gemuruh                                                                      | Combo got ATTACK, penjaga ikan IGNORE                                                                      |
| Tutup got ×3, tong sampah ×2 (lama, dipertahankan) | —                                       | Tutup berdenting/bergetar 0,4 dtk; tong mengintip & bergoyang 0,45 dtk                                                | Got tidak terpancing, tong ATTACK                                                                          |
| Gag gerbang mansion                                | Karpet merah, "SELAMAT DATANG", fanfare | Derit + gemetar                                                                                                       | Banting di depan muka → kucing menyelinap di sela jeruji (celah 0,5 m) → gerbang membuka lagi dengan sebal |

Pohon, pot, dan selang sudah dihapus dari Zone 1. Objek yang bisa dipanjat kini mengikuti visual (kap/atap mobil, dudukan bangku, bibir pot); pagar semak diberi batas tak terlihat di layer 2 agar kucing tidak kabur lewat atas.

**Zone 2 (Tahap B):** Pohon Tumbang, Akar Nongol, Durian Jatuh, Pohon Apel, Timun Kaget (non-fatal, lonjakan), Semak Rahang, Topiari Anjing, Jembatan Putri Malu (jatuh ke air = mati), Sprinkler pendorong; penutup: gag besar Beringin Tua. Dihapus: lawnmower, sky_drop_tree, wall_shoot_tree.

**Zone 3 (Tahap C):** Sofa Penelan, Laci Penjegal, Pintu Kulkas, kursi kantor ×2, botol semprot ×2 (kombo), roomba ×2, toaster ×2; penutup: Roomba Raja membawa kardus.

Setiap trap baru wajib mengisi kolom tabel di atas (kebohongan, tell khas, reaksi meong) sebelum dibuat.

## 5. Tahap eksekusi (satu sesi satu tahap)

- **Tahap A — Zone 1 vertical slice (selesai).** Kontrol responsif (coyote, buffer, lompat variabel, kontrol udara), Terkam, Meong Pancingan, kamera (pitch −20°, auto-recenter), kill cam + siluet kapur + iris, respawn aman, 4 checkpoint, fix panjat, fix mati setelah menang, TrapRhythm, 4 trap kota, gag gerbang, HUD ikan + skill.
- **Tahap B — Zone 2.** Roster §4 di atas TrapRhythm, tepi air jelas, gag Beringin Tua, 4 checkpoint.
- **Tahap C — Zone 3.** Roster §4, Roomba Raja + kardus, kartu menang dengan Deaths dan Ikan.

**Verifikasi tiap tahap:** import bersih; menu + zona FALLBACK tanpa SCRIPT/SHADER ERROR; zona lain tetap jalan; satu contact sheet momen Umpan, tell, Terkam, Meong, kematian, panjat, penutup zona. Maksimal dua ronde perbaikan gameplay per tahap.

## 6. Keputusan terbuka

Tidak ada. Bila ada usulan baru yang menyentuh §2, tanyakan user dulu.
