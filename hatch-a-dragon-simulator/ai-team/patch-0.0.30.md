# Patch 0.0.30
Masukan pemilik: naga/minion kaku tidak ada animasi sama sekali; ornamen tidak jelas.
Akar masalah: sayap overlay Basic hanya ~0,45 stud (tak terlihat HP), skip frame idle + lerp lambat menghapus amplitudo, loop minion 10Hz hop/roll kecil.
- Naga: sayap overlay 4x lebih besar, kepakan 1,30 rad, bob 0,80, roll 0,32, pitch 0,30, squash 0,16, ekor gelombang 0,65, tanpa skip frame, lerp 16/20, serangan radius gerak lebih besar.
- Minion: loop 20Hz, hop 0,80/0,34, waddle roll 0,42, idle breath 0,20, lunge 2,6 stud Y1,3 pitch 0,85.
- Ornamen: pilar/bola generik K29 dihapus; kluster tema realistis per map (bunga/kristal es/magma/koral/awan/planet) simetris di plaza + gerbang farming, alas cakram tema.
- Publish privat v57, PRIVATE terbaca balik. Rollback backups/HatchADragonSimulator-0.0.29-v56.rbxl.
- VERIFIED build/Lune/audit 24/25 (fail cek versi lama)/session lock 27/27. NOT TESTED HP pemilik.
