# Patch 0.0.45 — label menu kanan terbaca (publish PRIVAT v69)
Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca balik. Rollback backups/HatchADragonSimulator-0.0.44-v68.rbxl.
Akar gumpalan putih: teks bawaan TextButton + UIStroke putih Thickness 4 (mode Contextual menebalkan glyph huruf) membuat huruf Naga/Telur/Toko/Skill/Rebirth menyatu tak terbaca di HP.
Perbaikan: label jadi TextLabel Caption terpisah di atas tombol (ZIndex+2, FredokaOne 20, putih, stroke gelap transparansi 0.25), teks tombol dikosongkan, UIStroke tombol ApplyStrokeMode=Border Thickness 2.5 (hanya garis tepi tombol).
VERIFIED: build XML valid, Lune convert 176.943 byte, publish v69 + PRIVATE terbaca balik.
NOT TESTED: HP pemilik — keterbacaan label kanan.
