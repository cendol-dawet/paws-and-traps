# Brief Eksekusi Gameplay & Trap — PAWS & TRAPS

Brief ini membuka aturan emas #4 `PROJECT_KNOWLEDGE.md` ("gameplay dibekukan") **hanya** untuk tahap di §7. Aturan emas lain tetap: Vulkan (bukan D3D12), path pivot kucing tetap, fallback tanpa model eksternal, LF/UTF-8 tanpa BOM, Godot selalu dengan timeout. Kualitas render (SSAO, shadow split, fog, glow) tidak diturunkan; blockout Zone 1 sengaja tanpa dekor final sampai lolos playtest.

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
- **Skill hanya dua: Sprint (Shift, stamina) dan Meong Pancingan (F).** **Terkam/dash dibuang** (keputusan user, Tahap 1 rombak).
- **Ritme wajib: Umpan → Tell → Wind-up → Commit → Recovery** (`scripts/traps/trap_rhythm.gd`).
- **Satu kebohongan unik tiap trap.** Kematian bisa dipelajari; hitbox tidak lebih besar dari visual.
- **Respawn cepat** dengan polaroid, siluet kapur, cap kaki tetap.
- **Bos hanya Roomba Raja** (Z3), dikalahkan dengan memancing pola sampai kardus jatuh. Z2 ditutup gag Beringin Tua.
- **Ikan = jalur risiko** (dan umpan troll). **Durian** menggantikan pohon jatuh (Z2). **Timun non-fatal** (Z2). **Air Z2 = mati**.
- **Tanpa jalur atas, tanpa sistem sembunyi, tanpa AI selinap baru** (sampai user memutuskan lain).
- **Kamera POV gaya Stray dikunci user:** jarak 2,7 m, pitch −12°. Hanya tabrakan kamera yang boleh diperbaiki.

Usulan baru yang menyentuh §2: tanya user dulu.

## 3. Kontrol dan skill (Tahap 1 rombak, terkunci)

| Aksi | Tombol | Nilai |
| ---- | ------ | ----- |
| Jalan | WASD / stik kiri | **3,8 m/s**. Kelelahan tidak pernah memperlambat jalan. |
| Sprint | tahan `Shift` (pad X/RB) | **5,2 m/s**, stamina **3,5 dtk**. Isi ulang mulai **0,8 dtk** setelah berhenti, 0→penuh **4,5 dtk**. Habis total = sprint **terkunci sampai 25%**. |
| Meong Pancingan | `F` (pad Y) | Radius **5 m**, cooldown **8 dtk**, memancing **satu** trap (searah hadap, lalu terdekat). |
| Panjat/loncat | `E` (pad B) | Prompt "E" kecil di titik mendarat saat ada objek panjat di depan. |
| Lompat | `Space` (pad A) | Tetap (±1,2 m). Q/E tidak lagi memutar kamera (mouse/stik kanan saja). |

**Tanpa bar stamina.** Lingkaran Shift di HUD = indikator cadangan (sektor gelap = stamina terpakai, redup = terkunci). Kelelahan hanya visual/audio: napas terdengar mulai 50% (makin cepat & berat di bawah 30%), telinga turun di bawah 30%, lidah menjulur di bawah 15%, lonceng kacau saat < 10% atau terkunci, vignette tipis di bawah 30%.

Reaksi meong per instance (`lure_mode`): `ATTACK` terpancing langsung → lewat saat recovery; `IGNORE` pura-pura tuli dengan gerak kecil khas benda; `LATE` diam lalu menyerang terlambat. Trap dengan serangan susulan tetap menyusul walau terpancing.

## 4. Aturan trap

| Fase       | Aturan |
| ---------- | ------ |
| Umpan      | Benda tampak ramah/berguna (ikan, cahaya hangat, genangan, karpet merah). |
| Kebohongan | Satu kebohongan unik per trap. |
| Tell       | Diegetik dan khas tiap benda (suara, derit, getar, kedip, gerak). Tell palsu boleh; ancaman nyata selalu punya tanda khas yang terkenali setelah mati sekali. |
| Wind-up    | Ancaman nyata (termasuk serangan susulan) minimal **0,7 dtk** (`TrapRhythm.MIN_WINDUP`), karena dash hilang. |
| Commit     | Hitbox hanya aktif di fase ini, tidak lebih besar dari visual. |
| Recovery   | Jendela lewat sempit, bisa dilalui jalan/sprint. Sebagian recovery palsu dengan serangan susulan. Trap tetap hidup, lalu reset. |

