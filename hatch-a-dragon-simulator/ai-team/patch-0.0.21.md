# Patch 0.0.21 — desain naga per rarity dan per map
Publish PRIVAT Roblox version 47. Link: https://www.roblox.com/games/89499371320463
Rollback: backups/HatchADragonSimulator-0.0.20-v46.rbxl

## Keluhan pemilik
Naga sama semua, padahal sudah ada desain untuk setiap rarity dan
tiap map. Benar: sebelumnya variasi hanya template mesh per map +
overlay garang umum, tanpa pembeda rarity.

## Perbaikan (desain 10 per map)
Template mesh per map + overlay part kecil ter-clone (maks ~24
part/naga, bukan 60 mesh berat):
- Tint warna badan per rarity + label berwarna rarity + cincin
  rarity di bawah naga (makin menyala/besar seiring rank).
- Ciri khas map di kepala: Map1 daun/bunga, Map2 salju/kristal
  es, Map3 api/lava, Map4 laut/gelombang+gelembung, Map5 kerah
  awan/halo, Map6 bintang galaksi.
- Basic polos kecil; Uncommon kerah aksen + permata pipi; Rare
  tanduk dan duri punggung lebih besar; Epic permata dahi
  bercahaya + percikan; Legendary mahkota emas; Mythical halo
  melayang; Secret bintang melayang + aura.
- God (tetap terkunci, desain siap): Normal aura lembut warna
  map + mahkota kecil map; Limited aura berputar + mahkota emas
  + sayap berlapis; Exclusive aura kosmik + mahkota bintang +
  sayap galaxy. Ukuran bertingkat skala rarity yang ada
  (1 / 1,05 / 1,12 / 1,22 / 1,35 / 1,5 / 1,7; God 1,9/2,1/2,4).

Bukti grid (skema overlay, bukan screenshot in-game):
proof-0.0.21.png — atas Map 1 x 7 rarity, bawah 6 map x Rare
+ God Tier.

## VERIFIED
Build XML valid (v0.0.21 di file), Lune konversi sukses, StyLua
parse lolos (diff format lama). Review dua AI gratis: Groq dan
FREE ROBLOX AI TEAM reviewer — risiko yang dicatat: part overlay
menambah beban render (maks ~144 part untuk 6 naga), posisi
ornamen belum teruji visual in-game.

## SIMULATED
Dampak overlay ke FPS/kuota; keterlihatan beda rarity dari jauh.

## NOT TESTED
HP pemilik: beda rarity/map terlihat jelas, posisi ornamen tidak
menutupi wajah, FPS/kuota. AI bukan penguji pemain.
