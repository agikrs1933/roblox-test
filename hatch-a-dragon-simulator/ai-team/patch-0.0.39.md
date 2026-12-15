# Patch 0.0.39 — Pemasangan desain disetujui (publish PRIVAT v63)

Link: https://www.roblox.com/games/89499371320463 (Universe 10786680813, Place 89499371320463), visibility terbaca balik PRIVATE. Rollback: backups/HatchADragonSimulator-0.0.35-v62.rbxl.

## Terpasang
- 60 varian naga 0.0.38 (6 map x 10 rarity): 300 GLB bagian berengsel Body/LeftWing/RightWing/Tail/LowerJaw, vertex color baked, nebula/galaxy di-bake prosedural per-face (bukan tekstur), aura shell tidak diekspor, upload Approved 300/300, <8k tri/varian. Template DragonTemplate{map}_{rarity} dinormalisasi skala.
- Minion per map/rarity: 252 GLB (6 map x 7 rarity x 6 bagian), Approved 252/252, template MinionTemplate{map}_{rarity}.
- Telur 12 varian mesh di stand + animasi hatch retak klien; mesin gold World 4 (mesh + kubah kaca transparan + papan + prompt).
- Ornamen alam per map 36 mesh Approved, hanya sesuai tema, di plaza/tepi luar pagar.
- Animasi serangan: naga gigit meluncur/sembur elemen per map/kibasan sayap; minion lunge dua lengan + recoil; state server AttackState/AttackAt.

## Aturan pemilik baru
- Telur gold 8x harga normal, naga sama berwarna emas, power 1,5-1,7x di-roll sekali tersimpan; Luck x3 dihapus.
- Mesin gold World 4: 10 naga biasa identik = 100%; kurang dari 10 peluang sebanding n/10; naga terkonsumsi berhasil/gagal; atomik, rate-limit, validasi server.
- Hatch 1-3 saat ini; 5/10/Max terkunci update berikutnya (equipment/skill tree/buff).
- Area farming 160x80 = 52% map (50-70%); klik minion mana pun di area sama termasuk dari pintu masuk; hanya target melawan balik.

## Tim per nama
- Antigravity: pemimpin, arahan urutan eksekusi + risiko performa/transaksi/ekonomi.
- Gemini: review desain, layak publish privat sebagai stress test HP.
- Groq: review kode/keamanan transaksi.
- OpenRouter: review ekonomi (catatan: telur gold 8x vs power 1,6x dan konversi 10:1 terasa berat; aturan pemilik tetap berlaku).
- Cloudflare: review performa, layak publish privat.
- Muse: ekspor/upload aset, kode, integrasi builder, publish, verifikasi.

## VERIFIED / SIMULATED / NOT TESTED
- VERIFIED: upload Approved 300+301 aset, COLOR_0 semua GLB, audit inti 32/32, logika gold/hatch 22/22, session lock 27/27, build XML valid, Lune convert 184.815 byte, publish v63 + PRIVATE terbaca balik, template 60 naga + 42 minion ada di file place.
- SIMULATED: dampak FPS/kuota HP, ekonomi gold jangka panjang.
- NOT TESTED: HP pemilik & teman penguji — tampilan/animasi in-game, klik dari pintu masuk, mesin gold, hatch 1-3, FPS/kuota. Menu debug pemilik wajib dimatikan sebelum rilis publik.
