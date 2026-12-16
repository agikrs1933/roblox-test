# Audit Visual sebelum Overhaul 0.0.52 — Hatch A Dragon Simulator

Basis: file terpublish 0.0.51 v75 (PRIVATE), audit file lokal 2026-12-16.

## Inventaris terukur (VERIFIED dari .rbxlx)
- Total 5.344 item: Part 1.642, MeshPart 909, Model 110,
  BillboardGui 116, Frame 118, TextLabel 126.
- ParticleEmitter hanya 6 di seluruh game; PointLight 0;
  Sound 0 (tidak ada aset audio berlisensi — tidak dikarang).
- Lighting tunggal untuk 6 world + World Home: Atmosphere,
  Bloom, ColorCorrection, SunRays, Sky. GlobalShadows mati
  (keputusan performa HP, dipertahankan).
- 60 varian naga berengsel (6 map x 10 rarity) + God
  Limited/Exclusive rig lentur; animasi klien RenderStepped:
  kepakan engsel bahu, bob, banking, pitch, ekor gelombang,
  rahang, napas elemen, squash-stretch; minion lunge/recoil.
- Telur: 12 mesh Blender (biasa/gold per map) di stand mesh,
  papan drop terbaca, beam sorot; animasi retak UI klien.
- NPC: TIDAK ADA di game (0 NPC) — plaza terasa kosong hidup.
- UI: HUD pill kanan solid, popup solid, reveal hatch pop.

## Temuan placeholder / kurang hidup
1. Semua world berbagi lighting & atmosfer sama — Map 2 es dan
   Map 3 lava terasa pencahayaan identik.
2. VFX sangat tipis: 6 emitter, tanpa aura rarity, tanpa
   kilau telur, tanpa firefly/butterfly lingkungan.
3. Animasi naga sama untuk semua rarity (freq/amplitudo tetap);
   tidak ada personality per rarity, tidak ada aura eksklusif.
4. Telur diam total di stand (tidak melayang/berputar/glow).
5. Tidak ada NPC hidup; pemain tanpa gesture reaksi hatch.
6. Landmark plaza per map lemah di tepi plaza; ornamen tema
   ada (0.0.35/0.0.39/0.0.46) tetapi sudut plaza kosong.
7. UI tanpa feedback tekan tombol yang konsisten.

## Rencana per world (tema existing, tidak mengarang tema)
- Map 1 Dragon Meadow: hijau-pink, jamur, bunga, firefly emas.
- Map 2 Frost Dragon Peaks: es biru, kristal, aurora dingin.
- Map 3 Crimson Inferno: lava oranye, retakan neon, bara.
- Map 4 Abyssal Tides: koral teal, gelembung, cahaya laut.
- Map 5 Skyward Horizons: emas-awan, orb langit, kilau.
- Map 6 Stellar Nexus: ungu galaksi, kristal bintang, nebula.
- World Home: pastel ungu-pink.

## Batasan dipertahankan
Gameplay, ekonomi, DataStore, rarity/drop, God terkunci,
farming hanya minion, budget mobile (part sederhana, emitter
rate rendah, culling jarak di klien), Rp0, aset orisinal.
