-- Hatch A Dragon Simulator - GameConfig (ModuleScript, ReplicatedStorage)
-- Nilai awal prototipe v0.1. Ubah angka di file ini untuk balancing;
-- builder akan menyematkan ulang file ini ke dalam .rbxlx.

local GameConfig = {}

-- Balancing progresi jangka panjang: harga telur x2 per map dan biaya
-- membuka map x4 per map sejak 0.0.19 (perintah Gemini: kumulatif
-- unlock Map 6 cap ~36 jam; lihat field HatchCost/UnlockCost di tabel
-- Maps), supaya pemain tidak terlalu cepat menyelesaikan semua map.
GameConfig.BaseDragonPower = 5 -- power dasar sebelum multiplier rarity
-- Equip limit: hanya 6 naga terkuat yang terpasang, mengikuti pemain,
-- dan power-nya dihitung. Naga lain tetap ada di koleksi.
GameConfig.MaxEquippedDragons = 6
GameConfig.MaxVisibleDragons = GameConfig.MaxEquippedDragons

-- Rebirth diperlambat: pertama 75.000 Gold, naik x3 tiap Rebirth
-- berikutnya (75rb, 225rb, 675rb, ...). 0.0.10 (keputusan
-- pengguna): bonus Gold +50%/Rebirth DIHAPUS karena meledak di
-- Rebirth tinggi dan merusak ekonomi. Rebirth kini memberi
-- Rebirth Point untuk SKILL TREE berbatas di bawah.
GameConfig.BaseRebirthCost = 75000
GameConfig.RebirthCostGrowth = 3

function GameConfig.RebirthCostForCount(rebirths)
	local count = math.clamp(math.floor(tonumber(rebirths) or 0), 0, 10000)
	-- Cap 1e15 mencegah inf pada Rebirth sangat tinggi/korup;
	-- jauh di atas biaya yang bisa dicapai ekonomi normal.
	return math.min(
		1000000000000000,
		math.floor(GameConfig.BaseRebirthCost * (GameConfig.RebirthCostGrowth ^ count))
	)
end

-- Point dari Rebirth ke-n (n mulai 1): 2 + n, jadi R1=3, R2=4,
-- R3=5, ... naik perlahan. Kumulatif: R3=12, R6=33, R10=75,
-- seluruh tree (228 point sejak 0.0.12) baru penuh jauh di atas R15 yang biayanya
-- astronomis, jadi tree adalah tujuan jangka panjang.
function GameConfig.RebirthPointsForCount(rebirthNumber)
	local n = math.max(1, math.floor(tonumber(rebirthNumber) or 1))
	return 2 + n
end

function GameConfig.TotalRebirthPointsEarned(rebirths)
	local count = math.clamp(math.floor(tonumber(rebirths) or 0), 0, 10000)
	-- Rumus tertutup sum(2+n) = 2c + c(c+1)/2, hasil sama persis
	-- dengan loop lama tetapi data korup tidak bisa menggantung server.
	return 2 * count + count * (count + 1) / 2
end

-- SKILL TREE 0.0.10, distribusi 0.0.11, biaya 0.0.12
-- (keputusan pengguna): bonus per level TIDAK disamakan; makin
-- tinggi level upgrade, makin tinggi % yang diberikan level itu,
-- tetapi batas maksimum total tetap sama agar ekonomi stabil.
-- Biaya point juga bertingkat makin mahal per level: skill
-- maks 10 total 52 point, skill maks 5 total 24 point,
-- seluruh tree 228 point.
-- Costs[i] = biaya Point naik ke level i (prasyarat level
-- sebelumnya terpenuhi otomatis karena naik satu-satu).
-- LevelPercents[i] = bonus % yang ditambahkan level i.
GameConfig.SkillTree = {
	{
		Id = "Kekayaan",
		Name = "Kekayaan",
		Icon = "●",
		MaxLevel = 10,
		LevelPercents = { 2, 3, 4, 4, 5, 5, 6, 6, 7, 8 },
		Costs = { 1, 1, 2, 3, 4, 5, 6, 8, 10, 12 },
		Desc = "Gold +2% s.d. +8%/level (maks +50%)",
	},
	{
		Id = "Kekuatan",
		Name = "Kekuatan",
		Icon = "⚔",
		MaxLevel = 10,
		LevelPercents = { 1, 2, 3, 3, 4, 4, 5, 5, 6, 7 },
		Costs = { 1, 1, 2, 3, 4, 5, 6, 8, 10, 12 },
		Desc = "Damage naga +1% s.d. +7%/level (maks +40%)",
	},
	{
		Id = "Ketahanan",
		Name = "Ketahanan",
		Icon = "♥",
		MaxLevel = 10,
		LevelPercents = { 3, 4, 5, 5, 6, 6, 7, 7, 8, 9 },
		Costs = { 1, 1, 2, 3, 4, 5, 6, 8, 10, 12 },
		Desc = "HP naga +3% s.d. +9%/level (maks +60%)",
	},
	{
		Id = "Keberuntungan",
		Name = "Keberuntungan",
		Icon = "★",
		MaxLevel = 5,
		LevelPercents = { 2, 3, 4, 5, 6 },
		Costs = { 1, 2, 4, 7, 10 },
		Desc = "Luck hatch +2% s.d. +6%/level (maks x1,20)",
	},
	{
		Id = "PemburuGems",
		Name = "Pemburu Gems",
		Icon = "◆",
		MaxLevel = 5,
		LevelPercents = { 2, 3, 4, 5, 6 },
		Costs = { 1, 2, 4, 7, 10 },
		Desc = "Chance Gems +2% s.d. +6%/level (maks x1,20, akhir <=60%)",
	},
	{
		Id = "Kecepatan",
		Name = "Kecepatan",
		Icon = "»",
		MaxLevel = 5,
		LevelPercents = { 1, 1, 2, 3, 3 },
		Costs = { 1, 2, 4, 7, 10 },
		Desc = "Kecepatan jalan +1% s.d. +3%/level (maks +10%)",
	},
}

