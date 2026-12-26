# Brief Eksekusi Gameplay & Trap — PAWS & TRAPS

Brief ini membuka aturan emas #4 `PROJECT_KNOWLEDGE.md` ("gameplay dibekukan") **hanya** untuk tahap di §7. Aturan emas lain tetap: kualitas grafis tidak turun (SSAO, 4 shadow split, rumput, fog, glow), Vulkan (bukan D3D12), path pivot kucing tetap, fallback tanpa model eksternal, LF/UTF-8 tanpa BOM, Godot selalu dengan timeout. Visual trap Zone 3 hasil Tahap 4 dipertahankan.

## 1. Konsep (final)

**"Kota, taman, dan rumah itu ramah ke semua orang, kecuali ke satu kucing kecil."** Tiap benda berbohong bahwa ia biasa saja. Pemain menang dengan **membaca tipuan dan lolos**, bukan mengalahkan benda. Trap tidak pernah kalah; ia boleh berkhianat lagi, berubah pola, atau menyerang susulan.

| Zona            | Tema                            | Kepribadian benda         |
| --------------- | ------------------------------- | ------------------------- |
| 1 Jalanan       | Benda kota membully kucing      | Iseng, sok sibuk          |
| 2 Taman mansion | Pohon & tanaman membenci kucing | Pendendam, sok anggun     |
| 3 Rumah raksasa | Perabot membenci kucing         | Iri karena kucing dimanja |

## 2. Keputusan final (terkunci, jangan diubah)

- **Tanpa Balas.** Tidak ada titik lemah, trap kalah permanen, jembatan hasil Balas, atau Insting Kucing.
- **Tanpa tanda seru universal** atau ikon peringatan yang sama di semua trap.
- **Skill hanya dua: Terkam dan Meong Pancingan** (nilai di §3).
- **Ritme wajib: Umpan → Tell → Wind-up → Commit → Recovery** (`scripts/traps/trap_rhythm.gd`).
- **Satu kebohongan unik tiap trap.**
- **Roster Zone 1/2/3** sesuai §5.
- **Bos hanya Roomba Raja** (Z3), tidak dikalahkan dengan serangan: pemain memancing dan mengakali polanya sampai kardus jatuh. Z2 ditutup gag besar Beringin Tua, bukan bos.
- **Ikan = jalur risiko** (dan umpan troll). Tidak ada hadiah dari mengalahkan trap.
- **Durian** menggantikan pohon jatuh (Z2). **Timun non-fatal**, alat lonjakan (Z2).
- **Air Zone 2 = mati**, tepi air jelas, respawn cepat.

Usulan baru yang menyentuh §2: tanya user dulu.

## 3. Skill (target uji tuning, terkunci)

Keduanya ber-cooldown dan tampil di HUD kiri bawah (abu-abu + sisa detik saat cooldown).

| Skill           | Tombol                 | Lama              | Target baru                                                                                   |
| --------------- | ---------------------- | ----------------- | --------------------------------------------------------------------------------------------- |
| Terkam          | `Shift` (gamepad X/RB) | ±2 m, cd 0,9 dtk  | **Jarak ~1,6 m, cooldown 2,5–3 dtk.** Dash menghindar/menyeberang, bukan serangan, tanpa i-frame, sekali di udara. |
| Meong Pancingan | `F` (gamepad Y)        | radius 9 m, cd 3 dtk | **Radius 5 m, cooldown 8 dtk.** Hanya memancing **satu** trap: yang terdekat atau yang searah hadap kucing. |

`E`/`Q` tetap putar kamera, `Space` lompat. Meong jadi keputusan mahal: salah pancing = 8 dtk tanpa bantuan.

Reaksi meong per instance (`lure_mode`): `ATTACK` terpancing langsung → lewat saat recovery; `IGNORE` pura-pura tuli dengan gerak kecil khas benda; `LATE` diam lalu menyerang terlambat. Trap dengan serangan susulan tetap menyusul walau terpancing.

## 4. Aturan trap

| Fase       | Aturan |
| ---------- | ------ |
| Umpan      | Benda tampak ramah/berguna (ikan, cahaya hangat, genangan, karpet merah). |
| Kebohongan | Satu kebohongan unik per trap (mobil "tidur", lampu "menerangi jalanmu"). |
| Tell       | Diegetik dan khas tiap benda: suara kecil, derit, getar, bocor, kedip, bayangan, gerak mencurigakan. Tell palsu boleh, tapi ancaman nyata selalu punya tanda khas yang terkenali setelah mati sekali. |
| Wind-up    | Ancaman nyata minimal **0,4 dtk**. |
| Commit     | Hitbox hanya aktif di fase ini, tidak lebih besar dari visual. |
| Recovery   | **Dipersingkat**: jendela lewat sempit tapi tetap bisa dilalui dengan jalan + Terkam. **Sebagian recovery palsu**: trap pura-pura selesai lalu serangan susulan (tell susulan tetap khas). Trap tetap hidup, lalu reset. |

