# Patch 0.0.18 — tegak 3D, animasi hidup, lebih ringan
Publish PRIVAT Roblox version 44. Link: https://www.roblox.com/games/89499371320463

## Akar masalah (screenshot pemilik v0.0.17)
Wajah mesh GLB menghadap +Z, sedangkan depan Roblox -Z: naga/minion
menghadap berlawanan arah gerak sehingga terlihat punggung/samping tipis.
Kedalaman naga hanya 2,18 vs lebar 4,36 (gepeng), minion lebar 5,34 vs
tinggi 4,84 (rebah). Material abu 0,8 menggelapkan warna vertex.

## Perbaikan
- Mesh naga/minion dibangun ulang di Blender: yaw 180 (wajah ke -Z),
  naga kedalaman x1,55 lebar x0,92; minion lebar x0,78 kedalaman x1,25
  tinggi x1,08, elite proporsional lebih besar. Material putih.
- Decimate: naga 13,5-17,4k -> 4,7-6,1k tri; minion 4.597->2.502;
  elite 5.976->2.969. 8 mesh upload Approved, ID baru di mesh_asset_ids.json.
- Animasi: naga bob/roll/pitch lebih besar + squash-stretch, interpolasi
  eksponensial halus; minion update 0,1 dtk, waddle roll 0,14,
  serangan ancang-ancang-lunge-goyang frame lebih rapat + kilatan.
- Berat: streaming 96/112 -> 80/96, trail 8->4, burst hatch 80->40,
  label naga MaxDistance 60->42.
- Ekonomi/potion/unlock TIDAK diubah (menunggu keputusan pemilik).

## VERIFIED
Render bukti sudut gameplay (blender-v0018/proof-gameplay-0.0.18.png):
naga/minion/elite tegak 3D wajah ke kamera. Upload 8/8 Approved.
Build XML valid, Lune sukses, publish v44, universe PRIVATE terbaca balik.
Review dua AI gratis (Groq layak publish privat; Gemini risiko artefak
decimate/orientasi). Rollback: backups/HatchADragonSimulator-0.0.17-v43.rbxl.

## SIMULATED
Penurunan triangle ter-instance dari naga/minion saja ~65%; dampak FPS/kuota.

## NOT TESTED
HP pemilik: ketegakan in-game, kehalusan animasi, FPS, kuota, pop-in
streaming radius baru. Ornamen transparan saat bertarung belum diterapkan
(ditunda, risiko visual).