**Kesulitan (playtest user: terlalu mudah):** lari lurus tanpa berhenti harus mati di beberapa titik; jalan sambil membaca tell harus lolos. Selalu ada **satu jalur aman yang terlihat**. Kombinasi ≤ 2 trap berurutan, jeda ≥ 0,6 dtk antara commit pertama dan tell kedua.

Kematian: siluet kapur + cap kaki menetap, polaroid ≤ 1,2 dtk (lewati dengan Space/E), caption per trap, iris, respawn < 2 dtk, grace 1 dtk berkedip, trap dalam 14 m di-reset dan diblok 1 dtk. Menang: semua trap beku, kucing tidak bisa mati lagi.

## 5. Zone 1 — blockout Tahap 1 (jalur utama tunggal)

> **Pembaruan "lima babak + batas jujur" (menggantikan tabel ruas di bawah bila bertentangan).** Batas tak terlihat 3 m dihapus: semua batas kini tembok/fasad yang tampak (≥ 3 m, collider = visual). Pagar rendah 0,9 m (bisa dilompati/E) hanya di depan tiga halaman saku buntu (babak 1 kursi+ikan, babak 2 sudut intip lampu, babak 4 jemuran+ikan). Trap aktif 11: Anjing Pagar + Mobil Alarm (babak 1, gang rumah); Kotak Surat warung + Lampu (tipuan lalu recovery palsu) + Kardus Kabur (babak 2, warung & kardus); Kotak Surat Si Manis (LATE) + Si Manis tanpa celah selinap (babak 3); Tong Gelinding (intersep ±8,5 m/s, roll-back) + Got (lubang r 0,55, lajur aman ≥ 0,9 m di sisi tembok, tell 0,9 dtk, buka 1,6 dtk) + Sandal Emak dengan siluet (babak 4, atap mobil vs jalur bawah); Tong Loncat (babak 3 sebelum Kardus Kabur: jongkok + tutup mengintip 0,8 dtk, 3 loncatan ±4 m, capek 1,6 dtk); Hujan Sandal (`sandal_rain_trap.gd`, final). Sebab-akibat: alarm mobil → Emak melempar sandal nyasar ke mobil → mobil diam 3 dtk; Meong → Si Manis tersentak ke arah tong → tong menutup Kotak Surat 2,8 dtk. Final: paruh A 13 m, pos ronda 2,6 m, paruh B 13,8 m; pola tetap 7 dtk, tiap paruh kering 3,2 dtk (sprint cukup, jalan tidak, sprint nonstop habis di B). CP5 di garis start final.

> **Pembaruan "fondasi waktu" (sesi Zone 1 tuntas).** Lampu, kotak surat, tong gelinding, tong loncat, got memicu dari *perkiraan* posisi kucing saat hitbox aktif (`TrapRhythm.predict_player_pos`, laju dihaluskan 0,1 dtk), bukan posisi sekarang. Tong & got kini `TrapRhythm` (reset respawn, beku, kombo). Mobil Sein/Alarm tidak lagi menunggu kucing: serang → diam aman → tell kembali 0,7 dtk (Sein: sein KANAN + tik tinggi; Alarm: lampu depan kedip ganda + "TUT-TUT" rendah) → kembali tanpa berhenti; hitbox kembali hanya sisi yang bergerak setinggi bemper (atap aman); Alarm kembali 4,5 m/s. Lampu: pola pertemuan tetap nyata → tipuan→nyata → nyata (pertemuan pertama selalu nyata, bertahan melewati respawn), bukan varian lolos 2×. Kotak surat: moncong mengikuti kucing, berhenti + "klik" 0,22 dtk sebelum tembak (juga tembakan susulan). Babak 4–5 digeser 4 m ke −Z dari satu sumber (`ACT4_DZ`) untuk jeda 3→4; cabang buntu 2,6 m berikan ikan di jeda itu; saku intip Babak 2 kini berhadiah ikan. Ujung lintasan final: pagar besi tempa 3 m tembus pandang ke pembuka taman mansion (jalan batu, semak tinggi, bunga, air mancur, mansion di poros).