function GameConfig.GetSkill(skillId)
	for _, skill in ipairs(GameConfig.SkillTree) do
		if skill.Id == skillId then
			return skill
		end
	end
	return nil
end

-- Biaya Point naik dari currentLevel ke level berikutnya;
-- nil bila sudah maksimal / skill tidak dikenal.
function GameConfig.SkillUpgradeCost(skillId, currentLevel)
	local skill = GameConfig.GetSkill(skillId)
	local level = math.max(0, math.floor(tonumber(currentLevel) or 0))
	if not skill or level >= skill.MaxLevel then
		return nil
	end
	return skill.Costs[level + 1]
end

-- Total bonus pecahan satu skill pada level tertentu (berbatas):
-- jumlah LevelPercents level 1..level, dibagi 100.
-- 0.0.19 hard cap multiplier skill (perintah Gemini): total bonus
-- tiap skill tidak pernah melewati batas ini walau data/level korup.
GameConfig.SkillHardCaps = {
	Kekayaan = 0.50,
	Kekuatan = 0.40,
	Ketahanan = 0.60,
	Keberuntungan = 0.20,
	PemburuGems = 0.20,
	Kecepatan = 0.10,
}

function GameConfig.SkillBonus(skillId, level)
	local skill = GameConfig.GetSkill(skillId)
	if not skill then
		return 0
	end
	local clamped = math.clamp(math.floor(tonumber(level) or 0), 0, skill.MaxLevel)
	local totalPercent = 0
	for i = 1, clamped do
		totalPercent += skill.LevelPercents[i] or 0
	end
	local cap = GameConfig.SkillHardCaps[skillId] or 0
	return math.min(cap, totalPercent / 100)
end

-- Bonus % yang diberikan level berikutnya dari currentLevel;
-- nil bila sudah maksimal / skill tidak dikenal. Dipakai panel
-- skill agar pemain melihat kenaikannya membesar tiap level.
function GameConfig.SkillNextLevelPercent(skillId, currentLevel)
	local skill = GameConfig.GetSkill(skillId)
	local level = math.max(0, math.floor(tonumber(currentLevel) or 0))
	if not skill or level >= skill.MaxLevel then
		return nil
	end
	return skill.LevelPercents[level + 1]
end

