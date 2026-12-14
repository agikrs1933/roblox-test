# Patch 0.0.22 — naga sungguhan, rarity makin garang, telur Pet Simulator
Publish PRIVAT Roblox version 48. Link: https://www.roblox.com/games/89499371320463
Rollback: backups/HatchADragonSimulator-0.0.21-v47.rbxl

## Masukan pemilik v0.0.21
Beda rarity tidak terlihat; minta makin tinggi rarity makin garang,
naga dirender seperti naga sungguhan dengan serangan napas elemen,
telur seperti Pet Simulator bukan mangkuk terbalik besar.

## Perbaikan
- Mesh naga BARU di Blender (blender-v0022/make_real_dragon.py),
  6 map, upload Mesh Approved: badan horizontal, leher panjang,
  moncong memanjang + rahang + taring, tanduk menyapu belakang,
  sayap kelelawar besar, 4 kaki bercakar, ekor panjang spade,
  duri punggung, ciri khas map. ~11,7-12,5k tri/naga.
- Kegarangan bertingkat tegas: skala Basic 0,72 / Uncommon 0,88 /
  Rare 1,05 / Epic 1,28 / Legendary 1,55 / Mythical 1,85 /
  Secret 2,15 / God 2,45-3,0; faktor garang overlay naik per rank
  (alis/mata/taring membesar, tanduk raksasa rank>=2, duri spine,
  sayap overlay rank>=3, permata Epic+, mahkota Legendary+,
  halo Mythical+, aura Legendary+ makin pekat, bintang Secret,
  cahaya PointLight rank>=5, tint makin pekat menyala).
- Serangan napas elemen per map asal naga (daun/es/api/air/
  petir-langit/galaksi): 3 kerucut neon berlapis dari mulut naga
  terdepan ke minion + partikel titik kena, plus kibasan sayap
  overlay dan cakaran slash yang sudah ada. Server-side.
- Telur stand tegak lonjong gaya Pet Simulator: sarang ring,
  bantalan, cangkang berbintik tema map, pita tengah; telur GOLD
  emas metalik + pita neon + bintik oranye + mahkota kecil.
  Mesh stand lama (mangkuk terbalik) tidak lagi dipasang.
  Telur hatch lonjong berbintik mengikuti goyangan.
- Bukti: proof-0.0.22.png (grid rarity Map 1 dari render Blender
  + skema skala/aura, napas api Map 3, telur biasa vs GOLD 6 map;
  bukan screenshot in-game).

## VERIFIED
6 mesh upload Approved (dragon1 73725198168470, dragon2
132966608060988, dragon3 111323766519008, dragon4 92628031913423,
dragon5 88777068165360, dragon6 107782079893137), build XML valid
v0.0.22, Lune konversi sukses, StyLua parse lolos (diff format
lama), publish v48, universe PRIVATE terbaca balik. Review dua AI
gratis (Groq + FREE ROBLOX AI TEAM reviewer): layak publish
privat; risiko dicatat overlay part/draw call dan VFX napas di HP
low-end, pooling/LOD disarankan sebelum publik. Napas dan skala
server-authoritative (bukan remote client).

## SIMULATED
Keterlihatan beda rarity dari jauh; dampak overlay/napas ke
FPS/kuota.

## NOT TESTED
HP pemilik: kegarangan per rarity terlihat, arah napas dari mulut,
ukuran naga besar tidak menutupi layar, telur tegak proporsional,
FPS/kuota. AI bukan penguji pemain.
Rarity/drop/God Tier terkunci/batas skill/ekonomi tidak diubah.
Starfall tidak disentuh. Rp0.