Jalur berkelok sempit (3–5,2 m) dari kotak abu-abu berkisi 1 m, dinding 3 m otomatis dari daftar lantai `FLOORS` di `scripts/zone_1_street.gd`. Cabang tipuan lama dihapus; trapnya dipindah ke jalur utama/kantong samping. **Objek fungsional maksimal lima jenis:** mobil loncat, kardus panjat, pagar tembok panjat (1,6 m, lis gelap di puncak), celah gerobak (0,6 m), trap. Sisanya dekor pasif (kembar trap tanpa hitbox).

| Ruas | Isi (urut) |
| ---- | ---------- |
| Seg1 gang start | Mobil tutorial (ikan di atap, E kap→atap), Anjing Pagar, tong ceruk, Merpati, Mobil Alarm (ATTACK, ikan belakang bagasi), got → CP1 |
| Seg2 ke timur | Kotak Surat (ATTACK + susulan), Lampu (tipuan pertama + recovery palsu), **tumpukan kardus 1,4 m menutup lorong (E)**, hidran + got kombo → CP2 |
| Seg3 ke utara | Kotak Surat LATE, Kardus Kabur, **pagar tembok panjat melintang (E)** |
| Lorong Si Manis | Lorong 3 m, anjing di ceruk sisi utara (titik sempit tengah zona), ikan risiko di ceruk kandang → CP3 |
| Seg5 ke utara | Lampu IGNORE + kantong hidran penjaga ikan (IGNORE), tong roll-back, **tiga mobil berjejer = jalur aman terlihat** (E kap→atap→mobil berikut) di samping got + Sandal Emak → CP4 |
| Seg6–7 | **Celah gerobak**, Daun Got di mulut celah, Mobil Alarm LATE, gag gerbang mansion (karpet merah, ikan troll) |

**Anjing Rantai "Si Manis"** (kebohongan "lagi tidur pulas"): jangkauan 4,6 m, puncak 4,9 m/s (< sprint 5,2), wind-up ≥ 0,7 dtk (kuping, mata, geram, bangkit), tersentak di ujung rantai = recovery 1,05 dtk. Jejak wilayah **disamarkan, bukan dihapus**: cincin aus tipis + gores cakar pudar (decal), rantai & kandang tetap. Jalur aman: Meong dari luar lingkaran di tikungan masuk, tunggu anjing terjungkal, lalu lewat. Pola: tidur pulas → tidur ayam.

Kotak surat Seg2 tetap ATTACK (dinilai Tahap A). Panjat: hanya objek grup `climbable`; tembok 3 m, gerobak, dan trap tidak bisa dipanjat.

**Zone 2 (Tahap B):** Pohon Tumbang, Akar Nongol, Durian Jatuh, Pohon Apel, Timun Kaget, Semak Rahang, Topiari Anjing, Jembatan Putri Malu, Sprinkler pendorong; penutup gag Beringin Tua.

**Zone 3 (Tahap C):** Sofa Penelan, Laci Penjegal, Pintu Kulkas, kursi kantor ×2, botol semprot ×2, roomba ×2, toaster ×2; penutup Roomba Raja membawa kardus.

Trap baru wajib mengisi kebohongan, tell khas, dan reaksi meong sebelum dibuat. Aturan §3–§4 berlaku juga untuk Z2 dan Z3 (trap lama Z2/Z3 belum dituning ulang tanpa dash).

## 6. Visual (setelah blockout lolos playtest)

Jangan pakai prompt "make it realistic". Pakai istilah render spesifik, satu istilah = satu akibat visual: procedural noise (permukaan besar), normal mapping (relief kecil), roughness map (beda kilap), ambient occlusion (sudut/kontak), soft directional shadows (matahari sore panjang), subsurface scattering (daun, telinga), planar reflection (kolam Z2, lantai Z3), water caustics (Z2), fresnel rim light (kucing hitam terbaca), volumetric fog (kedalaman), emissive bloom (lampu, LED), ACES filmic tone mapping. Depth of field dan motion blur seperlunya, jangan mengaburkan tell. Target: sore hangat oranye dengan area gelap nyata, kucing selalu terbaca.