-- Tier rarity gaya Pet Simulator. Basic 60% dan Uncommon 25%; sisa 15%
-- dibagi dengan kesulitan 10x lipat tiap rarity (drop rate /10 per tier):
-- Rare 13,5%, Epic 1,35%, Legendary 0,135%, Mythical 0,0135%,
-- Secret 0,00135%. Drop rate sengaja sulit karena nanti ada buff/item
-- luck yang menaikkan peluang Uncommon ke atas (Basic tidak terpengaruh).
-- PowerMultiplier dikalikan BaseDragonPower.
GameConfig.Rarities = {
	{
		Name = "Basic",
		Chance = 60,
		PowerMultiplier = 1,
		Color = Color3.fromRGB(170, 190, 170),
		WingColor = Color3.fromRGB(120, 160, 120),
		Dragons = { "Ember Dragon", "Leaf Dragon" },
	},
	{
		Name = "Uncommon",
		Chance = 25,
		PowerMultiplier = 2,
		Color = Color3.fromRGB(60, 200, 90),
		WingColor = Color3.fromRGB(30, 140, 60),
		Dragons = { "Aqua Dragon" },
	},
	{
		Name = "Rare",
		Chance = 13.500135,
		PowerMultiplier = 5,
		Color = Color3.fromRGB(50, 130, 255),
		WingColor = Color3.fromRGB(30, 80, 200),
		Dragons = { "Storm Dragon" },
	},
	{
		Name = "Epic",
		Chance = 1.3500135,
		PowerMultiplier = 10,
		Color = Color3.fromRGB(165, 70, 255),
		WingColor = Color3.fromRGB(110, 40, 190),
		Dragons = { "Frost Dragon" },
	},
	{
		Name = "Legendary",
		Chance = 0.13500135,
		PowerMultiplier = 25,
		Color = Color3.fromRGB(255, 165, 0),
		WingColor = Color3.fromRGB(255, 90, 0),
		Dragons = { "Inferno Dragon" },
	},
	{
		Name = "Mythical",
		Chance = 0.013500135,
		PowerMultiplier = 100,
		Color = Color3.fromRGB(45, 20, 70),
		WingColor = Color3.fromRGB(200, 30, 80),
		Dragons = { "Void Dragon" },
	},
	{
		Name = "Secret",
		Chance = 0.0013500135,
		PowerMultiplier = 300,
		Color = Color3.fromRGB(255, 80, 200),
		WingColor = Color3.fromRGB(60, 230, 255),
		Dragons = { "Galaxy Dragon" },
	},
}

-- Balancing per map (keputusan pengguna): power naga hanya naik 50%
-- per map, tetapi kesulitan menyelesaikan map naik 80% per map.
--   PowerMultiplier      = 1,5^(map-1): x1, x1,5, x2,25, x3,375, dst
--   DifficultyMultiplier = 1,8^(map-1): x1, x1,8, x3,24, x5,832, dst
-- Kesulitan HP breakable naik 80% per map, sedangkan drop Gold hanya
-- naik 20% per map (GoldDropMultiplier = 1,2^(map-1): x1, x1,2, x1,44,
-- x1,728, x2,0736, x2,48832) agar pemain tidak terlalu mudah
-- menyelesaikan map. Harga telur x2 per map (300, 600, 1.200, 2.400,
-- 4.800, 9.600) dan biaya membuka map x4 per map sejak 0.0.19 (Map 2 = 30.000,
-- Map 3 = 120.000, Map 4 = 480.000, Map 5 = 1.920.000,
-- Map 6 = 7.680.000; kumulatif unlock ~32,7 jam simulasi).
-- Deteksi map dari posisi karakter: Dunia 2 ada di sekitar z=-135
-- (baseplate z -90 s.d. -180), Dunia 1 di sekitar z=0, jadi karakter
-- dengan z < -80 dianggap berada di Map 2.
GameConfig.Maps = {
	{
		Id = 1,
		Name = "Dragon Meadow",
		PowerMultiplier = 1,
		DifficultyMultiplier = 1,
		GoldDropMultiplier = 1,
		HatchCost = 300,
		UnlockCost = 0,
	},
	{
		Id = 2,
		Name = "Frost Dragon Peaks",
		PowerMultiplier = 1.5,
		DifficultyMultiplier = 1.8,
		GoldDropMultiplier = 1.2,
		HatchCost = 600,
		UnlockCost = 30000,
		MaxZ = -80,
	},
	{
		Id = 3,
		Name = "Crimson Inferno",
		PowerMultiplier = 2.25,
		DifficultyMultiplier = 3.24,
		GoldDropMultiplier = 1.44,
		HatchCost = 1200,
		UnlockCost = 120000,
		MaxZ = -200,
	},
	{
		Id = 4,
		Name = "Abyssal Tides",
		PowerMultiplier = 3.375,
		DifficultyMultiplier = 5.832,
		GoldDropMultiplier = 1.728,
		HatchCost = 2400,
		UnlockCost = 480000,
		MaxZ = -335,
	},
	{
		Id = 5,
		Name = "Skyward Horizons",
		PowerMultiplier = 5.0625,
		DifficultyMultiplier = 10.4976,
		GoldDropMultiplier = 2.0736,
		HatchCost = 4800,
		UnlockCost = 1920000,
		MaxZ = -470,
	},
	{
		Id = 6,
		Name = "Stellar Nexus",
		PowerMultiplier = 7.59375,
		DifficultyMultiplier = 18.89568,
		GoldDropMultiplier = 2.48832,
		HatchCost = 9600,
		UnlockCost = 7680000,
		MaxZ = -605,
	},
}