**Frekuensi trap dirapatkan**: jarak antar-ancaman diperpendek sehingga pemain jarang berjalan tanpa keputusan; recovery satu trap boleh bertumpuk dengan tell trap berikutnya, asal tidak ada kombinasi yang mustahil dilewati.

Kematian: kill cam ke trap yang puas + punchline, siluet kapur di titik mati, iris mata kucing, respawn di bawah ±2 dtk, bisa dilewati dengan Lompat/Terkam. Respawn aman: grace 1 dtk berkedip, trap dalam 14 m di-reset dan diblok 1 dtk. Menang: semua trap dibekukan, kucing tidak bisa mati lagi.

## 5. Roster trap

**Zone 1 (Tahap A, sudah dibangun, wajib dimaksimalkan):**

| Trap | Kebohongan | Tell khas | Meong |
| ---- | ---------- | --------- | ----- |
| Mobil Alarm ×2 | "Mobil kosong tidur" | Lampu depan mengedip, lalu lampu mundur + BIP BIP; susulan: "klik" gagang pintu → pintu sopir terbanting | Seg1 ATTACK, depan gerbang LATE |
| Lampu Jalan ×2 | "Menerangi jalanmu" | Diam-diam menoleh; ancaman nyata berderit + berkedip cepat (tipuan pertama Seg2 melengkung tanpa derit) | Seg2 ATTACK, lajur tipuan IGNORE |
| Kotak Surat ×2 | "Cuma menerima surat" | Bendera naik-turun sendiri, decit engsel; susulan: bendera tersentak + decit | Seg2 ATTACK (**dinilai ulang**, lihat bawah), Seg3 LATE |
| Hidran ×2 (non-fatal) | "Cuma bocor sedikit" | Baut atas berputar sendiri, menggembung, gemuruh | Combo got ATTACK, penjaga ikan IGNORE |
| Tutup got ×3, tong sampah ×2 | — | Tutup berdenting/bergetar 0,4 dtk; tong mengintip & bergoyang 0,45 dtk | Got tidak terpancing, tong ATTACK |
| Gag gerbang mansion | Karpet merah, "SELAMAT DATANG", fanfare | Derit + gemetar | Banting di depan muka → menyelinap di sela jeruji (0,5 m) → gerbang membuka lagi dengan sebal |

**Kotak surat Seg2** dinilai ulang **setelah** skill disetel: dengan radius 5 m dan pancingan satu trap, cek apakah ATTACK masih masuk akal, apakah perlu jadi LATE/IGNORE, dipindah, atau diberi recovery palsu. Putuskan dari uji, catat alasannya di laporan.

Pohon, pot, dan selang sudah dihapus dari Zone 1. Panjat mengikuti visual (kap/atap mobil, dudukan bangku, bibir pot); pagar semak punya batas tak terlihat di layer 2.

**Zone 2 (Tahap B):** Pohon Tumbang, Akar Nongol, Durian Jatuh, Pohon Apel, Timun Kaget (non-fatal, lonjakan), Semak Rahang, Topiari Anjing, Jembatan Putri Malu (jatuh ke air = mati), Sprinkler pendorong; penutup gag Beringin Tua. Dihapus: lawnmower, sky_drop_tree, wall_shoot_tree.

**Zone 3 (Tahap C):** Sofa Penelan, Laci Penjegal, Pintu Kulkas, kursi kantor ×2, botol semprot ×2 (kombo), roomba ×2, toaster ×2; penutup Roomba Raja membawa kardus.

Trap baru wajib mengisi kebohongan, tell khas, dan reaksi meong sebelum dibuat. Aturan §3–§4 (skill baru, recovery singkat/palsu, frekuensi rapat) berlaku juga untuk Z2 dan Z3.

## 6. Visual

Jangan pakai prompt "make it realistic". Pakai istilah render spesifik; satu istilah = satu akibat visual; istilah yang tidak relevan untuk objek itu tidak dipaksakan.

