# Checklist Pembuatan Trap & Zona Baru (PAWS & TRAPS)

Gunakan daftar periksa ini setiap kali menambah trap baru di `scenes/traps/` & `scripts/traps/` atau merancang segmen baru di Zona 2 / Zona 3.

## A. Checklist Trap Baru
- [ ] **Kebohongan unik:** Benda tampak ramah/normal sebelum dipicu; ada properti `@export var decor_only: bool = false` untuk kembaran pasifnya.
- [ ] **Tell diegetik khas:** Punya isyarat suara + visual unik (getar, derit, kedip, gerak) tanpa ikon `!` universal.
- [ ] **Wind-up adil:** Durasi wind-up ancaman nyata `>= 0.7` detik (`TrapRhythm.MIN_WINDUP`), termasuk serangan susulan.
- [ ] **Hitbox jujur:** Hitbox hanya aktif pada fase `COMMIT` dan ukurannya tidak melebihi mesh visual.
- [ ] **Recovery jelas:** Ada jendela lewat yang bisa dilalui dengan jalan (`3.8 m/s`) atau sprint (`5.2 m/s`); bila ada *fake recovery*, serangan susulan tetap punya tell & wind-up `>= 0.7` detik.
- [ ] **Reaksi Meong (`F`):** Mendukung `lure_mode` (`ATTACK` / `IGNORE` / `LATE`) dengan animasi reaksi yang jelas.
- [ ] **Integrasi sistem:** Terhubung dengan `TrapRhythm` / `GameManager` agar otomatis reset dalam radius `14 m` saat respawn dan membeku saat pemain menang.
- [ ] **Caption kematian:** Punya teks polaroid kematian unik & jenaka untuk trap tersebut.

## B. Checklist Desain Segmen Zona
- [ ] **Napas antarbabak:** Beri jeda aman antar babak/segmen agar pemain bisa membaca ruangan berikutnya sebelum masuk pemicu trap.
- [ ] **Batas jujur & anti-cheat:** Tidak ada celah di belakang trap, furnitur, atau gerbang yang memungkinkan pemain melewati trap tanpa menghadapinya.
- [ ] **Minimal 1 jalur aman terlihat:** Setiap rintangan 100% bisa dilewati tanpa mengandalkan keberuntungan.
- [ ] **Kombo terkendali:** Maksimal 2 trap berurutan dengan jeda minimal `0.6` detik antara `commit` trap pertama dan `tell` trap kedua.
- [ ] **Ikan (`FishPickup`):** Minimal ada 1 penempatan ikan berisiko/troll yang terlihat dari jalur utama untuk memancing rasa penasaran pemain.