function GameConfig.GetMap(mapId)
	for _, map in ipairs(GameConfig.Maps) do
		if map.Id == mapId then
			return map
		end
	end
	return GameConfig.Maps[1]
end

function GameConfig.GetMapAtPosition(position)
	if position then
		-- Map tertinggi yang batas MaxZ-nya terlewati yang menang.
		local found = GameConfig.Maps[1]
		for _, map in ipairs(GameConfig.Maps) do
			if map.MaxZ and position.Z < map.MaxZ then
				found = map
			end
		end
		return found
	end
	return GameConfig.Maps[1]
end

-- Harga telur per map (x2 per map; field HatchCost di tabel Maps).
function GameConfig.HatchCostForMap(map)
	return (map and map.HatchCost) or 300
end

-- 0.0.39 aturan pemilik: telur GOLD = 8x harga telur normal world
-- yang sama, isinya naga yang sama dari world itu dalam varian
-- warna emas (flag Gold) dengan power 1,5-1,7x naga normalnya.
-- Telur gold TIDAK lagi memberi Luck (dulu 5x harga + Luck x3).
-- GoldPower di-roll SEKALI saat naga diperoleh lalu tersimpan di
-- data naga, jadi power-nya stabil antar sesi.
GameConfig.GoldEggCostMultiplier = 8
GameConfig.GoldPowerMin = 1.5
GameConfig.GoldPowerMax = 1.7
GameConfig.GoldColor = Color3.fromRGB(255, 205, 60)
GameConfig.GoldWingColor = Color3.fromRGB(255, 170, 30)

function GameConfig.GoldEggCostForMap(map)
	return GameConfig.HatchCostForMap(map) * GameConfig.GoldEggCostMultiplier
end

function GameConfig.ClampGoldPower(value)
	local power = tonumber(value)
	if not power or power ~= power or power == math.huge then
		return GameConfig.GoldPowerMin
	end
	return math.clamp(power, GameConfig.GoldPowerMin, GameConfig.GoldPowerMax)
end

function GameConfig.RollGoldPower(randomObject)
	return GameConfig.GoldPowerMin
		+ randomObject:NextNumber(0, 1) * (GameConfig.GoldPowerMax - GameConfig.GoldPowerMin)
end

-- 0.0.39 mesin naga gold di World 4: 10 naga biasa identik
-- (map + rarity sama, bukan gold/God) -> 1 naga gold rarity/map
-- sama, GoldPower di-roll aturan yang sama. Memakai lebih sedikit
-- boleh, tetapi chance sukses turun sebanding (jumlah/10; 10 =
-- pasti berhasil) dan naga yang dipakai tetap terkonsumsi.
GameConfig.GoldMachineMapId = 4
GameConfig.GoldMachineDragonCost = 10

function GameConfig.GoldMachineSuccessChance(count)
	local used = math.clamp(math.floor(tonumber(count) or 0), 0, GameConfig.GoldMachineDragonCost)
	return used / GameConfig.GoldMachineDragonCost
end

-- 0.0.39 pilihan jumlah hatch: saat ini 1-3 telur sekaligus.
-- Struktur siap untuk 5/10/Max yang TERKUNCI sampai update
-- berikutnya (dibuka via equipment/skill tree/buff); server
-- menolak jumlah di atas MaxHatchCountNow apa pun kata klien.
GameConfig.MaxHatchCountNow = 3
GameConfig.HatchCountOptions = {
	{ Count = 1, Unlocked = true },
	{ Count = 2, Unlocked = true },
	{ Count = 3, Unlocked = true },
	{ Count = 5, Unlocked = false, UnlockHint = "equipment/skill/buff" },
	{ Count = 10, Unlocked = false, UnlockHint = "equipment/skill/buff" },
	{ Count = "Max", Unlocked = false, UnlockHint = "equipment/skill/buff" },
}

function GameConfig.IsHatchCountAllowed(count)
	return type(count) == "number"
		and count == count
		and count == math.floor(count)
		and count >= 1
		and count <= GameConfig.MaxHatchCountNow
end

-- Kunci template naga baru: DragonTemplate{map}_{rarityKey}
-- (basic..secret; God: god_normal/god_limited/god_exclusive).
function GameConfig.RarityKey(rarityName, godVariant)
	if rarityName == "God" then
		local variant = tostring(godVariant or "Normal"):lower()
		if variant ~= "normal" and variant ~= "limited" and variant ~= "exclusive" then
			variant = "normal"
		end
		return "god_" .. variant
	end
	return tostring(rarityName or "Basic"):lower()