| Istilah | Akibat visual yang diminta |
| ------- | -------------------------- |
| procedural noise | Variasi warna/kotor di permukaan besar (aspal, rumput, dinding) agar tidak polos |
| normal mapping | Detail relief kecil (bata, kulit kayu, serat kain) tanpa tambah poligon |
| roughness map | Beda kilap per area (cat mobil mengilap, karet/beton kusam) |
| ambient occlusion | Gelap di sudut, sela, dan kontak benda dengan tanah |
| soft directional shadows | Bayangan matahari sore panjang, tepi lembut tapi bentuk jelas |
| subsurface scattering | Cahaya tembus pada daun, telinga kucing, timun |
| planar reflection | Pantulan jelas di kolam/danau Z2 dan lantai mengilap Z3 (Godot: SSR/ReflectionProbe atau viewport cermin bila perlu) |
| water caustics | Pola cahaya bergerak di dasar/tepi air Z2 |
| fresnel rim light | Garis tepi hangat pada kucing hitam agar siluet terbaca di area gelap |
| volumetric fog | Kabut tipis hangat dan berkas cahaya di kedalaman scene |
| emissive bloom | Lampu jalan, lampu mobil, LED roomba/toaster bercahaya |
| ACES filmic tone mapping | Kontras sinematik, highlight tidak gosong, warna tidak pucat |
| depth of field, motion blur | **Seperlunya** saja (kill cam, menu); jangan mengaburkan tell saat main |

Target suasana: sore hangat oranye dengan area gelap nyata, shadow panjang dan jelas, kucing selalu terbaca, tidak terang rata atau pucat. Bentuk objek sesuai benda aslinya dan material jelas dibedakan.

## 7. Tahap eksekusi (urutan terkunci, satu sesi satu tahap)

1. **Tahap A maksimal — Zone 1.** Fondasi sudah selesai (kontrol responsif, Terkam, Meong, kamera pitch −20° + auto-recenter, kill cam + siluet + iris, respawn aman, 4 checkpoint, fix panjat, fix mati setelah menang, TrapRhythm, 4 trap kota, gag gerbang, HUD ikan + skill). Playtest user: **terlalu gampang**, cooldown dan jangkauan skill terlalu longgar, trap terlalu renggang. Pekerjaan:
   - Setel Terkam dan Meong ke target §3, termasuk pemilihan satu trap (terdekat/searah hadap) dan HUD.
   - Persingkat recovery; tambahkan recovery palsu dengan serangan susulan pada sebagian trap.
   - Rapatkan frekuensi trap di Seg1–Seg3 tanpa melanggar roster.
   - Nilai ulang kotak surat Seg2.
   - Terapkan visual §6 yang relevan untuk Zone 1.
2. **Playtest user** di laptop. Tahap B tidak dimulai sebelum user acc hasil Tahap A.
3. **Tahap B — Zone 2.** Roster §5 di atas TrapRhythm, tepi air jelas, gag Beringin Tua, 4 checkpoint, visual §6.
4. **Tahap C — Zone 3.** Roster §5, Roomba Raja + kardus, kartu menang dengan Deaths dan Ikan, visual §6.

**Verifikasi tiap tahap (seperlunya):** import bersih; menu + zona FALLBACK tanpa SCRIPT/SHADER ERROR; zona lain tetap jalan; **satu** contact sheet berisi Umpan, tell, Terkam, Meong, recovery palsu, kematian, panjat, penutup zona. Maksimal **dua ronde** perbaikan per tahap.

## 8. Pipeline

- Repo di mesin **visions**: `~/projects/paws-and-traps`, branch `mudin`.
- Builder: **Kiro Opus 5.5** saja. Neon hanya bila perlu. Sonnet dan Carbon tidak dipakai.
- Aset bentuk asli: **Blender CPU di visions**, dioptimasi (poligon/tekstur wajar untuk Iris Xe) dan dipakai ulang antarzona bila perlu. Fallback prosedural tetap ada.
- Playtest: **laptop user**.

## 9. Hemat token (kualitas tidak dipotong)

Satu sesi satu tahap padat. Prompt pendek; detail ada di brief ini. Maksimal dua ronde perbaikan. Satu contact sheet. Verifikasi seperlunya. Laporan berisi hasil saja.

## 10. Push

- Builder **dilarang** `git add`, `commit`, dan `push`.
- Vision push sebagai **MuchsinHJ** ke repo partner `cendol-dawet/paws-and-traps` hanya setelah audit dan acc user. **Tanpa force push.**

## 11. Selesai tahap

Berhenti. Lapor singkat hasil dan keputusan yang masih perlu user. Tanpa daftar file berubah, tanpa saran pesan commit.