**Neon lingkungan padat** = tahap berikutnya, sesudah blockout lolos playtest user.

## 7. Tahap eksekusi (urutan terkunci, satu sesi satu tahap)

1. **Tahap A / A+ — Zone 1** (selesai): fondasi trap, TrapRhythm, polaroid, idle, lonceng, 5 trap komedi, anjing rantai, kamera Stray.
2. **Tahap 1 rombak — Zone 1** (sesi ini): Terkam dibuang; sprint stamina + kelelahan; panjat/loncat E; blockout jalur utama §5; wind-up ≥ 0,7 dtk; perbaikan tabrakan kamera di lorong sempit.
3. **Playtest user** blockout di laptop. Neon/dekor tidak dimulai sebelum acc.
4. **Tahap B — Zone 2.** Roster §5, tepi air jelas, gag Beringin Tua, 4 checkpoint.
5. **Tahap C — Zone 3.** Roster §5, Roomba Raja + kardus, kartu menang dengan Deaths dan Ikan.

**Verifikasi tiap tahap (seperlunya):** import bersih; menu + Zone 1–3 headless tanpa SCRIPT/SHADER ERROR; **satu** contact sheet; maksimal **dua ronde** perbaikan. Uji wajib Tahap 1: kamera tidak nyangkut/tembus di blockout sempit, loncat mobil & panjat E, lockout stamina 25%, Meong tetap, anjing adil tanpa dash.

## 8. Pipeline

- Repo di mesin **visions**: `~/projects/paws-and-traps`, branch `mudin`. Godot: `/tmp/godot/Godot_v4.8-stable_linux.x86_64`.
- Builder: **Kiro Opus 5.5** saja. Sonnet dan Carbon tidak dipakai.
- Aset bentuk asli: Blender CPU di visions, dioptimasi untuk Iris Xe, fallback prosedural tetap ada.
- Playtest: **laptop user**.

## 9. Hemat token (kualitas tidak dipotong)

Satu sesi satu tahap padat. Prompt pendek; detail ada di brief ini. Maksimal dua ronde perbaikan. Satu contact sheet. Laporan berisi hasil dan keputusan yang perlu user saja. Kuota kredit dicatat user dari dashboard; builder tidak mengarang angka.

## 10. Push

- Builder **dilarang** `git add`, `commit`, dan `push`.
- Vision push sebagai **MuchsinHJ** ke repo partner `cendol-dawet/paws-and-traps` hanya setelah audit dan acc user. **Tanpa force push.**

## 11. Selesai tahap

Berhenti. Lapor singkat hasil dan keputusan yang masih perlu user. Tanpa daftar file berubah, tanpa saran pesan commit.

## 12. Rasa gerak dan kamera (Tahap A+, masih berlaku)

| Bagian | Target |
| ------ | ------ |
| Gerak | Akselerasi ≤ 0,10 dtk, berhenti ≤ 0,12 dtk. Lean badan, ekor mengikuti, squash mendarat visual saja. Kepala menoleh netral ke sumber bahaya apa pun tanpa membocorkan jawaban. |
| Idle | 3 dtk duduk, 7 dtk jilat kaki, 12 dtk garuk telinga / menguap bergantian. Bangun ≤ 0,1 dtk. Batal bila ada tell dalam 5 m. |
| HUD | Dua lingkaran: Sprint (stamina cadangan) dan Meong (cooldown radial). Tanpa teks panjang. |
| Pola | 2–3 varian tetap per trap, ganti setelah lolos 2× berturut-turut, tell konsisten, tanpa acak murni. |
| Lonceng | Merah, kosmetik + audio, tanpa informasi gameplay (kacau saat lelah = rasa, bukan bar). |
| Kamera | 2,7 m, pitch −12° (terkunci). Spring arm bola r 0,16 + pangkal pivot dijaga dari tembok. Dilarang: framing otomatis ke trap, kamera sinematik, auto-rotate agresif, shake besar. Shake hanya commit trap 0,04 m/0,1 dtk dan kematian 0,08 m/0,15 dtk. |