end

-- Warna napas elemen per map asal naga (daun/es/api/air/petir/
-- galaksi), dipakai server + AnimClient agar selalu sama.
GameConfig.ElementColors = {
	Color3.fromRGB(110, 230, 120),
	Color3.fromRGB(150, 225, 255),
	Color3.fromRGB(255, 120, 45),
	Color3.fromRGB(70, 200, 255),
	Color3.fromRGB(255, 225, 90),
	Color3.fromRGB(200, 130, 255),
}

function GameConfig.ElementColorForMap(mapId)
	local id = math.clamp(math.floor(tonumber(mapId) or 1), 1, 6)
	return GameConfig.ElementColors[id]
end

-- Biaya membuka map (x4 per map sejak 0.0.19; field UnlockCost).
function GameConfig.UnlockCostForMap(map)
	return (map and map.UnlockCost) or 0
end

-- God Tier: tier di atas Secret, dibuka SETELAH Update 2, hanya
-- dari topup dan event (keputusan pengguna 2026-12-14); tidak
-- pernah dari hatch biasa. Selama
-- Enabled = false, God Dragon belum bisa diperoleh pemain dengan cara
-- apa pun; sistemnya hanya disiapkan. Power God bersifat dinamis:
-- persen yang di-roll saat diperoleh, dari power naga non-God terkuat
-- yang dimiliki pemain (jadi ikut naik bila naga terkuatnya naik).
--   Normal    : 50-100% dari power naga terkuat
--   Limited   : 100-200% dari power naga terkuat
--   Exclusive : sama seperti Limited (100-200%), tetapi jumlah pemain
--               yang bisa memilikinya dibatasi MaxOwners secara global
--               (angka awal 100, bisa diubah sebelum Update 2 rilis).
GameConfig.GodTier = {
	Enabled = false,
	UnlockAfterUpdate = 2,
	DragonName = "God Dragon",
	Color = Color3.fromRGB(255, 215, 0), -- emas
	WingColor = Color3.fromRGB(255, 255, 255), -- putih
	Variants = {
		Normal = { MinPercent = 50, MaxPercent = 100 },
		Limited = { MinPercent = 100, MaxPercent = 200 },
		Exclusive = { MinPercent = 100, MaxPercent = 200, MaxOwners = 100 },
	},
}

-- Pseudo-rarity untuk God agar label/warna model tetap bekerja.
-- Chance 0: God tidak pernah keluar dari telur biasa.
GameConfig.GodRarity = {
	Name = "God",
	Chance = 0,
	PowerMultiplier = 0, -- power God dinamis, lihat GodTier di atas
	Color = GameConfig.GodTier.Color,
	WingColor = GameConfig.GodTier.WingColor,
	Dragons = { GameConfig.GodTier.DragonName },
}

GameConfig.StarterDragon = {
	Name = "Baby Dragon",
	Rarity = "Basic",
	PowerMultiplier = 1,
	Color = Color3.fromRGB(255, 210, 90),
	WingColor = Color3.fromRGB(255, 150, 60),
}

function GameConfig.GetRarity(rarityName)
	if rarityName == "God" then
		return GameConfig.GodRarity
	end
	for _, rarity in ipairs(GameConfig.Rarities) do
		if rarity.Name == rarityName then
			return rarity
		end
	end
	return GameConfig.Rarities[1]
end

-- luckMultiplier: 1 = tanpa buff. Buff/item luck nanti cukup mengatur
-- attribute LuckMultiplier pemain (mis. 2 = peluang Uncommon ke atas x2).
function GameConfig.RollRarity(randomObject, luckMultiplier)
	local luck = tonumber(luckMultiplier) or 1
	if luck ~= luck or luck == math.huge then
		luck = 1
	end
	luck = math.clamp(luck, 1, 1000)
	local totalWeight = 0
	local weights = {}
	for i, rarity in ipairs(GameConfig.Rarities) do
		local weight = rarity.Chance
		if rarity.Name ~= "Basic" then
			weight *= luck
		end
		weights[i] = weight
		totalWeight += weight
	end
	local roll = randomObject:NextNumber(0, totalWeight)
	local cumulative = 0
	for i, rarity in ipairs(GameConfig.Rarities) do
		cumulative += weights[i]
		if roll <= cumulative then
			return rarity
		end
	end
	return GameConfig.Rarities[1]
end

return GameConfig
