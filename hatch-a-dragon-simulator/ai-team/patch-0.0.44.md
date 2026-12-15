# Patch 0.0.44 — minion terkunci di farming + hapus tiang/bola (publish PRIVAT v68)
Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca balik. Rollback backups/HatchADragonSimulator-0.0.43-v67.rbxl.
Akar screenshot pemilik (label HUD lama v0.0.40): gerbang visual Map 1 masih z=-24 padahal pagar farming z=10, strip utara farming terlihat seperti plaza sehingga minion di sana tampak spawn di luar. Gerbang/papan dipindah ke z=10, lantai farming hijau diperluas penuh z=10..-70, ubin plaza mulai z=19 di luar pagar.
Server: clampToFarm mengunci spawn/respawn (margin 6), wander/chase/lunge (margin 2-3), rumah+posisi diaudit & diperbaiki tiap tick AI semua map termasuk map tanpa pemain; minion di luar pagar ditarik kembali ke rumah di dalam pagar.
Ornamen tidak perlu dihapus: tiang+bola lampu Map 1 & Map 2-6, semak bola, bola bunting+bola papan nama besar, bola gerbang farming, bola arch (Lamp/Bush/GrandBall/GrandBunt/FarmGateBall/ArchBall = 0 di file). Item 5155 -> 5061. Tiang struktural pagar/papan/gerbang dan ornamen tema tetap.
Label versi HUD/builder diselaraskan v0.0.44.
VERIFIED: build XML valid, audit inti 32/32, 120 minion awal 0 di luar farming (10/14/18/22/26/30), simulasi spawn acak 0/100000 di luar, Lune convert 176.684 byte, publish v68 + PRIVATE terbaca balik.
SIMULATED: sebaran spawn acak margin 6 di dalam pagar.
NOT TESTED: HP pemilik — minion terlihat di dalam pagar, plaza tanpa tiang/bola, FPS/kuota.
