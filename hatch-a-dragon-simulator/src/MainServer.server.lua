-- Hatch A Dragon Simulator - MainServer (Script, ServerScriptService)
-- Prototipe v0.1: leaderstats, Baby Dragon pengikut, minion yang bisa
-- dihancurkan, hatch telur dengan rarity, gerbang dunia kedua, Rebirth,
-- dan DataStore dengan fallback aman bila API access mati.
-- Semua model dibuat dari Part bawaan; tidak ada aset/ID eksternal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local LogService = game:GetService("LogService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))

local DATASTORE_NAME = "HatchADragonPlayerData_v2_reset20261214"
local randomObject = Random.new()

-- RemoteEvent dibuat oleh builder; buat ulang bila belum ada agar script
-- tetap jalan bila struktur place diubah manual di Studio.
local function getOrCreateRemote(name)
	local remote = ReplicatedStorage:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = ReplicatedStorage
	end
	return remote
end

local hatchRemote = getOrCreateRemote("HatchEgg")
local rebirthRemote = getOrCreateRemote("RequestRebirth")
local notifyRemote = getOrCreateRemote("Notify")
local shopRemote = getOrCreateRemote("GemShop")
local skillRemote = getOrCreateRemote("SkillTree")
-- 0.0.27 menu debug khusus pemilik + log error klien.
local ownerDebugRemote = getOrCreateRemote("OwnerDebug")
local clientErrorRemote = getOrCreateRemote("ClientErrorLog")
local OWNER_USER_ID = 2843132228 -- Raic1998, pemilik proyek

-- 0.0.27 log error otomatis server: ring buffer 50 entri terakhir,
-- tercetak rapi di output server agar kendala playtest tercatat.
local errorLog = {}
local function logError(source, message)
	local text = tostring(message):sub(1, 300)
	table.insert(errorLog, {
		At = os.time(), Source = source, Message = text,
	})
	if #errorLog > 50 then
		table.remove(errorLog, 1)
	end
	warn("[HatchErrorLog][" .. source .. "] " .. text)
end
LogService.MessageOut:Connect(function(message, messageType)
	if messageType == Enum.MessageType.MessageError
		and not tostring(message):find("HatchErrorLog", 1, true) then
		logError("server", message)
	end
end)

-- DataStore boleh gagal (mis. API access mati saat playtest privat).
-- Semua akses dibungkus pcall; bila gagal, game memakai data sesi saja.
local dataStore = nil
local storeOk, storeResult = pcall(function()
	return DataStoreService:GetDataStore(DATASTORE_NAME)
end)
if storeOk then
	dataStore = storeResult
else
	warn("[HatchADragon] DataStore tidak tersedia, memakai data sesi:", storeResult)
end

local playerData = {} -- [Player] = {Gold, Gems, Rebirths, Dragons, World2Unlocked}
local followerModels = {} -- [Player] = {Model, ...}
local lastActionAt = {} -- [Player] = {[aksi]=clock} debounce per aksi
local loadFailed = {} -- [Player]=true: load gagal, JANGAN timpa save lama
local savingPlayers = {} -- [Player]=true: save sedang berjalan
local saveDirty = {} -- [Player]=true: ada perubahan saat save berjalan
local saveScheduled = {} -- [Player]=true: requestSave sudah terjadwal
local sessionLock = {} -- [Player]=sessionId: session lock milik sesi ini
local serverClosing = false -- BindToClose berjalan: tolak load baru
local SESSION_LOCK_TTL = 120 -- detik; crash = lock kedaluwarsa sendiri
local SESSION_LOCK_REFRESH = 60 -- detik; refresh jauh sebelum TTL habis
local rebirthArmedAt = {} -- [Player]=clock konfirmasi Rebirth via pad
local MAX_CURRENCY = 1000000000000000 -- 1e15, jauh di atas ekonomi normal

local dragonsRoot = Workspace:FindFirstChild("PlayerDragons")
if not dragonsRoot then
	dragonsRoot = Instance.new("Folder")
	dragonsRoot.Name = "PlayerDragons"
	dragonsRoot.Parent = Workspace
end

local function notify(player, message, color, kind, dragonName,
	rarityName, power)
	notifyRemote:FireClient(player, message, color, kind, dragonName,
		rarityName, power)
end

-- Suara sintesis sendiri, diunggah sebagai aset audio milik pengguna
-- (Patch 2). Diputar di posisi part agar terasa di dunia.
local SOUND_IDS = {
	coin = "rbxassetid://117283408446470",
	pop = "rbxassetid://124457035147034",
	hatch = "rbxassetid://91610728924550",
	breakSound = "rbxassetid://118735439506224",
}

local function playSoundAt(position, soundName, volume)
	local holder = Instance.new("Part")
	holder.Name = "SoundHolder"
	holder.Size = Vector3.new(0.5, 0.5, 0.5)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CFrame = CFrame.new(position)
	holder.Parent = Workspace
	local sound = Instance.new("Sound")
	sound.SoundId = SOUND_IDS[soundName]
	sound.Volume = volume or 0.6
	sound.RollOffMaxDistance = 70
	sound.Parent = holder
	sound:Play()
	task.delay(2, function()
		holder:Destroy()
	end)
end

-- Ledakan partikel singkat hemat performa.
-- 0.0.27 batas global: maks 20 burst/detik di seluruh server agar
-- farming ramai tidak membanjiri HP/kuota.
local burstWindowStart = 0
local burstWindowCount = 0
local function particleBurst(position, color, count, speed)
	local now = os.clock()
	if now - burstWindowStart >= 1 then
		burstWindowStart = now
		burstWindowCount = 0
	end
	burstWindowCount += 1
	if burstWindowCount > 20 then
		return
	end
	local holder = Instance.new("Part")
	holder.Name = "ParticleBurst"
	holder.Size = Vector3.new(0.6, 0.6, 0.6)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CFrame = CFrame.new(position)
	holder.Parent = Workspace
	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(color)
	particles.Rate = 0
	particles.Lifetime = NumberRange.new(0.45, 0.9)
	particles.Speed = NumberRange.new(speed * 0.6, speed)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Size = NumberSequence.new(0.4)
	particles.LightEmission = 0.7
	particles.Parent = holder
	particles:Emit(math.min(count, 12)) -- 0.0.25 cap partikel (Antigravity)
	task.delay(1.2, function()
		holder:Destroy()
	end)
end

-- 0.0.10 SKILL TREE: level skill pemain + bonus berbatasnya.
local function skillLevel(data, skillId)
	if data and type(data.Skills) == "table" then
		return math.max(0, math.floor(tonumber(data.Skills[skillId]) or 0))
	end
	return 0
end

local function skillBonus(data, skillId)
	return Config.SkillBonus(skillId, skillLevel(data, skillId))
end

-- Bonus Gold kini hanya dari skill Kekayaan (maks +50%),
-- bukan lagi +50% per Rebirth yang merusak ekonomi.
local function goldMultiplier(data)
	return 1 + skillBonus(data, "Kekayaan")
end

-- Power naga non-God terkuat milik pemain; patokan power God Tier.
-- God tidak dihitung di sini agar tidak rekursi antar-God.
local function strongestNonGodPower(data)
	local strongest = 0
	if data then
		for _, dragon in ipairs(data.Dragons) do
			if dragon.Rarity ~= "God" then
				local power = math.floor(Config.BaseDragonPower
					* (dragon.PowerMultiplier or 1)
					* (dragon.MapPowerMultiplier or 1))
				strongest = math.max(strongest, power)
			end
		end
	end
	if strongest <= 0 then
		return Config.BaseDragonPower
	end
	return strongest
end

-- Power = BaseDragonPower x multiplier rarity x multiplier map asal
-- naga ditetaskan. God: GodPercent% dari naga non-God terkuat saat ini.
local function dragonPower(dragon, data)
	if dragon.Rarity == "God" then
		local percent = tonumber(dragon.GodPercent) or 50
		return math.max(1, math.floor(
			strongestNonGodPower(data) * percent / 100))
	end
	return math.floor(Config.BaseDragonPower
		* (dragon.PowerMultiplier or 1)
		* (dragon.MapPowerMultiplier or 1))
end

-- Equip limit: hanya 6 naga terkuat yang terpasang dan power-nya
-- dihitung. Ini kunci agar koleksi besar tidak membuat pemain terlalu
-- cepat menyelesaikan semua map.
-- Urutan naga deterministik: power turun, seri dipecah nama/rarity/map
-- agar daftar koleksi, penanda terpasang, dan pilihan equip konsisten
-- (table.sort tidak stabil untuk power yang sama). Power dihitung
-- sekali per naga, bukan di tiap perbandingan sort.
local function sortedDragons(data)
	local entries = {}
	for _, dragon in ipairs(data.Dragons) do
		table.insert(entries,
			{ Dragon = dragon, Power = dragonPower(dragon, data) })
	end
	table.sort(entries, function(a, b)
		if a.Power ~= b.Power then
			return a.Power > b.Power
		end
		local nameA, nameB = tostring(a.Dragon.Name), tostring(b.Dragon.Name)
		if nameA ~= nameB then
			return nameA < nameB
		end
		local rarityA = tostring(a.Dragon.Rarity)
		local rarityB = tostring(b.Dragon.Rarity)
		if rarityA ~= rarityB then
			return rarityA < rarityB
		end
		return (a.Dragon.MapId or 1) < (b.Dragon.MapId or 1)
	end)
	return entries
end

local function equipLimit(data)
	return Config.MaxEquippedDragons
		+ math.clamp(math.floor(tonumber(data.ExtraSlots) or 0), 0, 3)
end

local function equippedDragons(data)
	local equipped = {}
	local limit = equipLimit(data)
	for index, entry in ipairs(sortedDragons(data)) do
		if index > limit then
			break
		end
		table.insert(equipped, entry.Dragon)
	end
	return equipped
end

local function totalPower(data)
	local total = 0
	local limit = equipLimit(data)
	for index, entry in ipairs(sortedDragons(data)) do
		if index > limit then
			break
		end
		total += entry.Power
	end
	-- 0.0.19 hard cap: multiplier damage skill maks x1,40.
	local damageMult = math.min(1.40,
		1 + skillBonus(data, "Kekuatan"))
	total = math.floor(total * damageMult)
	return math.max(total, Config.BaseDragonPower)
end

local function syncStats(player)
	local data = playerData[player]
	if not data then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		leaderstats.Gold.Value = data.Gold
		leaderstats.Gems.Value = data.Gems
		leaderstats.Rebirths.Value = data.Rebirths
	end
	-- Satu sort untuk power, koleksi 12 terkuat, dan jumlah terpasang
	-- (sebelumnya 3 sort tiap syncStats, termasuk tiap kill minion).
	local entries = sortedDragons(data)
	local limit = equipLimit(data)
	local powerTotal = 0
	local dragonList = {}
	for index, entry in ipairs(entries) do
		if index <= limit then
			powerTotal += entry.Power
		end
		if index <= 12 then
			-- Format: Nama|Rarity|Power|Terpasang(1/0). Pemisah
			-- dibuang dari nama agar parsing client tidak rusak.
			local safeName = tostring(entry.Dragon.Name)
				:gsub("[|;]", " ")
			table.insert(dragonList, safeName .. "|"
				.. tostring(entry.Dragon.Rarity) .. "|"
				.. math.floor(entry.Power) .. "|"
				.. (index <= limit and "1" or "0"))
		end
	end
	powerTotal = math.floor(powerTotal
		* (1 + skillBonus(data, "Kekuatan")))
	player:SetAttribute("DragonPower",
		math.max(powerTotal, Config.BaseDragonPower))
	player:SetAttribute("DragonCount", #data.Dragons)
	player:SetAttribute("DragonList", table.concat(dragonList, ";"))
	player:SetAttribute("EquippedDragonCount",
		math.min(limit, #entries))
	local unlockedMaps = { "1" }
	for mapId = 2, 6 do
		if data.Unlocked and data.Unlocked[mapId] == true then
			table.insert(unlockedMaps, tostring(mapId))
		end
	end
	player:SetAttribute("UnlockedMaps", table.concat(unlockedMaps, ","))
	player:SetAttribute("GoldMultiplier", goldMultiplier(data))
	player:SetAttribute("World2Unlocked", data.World2Unlocked)
	player:SetAttribute("LuckPotions", data.LuckPotions or 0)
	player:SetAttribute("ExtraSlots", data.ExtraSlots or 0)
	player:SetAttribute("AutoHatch", data.AutoHatch == true)
	player:SetAttribute("AutoHatchOwned", data.AutoHatchOwned == true)
	player:SetAttribute("DragonTrail", data.Trail == true)
	player:SetAttribute("LuckUntil", data.LuckUntil or 0)
	player:SetAttribute("RebirthPoints", data.RebirthPoints or 0)
	player:SetAttribute("SessionLockState",
		loadFailed[player] and "unsaved"
			or (sessionLock[player] and "locked" or "loading"))
	for _, skill in ipairs(Config.SkillTree) do
		player:SetAttribute("Skill_" .. skill.Id,
			skillLevel(data, skill.Id))
	end
end

-- Kecepatan jalan dari skill Kecepatan (maks +10%).
local function applyWalkSpeed(player)
	local data = playerData[player]
	local character = player.Character
	local humanoid = character
		and character:FindFirstChildOfClass("Humanoid")
	if data and humanoid then
		humanoid.WalkSpeed = 16 * (1 + skillBonus(data, "Kecepatan"))
	end
end

local function addGold(player, baseAmount)
	local data = playerData[player]
	if not data then
		return 0
	end
	local base = tonumber(baseAmount) or 0
	if base ~= base or base == math.huge or base <= 0 then
		return 0
	end
	local amount = math.floor(base * goldMultiplier(data))
	data.Gold = math.min(MAX_CURRENCY, (data.Gold or 0) + amount)
	syncStats(player)
	return amount
end

-- Model naga sederhana dari Part bawaan (bola badan/kepala, sayap wedge).
local function makeDragonPart(parent, name, shape, size, offset, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = CFrame.new(offset)
	part.Parent = parent
	return part
end


-- Model naga Blender per map (upload aset pemilik, lolos moderasi).
local DRAGON_ASSETS = {
	[1] = 120563992219989, [2] = 127069023633228,
	[3] = 129236259110646, [4] = 111165022397654,
	[5] = 85337917476082, [6] = 136789689865761,
}
-- Warna tema map untuk fallback part selama template belum termuat,
-- agar naga tidak pernah terlihat polos/belum berwarna.
local MAP_BODY_COLORS = {
	[1] = Color3.fromRGB(64, 217, 77), [2] = Color3.fromRGB(89, 191, 255),
	[3] = Color3.fromRGB(255, 89, 26), [4] = Color3.fromRGB(13, 166, 230),
	[5] = Color3.fromRGB(255, 191, 64), [6] = Color3.fromRGB(128, 64, 242),
}
-- 0.0.13: template naga MeshPart tertanam di ServerStorage oleh builder.
-- LoadAsset async lama gagal/lambat di HP pengguna (model tidak terlihat).
local dragonTemplates = {}
do
	local folder = game:GetService("ServerStorage")
		:FindFirstChild("DragonTemplates")
	for mapId = 1, 6 do
		local template = folder
			and folder:FindFirstChild("DragonTemplate" .. mapId)
		if template then
			dragonTemplates[mapId] = template
		else
			warn("[HatchADragon] Template naga tertanam hilang, map", mapId)
		end
	end
end


-- ===== 0.0.3: prop Blender ikonik (aset milik pengguna) =====
local PROP_ASSETS = {
	eggstand_pink = 93314140958164,
	eggstand_gold = 105513082757207,
	tree = 113726033592255,
	pine = 118371315914613,
	crystal_ice = 78901917370452,
	lavarock = 87069442298106,
	coral = 106711208466064,
	cloud = 97776453066431,
	galaxy_crystal = 77809060501166,
	gate = 91312852437969,
	coin = 72977925791708,
	chest = 71660462913664,
	house = 131573685123860,
	minion = 91148684600913,
	minion_elite = 130312654082302,
}
local propTemplates = {}
local breakableModels = {} -- [object] = {Model=, Height=, Spin=bool}
local propsFolder = Instance.new("Folder")
propsFolder.Name = "BlenderProps"
propsFolder.Parent = Workspace

local function cleanModel(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end
	return model
end

-- Tempatkan clone prop: skala ke tinggi target, alas di baseY.
local function placeProp(name, x, z, height, rotY, baseY)
	local template = propTemplates[name]
	if not template then
		return nil
	end
	local model = template:Clone()
	model.Name = "Prop_" .. name
	local _, size = model:GetBoundingBox()
	if size.Y > 0 then
		pcall(function()
			model:ScaleTo(height / size.Y)
		end)
	end
	local bbCF, bbSize = model:GetBoundingBox()
	local offset = model:GetPivot():Inverse() * bbCF
	local desired = CFrame.new(x, (baseY or 0) + bbSize.Y / 2, z)
		* CFrame.Angles(0, math.rad(rotY or 0), 0)
	model:PivotTo(desired * offset:Inverse())
	model.Parent = propsFolder
	return model
end

local function placeAllProps()
	-- Stand telur: pink biasa, gold untuk telur GOLD.
	local stands = {
		{ "eggstand_pink", -40, 14 }, { "eggstand_gold", -40, -14 },
		{ "eggstand_pink", -58, -180 }, { "eggstand_gold", -58, -208 },
		{ "eggstand_pink", 230, -14 }, { "eggstand_gold", 245, -14 },
		{ "eggstand_gold", 275, -14 }, { "eggstand_pink", 290, -14 },
	}
	for _, cz in ipairs({ -400, -600, -800, -1000 }) do
		table.insert(stands, { "eggstand_pink", -58, cz + 20 })
		table.insert(stands, { "eggstand_gold", -58, cz - 8 })
	end
	for i, x in ipairs({ 215, 245, 275, 305 }) do
		table.insert(stands, { "eggstand_pink", x, -38 })
		table.insert(stands, { "eggstand_gold", x, -64 })
	end
	for _, stand in ipairs(stands) do
		placeProp(stand[1], stand[2], stand[3], 13.5, 0)
	end
	-- Gerbang lengkung chunky di tiap perbatasan map.
	placeProp("gate", 0, -80, 24, 0)
	placeProp("gate", 0, -266, 24, 0)
	for _, cz in ipairs({ -400, -600, -800 }) do
		placeProp("gate", 0, cz - 66, 24, 0)
	end
	-- Rumah cozy Map 1 menghadap plaza.
	placeProp("house", 64, 30, 16, 90)
	-- Pohon bulat Map 1 + World Home.
	for _, pos in ipairs({ { -76, 52 }, { 76, -52 }, { -76, -52 },
		{ -76, 8 }, { 76, 8 }, { 204, 28 }, { 316, 28 },
		{ 204, -54 }, { 316, -54 } }) do
		placeProp("tree", pos[1], pos[2], 14, pos[1] * 3 % 360)
	end
	-- Prop tema per map di empat sudut.
	local themes = {
		{ "pine", -200, 16 }, { "lavarock", -400, 12 },
		{ "coral", -600, 12 }, { "cloud", -800, 11 },
		{ "galaxy_crystal", -1000, 14 },
	}
	for _, theme in ipairs(themes) do
		for _, pos in ipairs({ { -76, 44 }, { 76, 44 },
			{ -76, -44 }, { 76, -44 }, { -76, 0 }, { 76, 0 } }) do
			placeProp(theme[1], pos[1], theme[2] + pos[2], theme[3],
				pos[1] + pos[2])
		end
	end
	placeProp("crystal_ice", -34, -148, 12, 20)
	placeProp("crystal_ice", 34, -148, 12, -20)
	placeProp("tree", -70, -20, 10, 0, 26)
	placeProp("tree", 72, 6, 10, 40, 30)
	-- 0.0.9: lengkung gerbang Blender di mulut AREA FARMING tiap map,
	-- prop tema ekstra mengapit plaza, rumah + pohon World Home.
	for _, cz in ipairs({ 0, -200, -400, -600, -800, -1000 }) do
		placeProp("gate", 0, cz - 26, 17, 0)
	end
	local plazaThemes = {
		{ "tree", 0 }, { "pine", -200 }, { "lavarock", -400 },
		{ "coral", -600 }, { "cloud", -800 },
		{ "galaxy_crystal", -1000 },
	}
	for _, theme in ipairs(plazaThemes) do
		placeProp(theme[1], -30, theme[2] + 58, 12, 25)
		placeProp(theme[1], 30, theme[2] + 58, 12, -25)
		placeProp(theme[1], -78, theme[2] + 24, 13, 60)
		placeProp(theme[1], 78, theme[2] + 24, 13, -60)
	end
	placeProp("house", 318, -16, 14, -90)
	placeProp("tree", 202, -70, 13, 15)
	placeProp("tree", 318, -70, 13, -15)
	placeProp("tree", 198, 52, 13, 40)
	placeProp("tree", 322, 52, 13, -40)
end

-- Pasang model Blender ke breakable/minion: part asli jadi tak terlihat
-- (tetap menerima klik/sentuhan), model mengikuti posisinya.
local function attachBreakableModel(object, propName, height, spin)
	local template = propTemplates[propName]
	if not template or breakableModels[object] then
		return
	end
	local model = template:Clone()
	model.Name = "Visual"
	local _, size = model:GetBoundingBox()
	if size.Y > 0 then
		pcall(function()
			model:ScaleTo(height / size.Y)
		end)
	end
	model.Parent = object
	local _, scaledSize = model:GetBoundingBox()
	breakableModels[object] = { Model = model, Height = height,
		Spin = spin == true,
		BaseScale = scaledSize.Y > 0 and height / scaledSize.Y or 1 }
	object:SetAttribute("OriginalTransparency", 1)
	object.Transparency = 1
	for _, child in ipairs(object:GetChildren()) do
		if child:IsA("BasePart") then
			child:SetAttribute("OriginalTransparency", 1)
			child.Transparency = 1
		end
	end
end

local function attachAllBreakableModels()
	-- 0.0.5: farming hanya melawan minion; tidak ada koin/peti.
	local folder = Workspace:FindFirstChild("Minions")
	if folder then
		for _, object in ipairs(folder:GetChildren()) do
			if object:IsA("BasePart") then
				local elite = object.Name:find("Elite") ~= nil
				attachBreakableModel(object,
					elite and "minion_elite" or "minion",
					elite and 4 or 2.75, false)
			end
		end
	end
end

-- 0.0.13: prop sudah tertanam sebagai MeshPart di Workspace oleh builder;
-- visual minion tertanam sebagai child "Visual". Tidak ada LoadAsset lagi.
local function attachEmbeddedMinionVisuals()
	local folder = Workspace:FindFirstChild("Minions")
	if not folder then
		warn("[HatchADragon] Folder Minions tidak ditemukan")
		return
	end
	local attached, missing = 0, 0
	for _, object in ipairs(folder:GetChildren()) do
		if object:IsA("BasePart") then
			local visual = object:FindFirstChild("Visual")
			if visual and visual:IsA("MeshPart") then
				local elite = object.Name:find("Elite") ~= nil
				-- 0.0.17: minion diperkecil ~45% (5->2.75 stud,
				-- elite 7->4) agar tidak menutupi layar HP.
				local crest = Instance.new("Part")
				crest.Name = "MinionCrest"
				crest.Shape = Enum.PartType.Wedge
				crest.Size = Vector3.new(0.35, elite and 1.3 or 0.9, 1.1)
				crest.Color = elite and Color3.fromRGB(255, 205, 60)
					or Color3.fromRGB(255, 90, 90)
				crest.Material = Enum.Material.Neon
				crest.Anchored = true
				crest.CanCollide = false
				crest.CanQuery = false
				crest.CanTouch = false
				crest.Parent = object
				-- 0.0.31 bayangan bulat minion (tanpa shadow map berat).
				local mshadow = Instance.new("Part")
				mshadow.Name = "MinionShadow"
				mshadow.Shape = Enum.PartType.Cylinder
				mshadow.Size = Vector3.new(0.12, elite and 4.6 or 3.4, elite and 4.6 or 3.4)
				mshadow.Color = Color3.fromRGB(35, 40, 65)
				mshadow.Transparency = 0.55
				mshadow.Anchored = true
				mshadow.CanCollide = false
				mshadow.CanQuery = false
				mshadow.CanTouch = false
				mshadow.Parent = object
				breakableModels[object] = {
					Crest = crest,
					Shadow = mshadow,
					Model = visual,
					Height = elite and 4 or 2.75,
					BaseHeight = elite and 4 or 2.75,
					BaseSize = visual.Size,
					Spin = false,
				}
				visual:SetAttribute("OriginalTransparency", 0)
				object:SetAttribute("OriginalTransparency", 1)
				object.Transparency = 1
				attached += 1
			else
				missing += 1
				warn("[HatchADragon] Visual minion tertanam hilang:",
					object.Name)
			end
		end
	end
	print("[HatchADragon] Visual minion tertanam:", attached,
		"hilang:", missing)
end
attachEmbeddedMinionVisuals()

-- Sinkronkan visual breakable/minion ke posisi part-nya.
local function syncBreakableModel(object, spinAngle, pitch, roll)
	local entry = breakableModels[object]
	if not entry or not entry.Model.Parent then
		return
	end
	local model = entry.Model
	if model:IsA("BasePart") then
		local y = object.Position.Y
			+ (entry.Height / 2 - object.Size.Y / 2)
		-- 0.0.24 DEFINITIF: GLB wajah +Z (mata z=+1,518, ekor
		-- z=-1,668 terukur dari file), tetapi konversi upload
		-- Open Cloud membalik Z: wajah lokal Roblox -Z. Yaw pi
		-- lama = flip ganda (pemilik: membelakangi). facing=
		-- atan2(-look.X,-look.Z) memetakan -Z ke target, jadi
		-- tanpa pi dot(wajah, target)=+1. Pitch/roll dinegasikan.
		model.CFrame = CFrame.new(object.Position.X, y, object.Position.Z)
			* CFrame.Angles(-(pitch or 0), spinAngle or 0,
				-(roll or 0))
		local ring = object:FindFirstChild("RarityRing")
		if ring then
			ring.CFrame = CFrame.new(object.Position.X, 0.35,
				object.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
		end
		if entry.Shadow then
			entry.Shadow.CFrame = CFrame.new(object.Position.X, 0.32, object.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
		end
		if entry.Crest then
			entry.Crest.CFrame = CFrame.new(object.Position.X,
				y + entry.Height / 2 + 0.35, object.Position.Z)
				* CFrame.Angles(-(pitch or 0), spinAngle or 0,
					-(roll or 0))
		end
		return
	end
	local bbCF, bbSize = model:GetBoundingBox()
	local offset = model:GetPivot():Inverse() * bbCF
	local y = object.Position.Y
	if object.Parent and object.Parent.Name == "Minions" then
		y = bbSize.Y / 2
	end
	local desired = CFrame.new(object.Position.X, y, object.Position.Z)
		* CFrame.Angles(0, spinAngle or 0, 0)
	model:PivotTo(desired * offset:Inverse())
	local ring = object:FindFirstChild("RarityRing")
	if ring then
		ring.CFrame = CFrame.new(object.Position.X, 0.35,
			object.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
	end
end

local function buildDragonModel(dragon)
	-- Gaya chibi 3D ala pet simulator: badan kubus membulat, wajah besar
	-- di depan, tanduk kecil, sayap kelelawar mungil, kaki pendek.
	local rarity = Config.GetRarity(dragon.Rarity)
	local template = dragonTemplates[dragon.MapId or 1]
	if template then
		-- 0.0.23: mesh chibi IMUT (kepala besar bulat, mata besar,
		-- pipi pink, badan mungil) garang secukupnya; rarity makin
		-- tinggi makin besar/garang. Ukuran keseluruhan diturunkan
		-- ~40% dari 0.0.22 agar tidak memenuhi layar HP.
		local model = template:Clone()
		model.Name = dragon.Name
		local mapId = dragon.MapId or 1
		local rank = ({ Basic = 1, Uncommon = 2, Rare = 3, Epic = 4,
			Legendary = 5, Mythical = 6, Secret = 7, God = 8 })[rarity.Name] or 1
		local rarityScale = {
			-- 0.0.26 lebih kecil agar tidak makan space; God terbesar.
			Basic = 0.38, Uncommon = 0.45, Rare = 0.53, Epic = 0.62,
			Legendary = 0.73, Mythical = 0.86, Secret = 1.0, God = 1.18,
		}
		local scale = rarityScale[rarity.Name] or 0.72
		if rarity.Name == "God" then
			local variant = dragon.GodVariant or "Normal"
			scale = variant == "Exclusive" and 1.48
				or variant == "Limited" and 1.32 or 1.18
		end
		local body = model:FindFirstChildWhichIsA("BasePart", true)
		if body then
			model.PrimaryPart = body
		end
		pcall(function() model:ScaleTo(scale) end)
		-- 0.0.24: wajah lokal Roblox -Z, lookAt murni, MeshYaw 0.
		model:SetAttribute("MeshYaw", 0)
		model:SetAttribute("MapId", mapId)
		model:SetAttribute("RarityRank", rank)
		model:SetAttribute("DragonScale", scale)
		local accent = rarity.Color
		local wing = rarity.WingColor
		local gold = Color3.fromRGB(255, 220, 90)
		-- Tint makin pekat/menyala per rarity (Basic pucat jinak).
		local tints = {
			Basic = Color3.fromRGB(235, 238, 235),
			Uncommon = Color3.fromRGB(190, 255, 190),
			Rare = Color3.fromRGB(140, 195, 255),
			Epic = Color3.fromRGB(225, 150, 255),
			Legendary = Color3.fromRGB(255, 190, 110),
			Mythical = Color3.fromRGB(170, 130, 255),
			Secret = Color3.fromRGB(255, 140, 230),
			God = Color3.fromRGB(255, 232, 150),
		}
		if body then
			body.Color = tints[rarity.Name] or tints.Basic
			if rank >= 5 then
				local glow = Instance.new("PointLight")
				glow.Color = accent
				glow.Brightness = 0.6 + rank * 0.22
				glow.Range = 7 + rank
				glow.Parent = body
			end
		end
		-- Overlay 0.0.24: wajah/kepala -Z lokal, ekor +Z; orn()
	-- mencerminkan z dari desain lama agar ornamen di wajah.
		-- Ukuran overlay ikut scale naga; faktor garang f naik rank.
		local f = 0.62 + rank * 0.11 -- Basic 0,77 ... Secret 2,09
		local function orn(name, shape, size, pos, color, material, rot, transp)
			local piece = Instance.new("Part")
			piece.Name = name
			piece.Shape = shape
			piece.Size = size * scale
			piece.Color = color
			piece.Material = material or Enum.Material.SmoothPlastic
			piece.Anchored = true
			piece.CanCollide = false
			piece.CanQuery = false
			piece.CanTouch = false
			piece.Transparency = transp or 0
			local mpos = Vector3.new(pos.X, pos.Y, -pos.Z) * scale
			local mrot = CFrame.new()
			if rot then
				local rx, ry, rz = rot:ToEulerAnglesXYZ()
				mrot = CFrame.Angles(-rx, -ry, rz)
			end
			piece.CFrame = CFrame.new(mpos) * mrot
			piece.Parent = model
			return piece
		end
		-- 0.0.26 rahang bawah: membuka-menutup saat menggigit.
		orn("LowerJaw", Enum.PartType.Wedge,
			Vector3.new(0.78, 0.24, 0.72),
			Vector3.new(0, -0.34, 1.16),
			Color3.fromRGB(255, 170, 190), nil,
			CFrame.Angles(math.rad(8), 0, 0))
		-- Cincin rarity di bawah: makin besar dan menyala per rank.
		orn("RarityRing", Enum.PartType.Cylinder,
			Vector3.new(0.16, 2.2 + rank * 0.28, 2.2 + rank * 0.28),
			Vector3.new(0, -1.35, -0.1), accent,
			rank >= 3 and Enum.Material.Neon or nil,
			CFrame.Angles(0, 0, math.rad(90)), 0.32 - rank * 0.02)
		-- Wajah garang bertingkat di kepala (z ~ +2,1).
		for _, side in ipairs({ -1, 1 }) do
			orn("AngryBrow", Enum.PartType.Wedge,
				Vector3.new(0.85, 0.30, 0.34) * f,
				Vector3.new(0.40 * side, 0.66, 1.08),
				Color3.fromRGB(26, 28, 46), nil,
				CFrame.Angles(0, math.rad(18 * side), math.rad(-34 * side)))
			orn("AngryEye", Enum.PartType.Ball,
				Vector3.new(0.34, 0.13, 0.16) * f,
				Vector3.new(0.42 * side, 0.46, 1.20),
				rank >= 4 and Color3.fromRGB(255, 60, 60)
					or Color3.fromRGB(255, 140, 40),
				Enum.Material.Neon,
				CFrame.Angles(0, 0, math.rad(-22 * side)))
			-- 0.0.33 mesh chunky: mata/pipi/perut di mesh
			if rank >= 6 then
				-- Sayap galaxy berbintang Secret/God (target).
				for wi = 1, 3 do
					orn("WingStar" .. wi, Enum.PartType.Ball,
						Vector3.new(0.34, 0.34, 0.12),
						Vector3.new((1.5 + wi * 0.85) * side,
							0.95 - wi * 0.28, -0.30),
						Color3.fromRGB(255, 240, 175),
						Enum.Material.Neon)
				end
			end
			orn("FierceFang", Enum.PartType.Wedge,
				Vector3.new(0.20, 0.62, 0.16) * f,
				Vector3.new(0.26 * side, -0.02, 1.28),
				Color3.fromRGB(255, 255, 255), nil,
				CFrame.Angles(math.rad(180), 0, 0))
			-- Tanduk overlay raksasa menyapu belakang (rank>=2,
			-- membesar tegas; Basic hanya tanduk mesh kecil).
			if rank >= 2 then
				orn("GiantHorn", Enum.PartType.Wedge,
					Vector3.new(0.42, 1.5, 0.42) * f,
					Vector3.new(0.50 * side, 0.98, 0.42), wing,
					rank >= 5 and Enum.Material.Neon or nil,
					CFrame.Angles(math.rad(-42), 0, math.rad(-18 * side)))
			end
			-- 0.0.23 sayap overlay SEMUA rarity: inilah sayap yang
			-- mengepak naik-turun jelas saat terbang; membesar per rank.
			do
				orn(side < 0 and "LeftWing" or "RightWing", Enum.PartType.Wedge,
					Vector3.new(2.0, 1.3, 0.14) * (0.82 + rank * 0.07), -- 0.0.33 sayap utama di mesh, overlay flap kecil
					Vector3.new(1.85 * side, 0.42, -0.38), wing,
					rank >= 6 and Enum.Material.Neon or nil,
					CFrame.Angles(0, math.rad(-16 * side),
						math.rad(-32 * side)), rank >= 6 and 0.18 or 0)
			end
		end
		-- Duri punggung raksasa bertingkat (rank>=2).
		if rank >= 2 then
			for i, z in ipairs({ 0.25, -0.15, -0.55, -0.90 }) do
				orn("SpineSpike" .. i, Enum.PartType.Wedge,
					Vector3.new(0.40, 0.85 - i * 0.08, 0.40) * f,
					Vector3.new(0, 0.78 - i * 0.06, z), wing,
					rank >= 5 and Enum.Material.Neon or nil,
					CFrame.Angles(math.rad(26), 0, 0))
			end
		end
		-- Ciri khas map di kepala, membesar per rank.
		local ts = 0.7 + rank * 0.16
		if mapId == 1 then
			orn("LeafSprout", Enum.PartType.Ball,
				Vector3.new(0.85, 0.28, 0.55) * ts,
				Vector3.new(0.28, 1.02, 0.52),
				Color3.fromRGB(95, 220, 120), nil,
				CFrame.Angles(0, 0, math.rad(24)))
			orn("FlowerCore", Enum.PartType.Ball,
				Vector3.new(0.42, 0.42, 0.42) * ts,
				Vector3.new(-0.44, 0.95, 0.60),
				Color3.fromRGB(255, 150, 205), Enum.Material.Neon)
		elseif mapId == 2 then
			for i, dx in ipairs({ -0.45, 0, 0.45 }) do
				orn("IceCrystal" .. i, Enum.PartType.Wedge,
					Vector3.new(0.36, 1.15 - math.abs(dx) * 0.7, 0.36) * ts,
					Vector3.new(dx, 1.18 - math.abs(dx) * 0.30, 0.48),
					Color3.fromRGB(165, 232, 255), Enum.Material.Neon,
					CFrame.Angles(math.rad(12), 0, math.rad(-18 * dx * 2)))
			end
		elseif mapId == 3 then
			for i, dx in ipairs({ -0.36, 0, 0.36 }) do
				orn("Flame" .. i, Enum.PartType.Wedge,
					Vector3.new(0.44, 1.25 - math.abs(dx), 0.44) * ts,
					Vector3.new(dx, 1.16 - math.abs(dx) * 0.35, 0.48),
					i == 2 and Color3.fromRGB(255, 205, 80)
						or Color3.fromRGB(255, 120, 55),
					Enum.Material.Neon,
					CFrame.Angles(math.rad(14), 0, math.rad(-18 * dx * 2)))
			end
		elseif mapId == 4 then
			for i, dx in ipairs({ -0.48, 0, 0.48 }) do
				orn("WaveFin" .. i, Enum.PartType.Ball,
					Vector3.new(0.55, 0.95 - math.abs(dx) * 0.5, 0.20) * ts,
					Vector3.new(dx, 1.05 - math.abs(dx) * 0.30, 0.50),
					Color3.fromRGB(90, 205, 255), Enum.Material.Neon)
			end
		elseif mapId == 5 then
			orn("SkyHalo", Enum.PartType.Cylinder,
				Vector3.new(0.13, 1.5, 1.5) * ts,
				Vector3.new(0, 1.42, 0.50),
				Color3.fromRGB(255, 220, 110), Enum.Material.Neon,
				CFrame.Angles(0, 0, math.rad(90)), 0.15)
			for i = 0, 4 do
				local ang = i / 5 * math.pi * 2
				orn("CloudPuff" .. i, Enum.PartType.Ball,
					Vector3.new(0.55, 0.42, 0.55) * ts,
					Vector3.new(math.cos(ang) * 0.62, 0.88,
						0.50 + math.sin(ang) * 0.48),
					Color3.fromRGB(255, 255, 255))
			end
		else
			for i, pos in ipairs({ { -0.85, 1.75 }, { 0.88, 1.95 }, { 0, 2.25 } }) do
				orn("GalaxyStar" .. i, Enum.PartType.Ball,
					Vector3.new(0.36, 0.36, 0.18) * ts,
					Vector3.new(pos[1] * 0.8, pos[2] - 0.85, 0.55),
					Color3.fromRGB(255, 240, 170), Enum.Material.Neon)
			end
		end
		-- Ornamen rarity tinggi: permata, mahkota, halo, aura.
		if rank >= 4 and rarity.Name ~= "God" then
			local gem = orn("ForeheadGem", Enum.PartType.Ball,
				Vector3.new(0.5, 0.5, 0.3) * (0.7 + rank * 0.12),
				Vector3.new(0, 0.78, 1.18), wing, Enum.Material.Neon)
			local sparkles = Instance.new("ParticleEmitter")
			sparkles.Rate = math.min(8, 2 + rank) -- 0.0.25 aura maks 8/dtk
			sparkles.Lifetime = NumberRange.new(0.5, 1)
			sparkles.Speed = NumberRange.new(0.6, 1.4)
			sparkles.Color = ColorSequence.new(accent)
			sparkles.LightEmission = 1
			sparkles.Parent = gem
		end
		if rank >= 5 and rarity.Name ~= "God" then
			for i = 0, 4 do
				local ang = i / 5 * math.pi * 2
				orn("GoldCrown" .. i, Enum.PartType.Wedge,
					Vector3.new(0.34, 0.95, 0.34) * (0.7 + rank * 0.12),
					Vector3.new(math.cos(ang) * 0.48, 1.12,
						0.50 + math.sin(ang) * 0.48),
					gold, Enum.Material.Neon)
			end
		end
		if rank >= 6 and rarity.Name ~= "God" then
			orn("MythicHalo", Enum.PartType.Cylinder,
				Vector3.new(0.15, 2.1, 2.1),
				Vector3.new(0, 1.62, 0.50),
				Color3.fromRGB(255, 235, 150), Enum.Material.Neon,
				CFrame.Angles(0, 0, math.rad(90)), 0.18)
		end
		if rank >= 5 then
			-- Aura makin kuat: Legendary tipis, Secret/God pekat.
			orn("RarityAura", Enum.PartType.Ball,
				Vector3.new(3.0, 2.6, 3.4), Vector3.new(0, 0.1, 0),
				accent, Enum.Material.Neon, nil,
				0.92 - (rank - 5) * 0.07)
		end
		if rank == 7 then
			for i = 0, 5 do
				local ang = i / 6 * math.pi * 2
				orn("OrbitStar" .. i, Enum.PartType.Ball,
					Vector3.new(0.42, 0.42, 0.42),
					Vector3.new(math.cos(ang) * 1.8,
						0.7 + math.sin(ang * 2) * 0.55,
						0.1 + math.sin(ang) * 1.8),
					Color3.fromRGB(255, 240, 170), Enum.Material.Neon)
			end
		end
		if rarity.Name == "God" then
			local variant = dragon.GodVariant or "Normal"
			local mapColor = MAP_BODY_COLORS[mapId] or accent
			local auraColor = variant == "Exclusive"
				and Color3.fromRGB(190, 140, 255)
				or variant == "Limited" and gold or mapColor
			if variant ~= "Normal" then
				orn("GodSwirlRing", Enum.PartType.Cylinder,
					Vector3.new(0.16, 5.2, 5.2), Vector3.new(0, 0.1, 0),
					auraColor, Enum.Material.Neon,
					CFrame.Angles(math.rad(24), 0, math.rad(90)), 0.3)
			end
			local crownColor = variant == "Normal" and mapColor or gold
			for i = 0, 4 do
				local ang = i / 5 * math.pi * 2
				local cx = math.cos(ang) * 0.58
				local cz = 0.50 + math.sin(ang) * 0.48
				if variant == "Exclusive" then
					orn("GodStarCrown" .. i, Enum.PartType.Ball,
						Vector3.new(0.46, 0.46, 0.46),
						Vector3.new(cx, 1.28, cz),
						Color3.fromRGB(255, 240, 170), Enum.Material.Neon)
				else
					orn("GodCrown" .. i, Enum.PartType.Wedge,
						Vector3.new(0.34, 0.9, 0.34),
						Vector3.new(cx, 1.16, cz),
						crownColor, Enum.Material.Neon)
				end
			end
		end
		-- 0.0.23 ujung ekor overlay: 3 segmen bergelombang sinus
		-- berdelay mengikuti kepakan (animasi terbang sungguhan).
		for i = 1, 3 do
			orn("TailSeg" .. i, Enum.PartType.Ball,
				Vector3.new(0.42 - i * 0.07, 0.42 - i * 0.07, 0.42 - i * 0.07),
				Vector3.new(0.35 + i * 0.22, -0.35 + i * 0.30, -1.05 - i * 0.28),
				accent, rank >= 5 and Enum.Material.Neon or nil)
		end
		if body then
			local billboard = Instance.new("BillboardGui")
			billboard.Name = "DragonTag"
			billboard.Size = UDim2.new(2.3, 0, 0.66, 0)
			billboard.StudsOffset = Vector3.new(0, 2.15, 0)
			billboard.AlwaysOnTop = true
			billboard.MaxDistance = 42
			billboard.Parent = body
			local label = Instance.new("TextLabel")
			label.Size = UDim2.new(1, 0, 1, 0)
			label.BackgroundTransparency = 1
			label.Text = dragon.Name .. "\n" .. rarity.Name
			label.TextColor3 = tints[rarity.Name]
				or Color3.fromRGB(255, 255, 255)
			label.TextStrokeTransparency = 0.25
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.Parent = billboard
		end
		return model
	end
	local bodyColor = MAP_BODY_COLORS[dragon.MapId or 1] or rarity.Color
	local wingColor = rarity.WingColor
	local model = Instance.new("Model")
	model.Name = dragon.Name

	local function part(name, shape, size, pos, color, material, rotation)
		local piece = Instance.new("Part")
		piece.Name = name
		piece.Shape = shape
		piece.Size = size
		piece.Color = color
		piece.Material = material or Enum.Material.SmoothPlastic
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.CFrame = CFrame.new(pos) * (rotation or CFrame.new())
		piece.Parent = model
		return piece
	end

	-- Badan bulat chibi (bukan kotak): bola besar + pipi membulat
	local body = part("Body", Enum.PartType.Ball,
		Vector3.new(2.45, 2.35, 2.2), Vector3.new(0, 0, 0), bodyColor)
	for _, side in ipairs({ -1, 1 }) do
		part("Cheek", Enum.PartType.Ball, Vector3.new(0.95, 0.95, 0.95),
			Vector3.new(0.92 * side, -0.28, -0.62), bodyColor)
	end
	part("HeadTop", Enum.PartType.Ball, Vector3.new(1.9, 1.15, 1.8),
		Vector3.new(0, 0.82, -0.12), bodyColor)
	-- Perut terang di depan bawah
	part("Belly", Enum.PartType.Ball, Vector3.new(1.35, 1.25, 0.55),
		Vector3.new(0, -0.52, -0.88), Color3.fromRGB(255, 246, 224))
	-- Mata putih besar + pupil + kilau
	for _, side in ipairs({ -1, 1 }) do
		part("EyeWhite", Enum.PartType.Ball, Vector3.new(0.78, 0.62, 0.34),
			Vector3.new(0.52 * side, 0.38, -1.02),
			Color3.fromRGB(255, 255, 255))
		part("Pupil", Enum.PartType.Ball, Vector3.new(0.38, 0.44, 0.2),
			Vector3.new(0.52 * side, 0.34, -1.18),
			Color3.fromRGB(28, 30, 48))
		part("Sparkle", Enum.PartType.Ball, Vector3.new(0.16, 0.16, 0.1),
			Vector3.new(0.4 * side, 0.52, -1.28),
			Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
		-- Alis tegas miring ke tengah (garang)
		part("Brow", Enum.PartType.Block, Vector3.new(0.85, 0.2, 0.16),
			Vector3.new(0.52 * side, 0.78, -1.08),
			Color3.fromRGB(38, 42, 60), nil,
			CFrame.Angles(0, 0, math.rad(26 * side)))
		-- Pipi merona
		local blush = part("Blush", Enum.PartType.Ball,
			Vector3.new(0.42, 0.26, 0.12),
			Vector3.new(0.92 * side, -0.08, -1.0),
			Color3.fromRGB(255, 150, 180))
		blush.Transparency = 0.35
		-- Lubang hidung
		part("Nostril", Enum.PartType.Ball, Vector3.new(0.11, 0.11, 0.08),
			Vector3.new(0.16 * side, -0.02, -1.06),
			Color3.fromRGB(70, 60, 80))
	end
	-- Moncong membulat + rahang bawah tegas
	part("Muzzle", Enum.PartType.Ball, Vector3.new(1.15, 0.72, 0.7),
		Vector3.new(0, -0.28, -0.95), Color3.fromRGB(255, 246, 224))
	part("Jaw", Enum.PartType.Ball, Vector3.new(0.95, 0.4, 0.6),
		Vector3.new(0, -0.62, -0.88), bodyColor)
	-- Senyum kecil + dua taring
	for i, dx in ipairs({ -0.3, -0.15, 0, 0.15, 0.3 }) do
		part("Smile" .. i, Enum.PartType.Block, Vector3.new(0.16, 0.09, 0.08),
			Vector3.new(dx, -0.3 + math.abs(dx) * 0.55, -1.07),
			Color3.fromRGB(70, 50, 70))
	end
	for _, side in ipairs({ -1, 1 }) do
		part("Fang", Enum.PartType.Wedge, Vector3.new(0.22, 0.52, 0.14),
			Vector3.new(0.3 * side, -0.5, -1.07),
			Color3.fromRGB(255, 255, 255), nil,
			CFrame.Angles(math.rad(180), 0, 0))
	end
	-- Tanduk kecil di kepala + duri tengah
	for _, side in ipairs({ -1, 1 }) do
		part("Horn", Enum.PartType.Wedge, Vector3.new(0.55, 1.35, 0.55),
			Vector3.new(0.78 * side, 1.62, -0.2), wingColor, nil,
			CFrame.Angles(math.rad(-18), 0, math.rad(-24 * side)))
		part("HornTip", Enum.PartType.Wedge, Vector3.new(0.36, 0.95, 0.36),
			Vector3.new(1.08 * side, 2.28, -0.42), wingColor, nil,
			CFrame.Angles(math.rad(-38), 0, math.rad(-42 * side)))
		-- Sirip telinga
		part("EarFin", Enum.PartType.Wedge, Vector3.new(0.14, 0.8, 0.6),
			Vector3.new(1.18 * side, 0.72, -0.35), wingColor, nil,
			CFrame.Angles(0, 0, math.rad(-42 * side)))
	end
	part("HeadSpike", Enum.PartType.Wedge, Vector3.new(0.4, 0.75, 0.4),
		Vector3.new(0, 1.45, -0.1), wingColor)
	-- Sayap kelelawar mungil berlapis (mengepak di Heartbeat)
	for _, side in ipairs({ -1, 1 }) do
		local wingName = side < 0 and "LeftWing" or "RightWing"
		part(wingName, Enum.PartType.Wedge, Vector3.new(3.1, 2.1, 0.16),
			Vector3.new(2.35 * side, 0.75, 0.42), wingColor, nil,
			CFrame.Angles(0, math.rad(18 * side), math.rad(-30 * side)))
		part(wingName .. "Membrane", Enum.PartType.Wedge,
			Vector3.new(2.5, 1.5, 0.1),
			Vector3.new(2.3 * side, 0.42, 0.36),
			Color3.fromRGB(255, 240, 248), nil,
			CFrame.Angles(0, math.rad(18 * side), math.rad(-30 * side)))
		part(wingName .. "Tip", Enum.PartType.Wedge,
			Vector3.new(2.2, 1.5, 0.14),
			Vector3.new(3.6 * side, 0.15, 0.85), wingColor, nil,
			CFrame.Angles(0, math.rad(30 * side), math.rad(-52 * side)))
		-- Tangan mungil
		part("Arm", Enum.PartType.Ball, Vector3.new(0.58, 0.72, 0.58),
			Vector3.new(1.18 * side, -0.62, -0.78), bodyColor)
		-- Kaki pendek
		part("Foot", Enum.PartType.Block, Vector3.new(0.66, 0.45, 0.95),
			Vector3.new(0.58 * side, -1.28, -0.42), bodyColor)
	end
	-- Duri punggung + ekor mungil berujung menyala
	for i, z in ipairs({ 0.35, 0.75, 1.1 }) do
		part("BackSpike" .. i, Enum.PartType.Wedge,
			Vector3.new(0.46, 0.95 - i * 0.14, 0.46),
			Vector3.new(0, 1.18 - i * 0.16, z), wingColor, nil,
			CFrame.Angles(math.rad(24), 0, 0))
	end
	part("Tail", Enum.PartType.Ball, Vector3.new(0.72, 0.62, 1.15),
		Vector3.new(0, -0.62, 1.35), bodyColor)
	part("TailTip", Enum.PartType.Ball, Vector3.new(0.55, 0.55, 0.55),
		Vector3.new(0, -0.35, 1.95), wingColor, Enum.Material.Neon)
	-- Ciri khas tiap map: aksesori unik sesuai asal naga.
	local mapId = dragon.MapId or 1
	if mapId == 1 then
		-- Dragon Meadow: tunas daun + bunga di kepala
		part("SproutStem", Enum.PartType.Cylinder,
			Vector3.new(0.55, 0.12, 0.12), Vector3.new(0.3, 1.72, -0.55),
			Color3.fromRGB(80, 190, 100), nil,
			CFrame.Angles(0, 0, math.rad(90)))
		for _, side in ipairs({ -1, 1 }) do
			part("Leaf", Enum.PartType.Ball, Vector3.new(0.62, 0.22, 0.4),
				Vector3.new(0.3 + 0.3 * side, 2.02, -0.55),
				Color3.fromRGB(95, 220, 120), nil,
				CFrame.Angles(0, 0, math.rad(28 * side)))
		end
		for i = 0, 4 do
			local ang = i / 5 * math.pi * 2
			part("FlowerPetal" .. i, Enum.PartType.Ball,
				Vector3.new(0.3, 0.16, 0.3),
				Vector3.new(-0.62 + math.cos(ang) * 0.26, 1.32,
					-0.72 + math.sin(ang) * 0.26),
				Color3.fromRGB(255, 150, 205))
		end
		part("FlowerCore", Enum.PartType.Ball, Vector3.new(0.28, 0.2, 0.28),
			Vector3.new(-0.62, 1.38, -0.72), Color3.fromRGB(255, 220, 90),
			Enum.Material.Neon)
	elseif mapId == 2 then
		-- Frost Dragon Peaks: mahkota kristal es + topi salju
		part("SnowCap", Enum.PartType.Ball, Vector3.new(1.7, 0.62, 1.6),
			Vector3.new(0, 1.28, -0.15), Color3.fromRGB(245, 252, 255))
		for i, dx in ipairs({ -0.55, 0, 0.55 }) do
			part("IceCrystal" .. i, Enum.PartType.Wedge,
				Vector3.new(0.34, 1.05 - math.abs(dx) * 0.55, 0.34),
				Vector3.new(dx, 1.95 - math.abs(dx) * 0.3, -0.35),
				Color3.fromRGB(165, 232, 255), Enum.Material.Neon,
				CFrame.Angles(math.rad(-10), 0, math.rad(-14 * dx * 2)))
		end
		for _, side in ipairs({ -1, 1 }) do
			part("Icicle", Enum.PartType.Wedge, Vector3.new(0.2, 0.62, 0.2),
				Vector3.new(1.05 * side, -0.25, -0.85),
				Color3.fromRGB(195, 240, 255), Enum.Material.Neon, nil)
		end
	elseif mapId == 3 then
		-- Map 3 (api): jambul api + retakan lava menyala
		for i, dx in ipairs({ -0.4, 0, 0.4 }) do
			part("Flame" .. i, Enum.PartType.Wedge,
				Vector3.new(0.42, 1.15 - math.abs(dx), 0.42),
				Vector3.new(dx, 1.85 - math.abs(dx) * 0.4, -0.3),
				i == 2 and Color3.fromRGB(255, 205, 80)
					or Color3.fromRGB(255, 120, 55),
				Enum.Material.Neon,
				CFrame.Angles(math.rad(-12), 0, math.rad(-18 * dx * 2)))
		end
		for i, pos in ipairs({ { -0.8, 0.75 }, { 0.85, 0.2 },
			{ -0.7, -0.75 }, { 0.75, -0.9 } }) do
			part("LavaCrack" .. i, Enum.PartType.Block,
				Vector3.new(0.42, 0.12, 0.08),
				Vector3.new(pos[1], pos[2], -1.04),
				Color3.fromRGB(255, 150, 60), Enum.Material.Neon, nil,
				CFrame.Angles(0, 0, math.rad(24 * i)))
		end
	elseif mapId == 4 then
		-- Map 4 (laut): sirip gelombang + gelembung + kerang
		for i, dx in ipairs({ -0.55, 0, 0.55 }) do
			part("WaveFin" .. i, Enum.PartType.Ball,
				Vector3.new(0.55, 0.85 - math.abs(dx) * 0.5, 0.2),
				Vector3.new(dx, 1.62 - math.abs(dx) * 0.35, -0.3),
				Color3.fromRGB(90, 205, 255), Enum.Material.Neon)
		end
		for i, pos in ipairs({ { -1.25, 0.9 }, { 1.3, 1.25 },
			{ 1.15, 0.45 } }) do
			local bubble = part("Bubble" .. i, Enum.PartType.Ball,
				Vector3.new(0.42, 0.42, 0.42),
				Vector3.new(pos[1], pos[2], -0.6),
				Color3.fromRGB(200, 240, 255), Enum.Material.Neon)
			bubble.Transparency = 0.45
		end
		part("Shell", Enum.PartType.Ball, Vector3.new(0.62, 0.55, 0.3),
			Vector3.new(-0.78, 1.25, -0.7), Color3.fromRGB(255, 205, 225))
	elseif mapId == 5 then
		-- Map 5 (langit): kerah awan + halo emas
		for i = 0, 6 do
			local ang = i / 7 * math.pi * 2
			part("CloudCollar" .. i, Enum.PartType.Ball,
				Vector3.new(0.72, 0.52, 0.72),
				Vector3.new(math.cos(ang) * 1.05, -1.02,
					math.sin(ang) * 0.92),
				Color3.fromRGB(255, 255, 255))
		end
		local halo = part("Halo", Enum.PartType.Cylinder,
			Vector3.new(0.14, 1.35, 1.35), Vector3.new(0, 2.35, -0.3),
			Color3.fromRGB(255, 220, 110), Enum.Material.Neon, nil,
			CFrame.Angles(0, 0, math.rad(90)))
		halo.Transparency = 0.15
	else
		-- Map 6 (galaksi): bintang melayang + bintik nebula
		for i, pos in ipairs({ { -1.2, 1.5 }, { 1.25, 1.8 },
			{ 0, 2.35 }, { -1.35, 0.5 }, { 1.4, 0.7 } }) do
			part("Star" .. i, Enum.PartType.Ball,
				Vector3.new(0.3, 0.3, 0.16),
				Vector3.new(pos[1], pos[2], -0.55),
				Color3.fromRGB(255, 240, 170), Enum.Material.Neon)
			part("StarArm" .. i, Enum.PartType.Block,
				Vector3.new(0.62, 0.13, 0.1),
				Vector3.new(pos[1], pos[2], -0.55),
				Color3.fromRGB(255, 240, 170), Enum.Material.Neon)
		end
		for i, pos in ipairs({ { -0.85, 0.85 }, { 0.9, -0.35 },
			{ -0.75, -0.95 } }) do
			local spot = part("Nebula" .. i, Enum.PartType.Ball,
				Vector3.new(0.5, 0.4, 0.14),
				Vector3.new(pos[1], pos[2], -1.03),
				Color3.fromRGB(215, 150, 255), Enum.Material.Neon)
			spot.Transparency = 0.3
		end
	end

	-- Bayangan lembut
	local shadow = part("Shadow", Enum.PartType.Cylinder,
		Vector3.new(0.08, 2.7, 2.7), Vector3.new(0, -1.85, 0.1),
		Color3.fromRGB(40, 45, 70), nil,
		CFrame.Angles(0, 0, math.rad(90)))
	shadow.Transparency = 0.62

	-- Percikan partikel ringan di ujung ekor (ide dari OpenRouter)
	local tailTip = model:FindFirstChild("TailTip")
	if tailTip then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Rate = 2
		sparkles.Lifetime = NumberRange.new(0.5, 1)
		sparkles.Speed = NumberRange.new(0.6, 1.4)
		sparkles.Color = ColorSequence.new(wingColor)
		sparkles.LightEmission = 1
		sparkles.Parent = tailTip
	end
	-- Naga rarity tinggi tampil lebih besar (ide dari OpenRouter)
	local rarityScale = {
		Basic = 0.38, Uncommon = 0.45, Rare = 0.53, Epic = 0.62,
		Legendary = 0.73, Mythical = 0.86, Secret = 1.0, God = 1.18,
	}
	model.PrimaryPart = body
	-- Kemewahan naik per rarity: permata dahi (Epic+), mahkota emas
	-- (Legendary+), halo (Mythical+), bintang melayang (Secret+).
	local rank = ({ Basic = 1, Uncommon = 2, Rare = 3, Epic = 4,
		Legendary = 5, Mythical = 6, Secret = 7, God = 8 })[rarity.Name] or 1
	if rank >= 4 then
		part("ForeheadGem", Enum.PartType.Ball, Vector3.new(0.42, 0.42, 0.24),
			Vector3.new(0, 0.95, -1.05), wingColor, Enum.Material.Neon)
	end
	if rank >= 5 and rarity.Name ~= "God" then
		for i = 0, 4 do
			local ang = i / 5 * math.pi * 2
			part("Crown" .. i, Enum.PartType.Wedge,
				Vector3.new(0.3, 0.8, 0.3),
				Vector3.new(math.cos(ang) * 0.58, 2.0,
					-0.25 + math.sin(ang) * 0.58),
				Color3.fromRGB(255, 220, 90), Enum.Material.Neon)
		end
	end
	if rank >= 6 then
		local halo = part("Halo", Enum.PartType.Cylinder,
			Vector3.new(0.16, 1.7, 1.7), Vector3.new(0, 2.85, -0.25),
			Color3.fromRGB(255, 235, 150), Enum.Material.Neon, nil,
			CFrame.Angles(0, 0, math.rad(90)))
		halo.Transparency = 0.25
	end
	if rank >= 7 then
		for i = 0, 5 do
			local ang = i / 6 * math.pi * 2
			part("OrbitStar" .. i, Enum.PartType.Ball,
				Vector3.new(0.3, 0.3, 0.3),
				Vector3.new(math.cos(ang) * 2.1, 0.9 + math.sin(ang * 2) * 0.5,
					math.sin(ang) * 2.1),
				Color3.fromRGB(255, 240, 170), Enum.Material.Neon)
		end
	end
	local scale = rarityScale[rarity.Name] or 0.53
	if rarity.Name == "God" then
		local variant = dragon.GodVariant or "Normal"
		scale = variant == "Exclusive" and 1.48
			or variant == "Limited" and 2.1 or 1.9
		local auraColor = variant == "Exclusive"
			and Color3.fromRGB(190, 140, 255)
			or variant == "Limited" and Color3.fromRGB(255, 215, 90)
			or wingColor
		local aura = part("GodAura", Enum.PartType.Ball,
			Vector3.new(4.6, 4.6, 4.6), Vector3.new(0, 0.2, 0.2),
			auraColor, Enum.Material.Neon)
		aura.Transparency = variant == "Exclusive" and 0.72 or 0.82
		for i = 0, 4 do
			local ang = i / 5 * math.pi * 2
			part("GodCrown" .. i, Enum.PartType.Wedge,
				Vector3.new(0.34, 0.95, 0.34),
				Vector3.new(math.cos(ang) * 0.62, 2.15,
					-0.25 + math.sin(ang) * 0.62),
				Color3.fromRGB(255, 220, 90), Enum.Material.Neon)
		end
	end
	model:ScaleTo(scale)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DragonTag"
	billboard.Size = UDim2.new(2.3, 0, 0.66, 0)
	billboard.StudsOffset = Vector3.new(0, 2.35, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 42
	billboard.Parent = body

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = dragon.Name .. "\n" .. rarity.Name
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.25
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Parent = billboard

	return model
end


-- HP naga 0.0.3: MaxHP = 12 x power naga. Power sendiri adalah damage
-- (5 x multiplier rarity x multiplier map; God dari persennya), jadi
-- Basic Map 1: damage 5, HP 60; Secret Map 1: damage 1500, HP 18000.
local dragonHpBars = {}
local wingCache = {} -- [Model] = {LeftWing, RightWing}
local function setupDragonHp(model, dragon, data)
	local maxHp = math.max(60, math.floor(12 * dragonPower(dragon, data)
		* (1 + skillBonus(data, "Ketahanan"))))
	model:SetAttribute("MaxHP", maxHp)
	model:SetAttribute("HP", maxHp)
	model:SetAttribute("Fainted", false)
	model:SetAttribute("LastHurtAt", 0)
	local anchorPart = model.PrimaryPart
		or model:FindFirstChildWhichIsA("BasePart", true)
	if not anchorPart then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DragonHpBar"
	billboard.Size = UDim2.new(1.7, 0, 0.22, 0)
	billboard.StudsOffset = Vector3.new(0, 1.55, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 55
	billboard.Parent = anchorPart
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 1, 0)
	back.BackgroundColor3 = Color3.fromRGB(38, 42, 74)
	back.BackgroundTransparency = 0.3
	back.BorderSizePixel = 0
	back.Parent = billboard
	local backCorner = Instance.new("UICorner")
	backCorner.CornerRadius = UDim.new(0.5, 0)
	backCorner.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(105, 235, 140)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.5, 0)
	fillCorner.Parent = fill
	dragonHpBars[model] = fill
end

local function updateDragonHpBar(model)
	local fill = dragonHpBars[model]
	if not fill then
		return
	end
	local maxHp = model:GetAttribute("MaxHP") or 1
	local hp = model:GetAttribute("HP") or 0
	local ratio = math.clamp(hp / maxHp, 0, 1)
	fill.Size = UDim2.new(ratio, 0, 1, 0)
	fill.BackgroundColor3 = ratio > 0.5
		and Color3.fromRGB(105, 235, 140)
		or (ratio > 0.25 and Color3.fromRGB(255, 205, 70)
			or Color3.fromRGB(255, 95, 95))
end

-- Minion menyerang naga terpasang; naga pingsan bangkit lagi HP penuh.
local function damageFollowerDragon(player, amount)
	local models = followerModels[player]
	if not models then
		return false
	end
	for _, model in ipairs(models) do
		if model.Parent and model:GetAttribute("Fainted") ~= true then
			local hp = (model:GetAttribute("HP") or 0) - amount
			model:SetAttribute("LastHurtAt", os.clock())
			if hp <= 0 then
				model:SetAttribute("HP", 0)
				model:SetAttribute("Fainted", true)
				notify(player, model.Name
					.. " pingsan! Bangkit lagi sebentar lagi.",
					Color3.fromRGB(255, 170, 170))
				task.delay(6, function()
					if model.Parent then
						model:SetAttribute("HP",
							model:GetAttribute("MaxHP") or 60)
						model:SetAttribute("Fainted", false)
						updateDragonHpBar(model)
					end
				end)
			else
				model:SetAttribute("HP", hp)
			end
			updateDragonHpBar(model)
			return true
		end
	end
	return false
end

local function rebuildFollowers(player)
	local data = playerData[player]
	if not data then
		return
	end

	-- Bebaskan entri HP bar model lama (sebelumnya bocor tiap rebuild).
	for _, model in ipairs(followerModels[player] or {}) do
		dragonHpBars[model] = nil
		wingCache[model] = nil
	end
	local folderName = tostring(player.UserId)
	local old = dragonsRoot:FindFirstChild(folderName)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = folderName
	folder.Parent = dragonsRoot

	-- Hanya 6 naga terkuat yang terpasang/mengikuti pemain, dan hanya
	-- power mereka yang dihitung (lihat totalPower).
	followerModels[player] = {}
	for _, dragon in ipairs(equippedDragons(data)) do
		local model = buildDragonModel(dragon)
		setupDragonHp(model, dragon, data)
		-- 0.0.31 jejak kilau ringan semua naga (rate rendah, HP aman).
		local sparkleBody = model:FindFirstChildWhichIsA("BasePart", true)
		if sparkleBody then
			local sparkle = Instance.new("ParticleEmitter")
			sparkle.Name = "DragonSparkleTrail"
			sparkle.Rate = 2
			sparkle.Lifetime = NumberRange.new(0.3, 0.55)
			sparkle.Speed = NumberRange.new(0.2, 0.7)
			sparkle.Size = NumberSequence.new(0.32)
			sparkle.LightEmission = 0.8
			sparkle.Parent = sparkleBody
		end
		if data.Trail then
			local bodyPart = model:FindFirstChildWhichIsA("BasePart", true)
			if bodyPart then
				local trail = Instance.new("ParticleEmitter")
				trail.Name = "RainbowTrail"
				trail.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 110, 180)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 220, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 230, 120)),
				})
				trail.Rate = 4
				trail.Lifetime = NumberRange.new(0.5, 0.9)
				trail.Speed = NumberRange.new(0.5, 1.5)
				trail.Size = NumberSequence.new(0.55)
				trail.Parent = bodyPart
			end
		end
		model.Parent = folder
		table.insert(followerModels[player], model)
	end
end

-- 0.0.23 formasi V lebar di samping-belakang player: tidak
-- menumpuk dan tidak memenuhi layar HP (offset +Z = belakang).
local FOLLOW_OFFSETS = {
	Vector3.new(-4.2, 2.7, 4.2),
	Vector3.new(4.2, 2.7, 4.2),
	Vector3.new(-5.2, 3.5, 7.8),
	Vector3.new(5.2, 3.5, 7.8),
	Vector3.new(-2.6, 4.3, 10.6),
	Vector3.new(2.6, 4.3, 10.6),
	-- 0.0.28 slot tambahan (maks 9) tidak lagi bertumpuk.
	Vector3.new(-6.2, 4.8, 11.4),
	Vector3.new(0, 5.4, 13.2),
	Vector3.new(6.2, 4.8, 11.4),
}

local attackState = {} -- [Player] = {Object = BasePart, Until = clock}
local heartbeatFrame = 0

RunService.Heartbeat:Connect(function(deltaTime)
	local now = os.clock()
	heartbeatFrame += 1
	for player, models in pairs(followerModels) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local attack = attackState[player]
			local attacking = attack and attack.Object.Parent
				and attack.Object:GetAttribute("Alive") == true
				and os.clock() < attack.Until
			-- 0.0.19 animasi responsif tanpa kalkulasi idle berat:
			-- pemain idle dianimasikan ~20Hz, menyerang tiap frame.
			-- 0.0.30: tanpa skip frame; skip+lerp membuat animasi
			-- tidak terlihat di HP pemilik.
			for index, model in ipairs(models) do
				if model.Parent then
					-- 0.0.32 reset naga stuck: jauh >70 stud atau
					-- nyaris diam 2,5 dtk padahal formasi jauh ->
					-- snap balik ke formasi (tanpa rebuild model).
					local pivotPos = model:GetPivot().Position
					local distOwner = (pivotPos - root.Position).Magnitude
					local lastCheck = model:GetAttribute("StuckCheckAt") or 0
					if distOwner > 70 then
						local off = FOLLOW_OFFSETS[index]
							or Vector3.new(0, 2.5, 4 + index)
						model:PivotTo(root.CFrame * CFrame.new(off)
							* CFrame.Angles(0,
								model:GetAttribute("MeshYaw") or 0, 0))
						model:SetAttribute("StuckCheckAt", now)
						model:SetAttribute("StuckPos", root.Position)
						continue
					elseif now - lastCheck > 2.5 then
						local prev = model:GetAttribute("StuckPos")
						if prev and distOwner > 16
							and (pivotPos - prev).Magnitude < 0.6 then
							local off = FOLLOW_OFFSETS[index]
								or Vector3.new(0, 2.5, 4 + index)
							model:PivotTo(root.CFrame
								* CFrame.new(off)
								* CFrame.Angles(0,
									model:GetAttribute("MeshYaw") or 0, 0))
						end
						model:SetAttribute("StuckCheckAt", now)
						model:SetAttribute("StuckPos", pivotPos)
					end
					-- 0.0.19 LOD naga >50 stud dari pemilik: snap
					-- ke posisi ikut tanpa squash/flap/trigonometri.
					if not attacking
						and (model:GetPivot().Position
							- root.Position).Magnitude > 50 then
						local offset = FOLLOW_OFFSETS[index]
							or Vector3.new(0, 2.5, 4 + index)
						model:PivotTo(root.CFrame
							* CFrame.new(offset)
							* CFrame.Angles(0,
								model:GetAttribute("MeshYaw") or 0, 0))
						continue
					end
					-- 0.0.25 throttling (Antigravity): >45 stud
					-- update tiap 4 frame (~15Hz), hemat HP/kuota.
					if not attacking and heartbeatFrame % 4 ~= 0
						and (model:GetPivot().Position
							- root.Position).Magnitude > 45 then
						continue
					end
					local target
					-- 0.0.17 animasi serangan jelas: tiap naga meluncur
					-- masuk (dive) bergantian mengikuti siklus hit 0,55 dtk,
					-- menunduk + miring saat memukul, lalu mundur lagi.
					local strike = 0
					local biteOpen = 0
					if attacking then
						-- 0.0.26 serangan naga sungguhan: slot tetap
						-- mengelilingi target; ganjil MENGGIGIT (ancang,
						-- rahang membuka, snap), genap MENYEMBUR (hover
						-- jauh, kepala menunduk). Bukan orbit maju-mundur.
						local angle = (index - 1) * (math.pi * 2 / math.max(1, #models)) -- 0.0.28 slot aktual
						local center = attack.Object.Position
							+ Vector3.new(0, 1.2, 0)
						local cycle = (os.clock() * 1.15 + index * 0.37) % 1
						local bite = index % 2 == 1
						local radius, height
						if bite then
							if cycle < 0.45 then -- ancang + rahang buka
								local t = cycle / 0.45
								t = t * t * (3 - 2 * t) -- 0.0.29 easing ancang
								radius = 5.6 + t * 1.2
								height = 2.6 + t * 0.5
								biteOpen = t
							elseif cycle < 0.58 then -- snap gigitan
								local t = (cycle - 0.45) / 0.13
								t = 1 - (1 - t) ^ 3 -- 0.0.29 snap cepat lalu lembut
								radius = 6.8 - t * 4.6
								height = 3.1 - t * 1.5
								strike = t
								biteOpen = 1 - t
							else -- melayang naik kembali
								local t = (cycle - 0.58) / 0.42
								radius = 2.2 + t * 3.4
								height = 1.6 + t * 1.0
							end
						else -- semburan: hover stabil, denyut kepala
							radius = 5.8
							height = 3.0 + math.sin(os.clock() * 7
								+ index) * 0.25
							strike = math.max(0, math.sin(
								os.clock() * 7.2 + index * 1.7)) * 0.55
							biteOpen = strike
						end
						local pos = center + Vector3.new(
							math.cos(angle) * radius, height - 1.2,
							math.sin(angle) * radius)
						target = CFrame.lookAt(pos, center)
					else
						local offset = FOLLOW_OFFSETS[index]
							or Vector3.new(0, 2.5, 4 + index)
						-- Badan naik-turun mengikuti kepakan 2,5Hz.
						local ownBob = math.sin(now * 12.57 + index * 1.4)
							* 0.80 -- 0.0.30 bob besar sinkron kepakan -- 0.0.25 bob 2Hz amp 0,4 (Antigravity)
						local targetPosition = (root.CFrame * CFrame.new(
							offset.X, offset.Y + ownBob, offset.Z)).Position
						target = CFrame.lookAt(targetPosition,
							targetPosition + root.CFrame.LookVector)
					end
					-- Miring hidup: roll bergoyang + menunduk saat pingsan.
					local fainted = model:GetAttribute("Fainted") == true
					-- Banking: miring mengikuti laju belok player
					-- (selisih yaw root) + goyangan kepakan.
					local yawRate = root.AssemblyAngularVelocity.Y
					local bank = math.clamp(-yawRate * 0.55, -0.45, 0.45)
					local roll = bank
						+ math.sin(now * 11.0 + index * 1.4 - 0.6) * 0.32 -- 0.0.30 roll besar
						+ strike * 0.45 * (index % 2 == 0 and 1 or -1)
					-- 0.0.25 pitch dibatasi +-15 derajat (0,26 rad)
					-- agar tidak terbalik; strike maks 0,45.
					local pitch = fainted and 0.85
						or math.clamp(
							math.sin(now * 11.0 + index * 1.4 - 0.9)
								* 0.30 + strike * 0.40, -0.42, 0.55) -- 0.0.30 pitch besar
					-- 0.0.20: yaw mesh + goyangan kepala hidup;
					-- wajah ke arah gerak/target, bukan punggung.
					local sway = math.sin(now * 2.2 + index * 2.0) * 0.14 -- 0.0.29 kepala menoleh, dot>=0,99
					target = target
						* CFrame.Angles(0,
							(model:GetAttribute("MeshYaw") or 0) - sway, 0)
						* CFrame.Angles(-pitch, 0, -roll)
					-- Regen HP pelan di luar pertarungan.
					local hp = model:GetAttribute("HP") or 0
					local maxHp = model:GetAttribute("MaxHP") or hp
					if not fainted and hp < maxHp
						and now - (model:GetAttribute("LastHurtAt") or 0) > 5 then
						model:SetAttribute("HP", math.min(maxHp,
							hp + maxHp * 0.02 * deltaTime))
						updateDragonHpBar(model)
					end
					local alpha = 1 - math.exp(-deltaTime
						* (attacking and 20 or 16)) -- 0.0.30 lerp cepat, amplitudo utuh
					model:PivotTo(model:GetPivot():Lerp(target, alpha))
					-- Squash-stretch hidup: badan memampat-memanjang
					-- mengikuti bob/dive, tidak kaku seperti patung.
					local bodyPart = model.PrimaryPart
					if bodyPart then
						local base = bodyPart:GetAttribute("BaseSize")
						if not base then
							base = bodyPart.Size
							bodyPart:SetAttribute("BaseSize", base)
						end
						local squash = 1 + math.sin(now * 11.0
							+ index * 1.4) * 0.16 - strike * 0.16 -- 0.0.30 squash jelas
						bodyPart.Size = Vector3.new(
							base.X * (2 - squash) ^ 0.5,
							base.Y * squash,
							base.Z * (2 - squash) ^ 0.5)
					end
					-- Kepakan sayap: putar sayap mengelilingi badan.
					-- Kepakan penuh 2,5Hz (serang lebih cepat),
					-- amplitudo besar agar terbang terasa sungguhan.
					local flap = math.sin(now * (attacking and 18.85 or 12.57)
						+ index * 1.4) * 1.30 -- 0.0.30 kepakan +-74 derajat
					local pivot = model:GetPivot()
					local wings = wingCache[model]
					if not wings then
						wings = {
							model:FindFirstChild("LeftWing"),
							model:FindFirstChild("RightWing"),
						}
						wingCache[model] = wings
					end
					for _, side in ipairs({ -1, 1 }) do
						local wing = wings[side < 0 and 1 or 2]
						if wing then
							local ds = model:GetAttribute("DragonScale") or 1
							wing.CFrame = pivot
								* CFrame.new(1.85 * side * ds, 0.42 * ds,
									0.38 * ds)
								* CFrame.Angles(0, math.rad(-14 * side),
									math.rad(-24 * side) + flap * side)
						end
					end
					-- Ekor bergelombang sinus berdelay per segmen.
					local ds2 = model:GetAttribute("DragonScale") or 1
					local tails = wingCache[model] and wingCache[model].Tails
					if not tails then
						tails = {
							model:FindFirstChild("TailSeg1"),
							model:FindFirstChild("TailSeg2"),
							model:FindFirstChild("TailSeg3"),
						}
						if wingCache[model] then
							wingCache[model].Tails = tails
						end
					end
					-- Rahang membuka saat ancang/sembur, menutup snap.
					local jaw = model:FindFirstChild("LowerJaw")
					if jaw then
						local dsJ = model:GetAttribute("DragonScale") or 1
						jaw.CFrame = pivot * CFrame.new(
							0, (-0.34 - biteOpen * 0.34) * dsJ,
							-1.16 * dsJ)
							* CFrame.Angles(-biteOpen * 0.55, 0, 0)
					end
					for i = 1, 3 do
						local seg = tails[i]
						if seg then
							local wave = math.sin(now * 7.5 - i * 1.1
								+ index * 1.4) * 0.65 * i -- 0.0.30 ekor gelombang besar
							seg.CFrame = pivot * CFrame.new(
								(0.35 + i * 0.22 + wave) * ds2,
								(-0.35 + i * 0.30
									+ math.sin(now * 15.7 + index * 1.4
										- i * 0.5) * 0.12) * ds2,
								(1.05 + i * 0.28) * ds2)
						end
					end
				end
			end
		end
	end

	-- Telur pajangan berputar pelan di stand.
	local egg = Workspace:FindFirstChild("EggDisplay")
	if egg and egg:IsA("BasePart") then
		egg.CFrame = egg.CFrame * CFrame.Angles(0, deltaTime * 1.2, 0)
	end
end)

local function starterData()
	return {
		Gold = 0,
		Gems = 0,
		Rebirths = 0,
		RebirthPoints = 0,
		Skills = {},
		LuckPotions = 0,
		ExtraSlots = 0,
		AutoHatch = false,
		AutoHatchOwned = false,
		Trail = false,
		LuckUntil = 0,
		World2Unlocked = false,
		Unlocked = { [2] = false, [3] = false, [4] = false,
			[5] = false, [6] = false },
		Dragons = {
			{
				Name = Config.StarterDragon.Name,
				Rarity = Config.StarterDragon.Rarity,
				PowerMultiplier = Config.StarterDragon.PowerMultiplier,
				MapId = 1,
				MapPowerMultiplier = 1,
			},
		},
	}
end

local function sanitizeData(raw)
	local data = starterData()
	if type(raw) ~= "table" then
		return data
	end
	-- Batas atas mencegah overflow/korupsi (mis. 1e308) merusak HUD,
	-- leaderstats, dan perhitungan biaya; jauh di atas ekonomi normal.
	local function capped(value, maxValue)
		local number = tonumber(value) or 0
		if number ~= number or number == math.huge then
			number = maxValue
		end
		return math.clamp(math.floor(number), 0, maxValue)
	end
	data.Gold = capped(raw.Gold, MAX_CURRENCY)
	data.Gems = capped(raw.Gems, MAX_CURRENCY)
	data.Rebirths = capped(raw.Rebirths, 10000)
	-- 0.0.10 migrasi: data lama belum punya RebirthPoints/Skills;
	-- pemain lama menerima point pengganti penuh dari Rebirth
	-- yang sudah pernah dilakukan (bonus Gold lama diganti tree).
	if type(raw.Skills) == "table" then
		for _, skill in ipairs(Config.SkillTree) do
			data.Skills[skill.Id] = math.clamp(math.floor(
				tonumber(raw.Skills[skill.Id]) or 0), 0, skill.MaxLevel)
		end
	end
	if tonumber(raw.RebirthPoints) ~= nil then
		data.RebirthPoints = capped(raw.RebirthPoints, MAX_CURRENCY)
	else
		data.RebirthPoints =
			Config.TotalRebirthPointsEarned(data.Rebirths)
	end
	-- Invarian: point hanya berasal dari Rebirth, jadi tidak mungkin
	-- melebihi total yang pernah diperoleh dari jumlah Rebirth ini.
	data.RebirthPoints = math.min(data.RebirthPoints,
		Config.TotalRebirthPointsEarned(data.Rebirths))
	data.LuckPotions = capped(raw.LuckPotions, 100000)
	data.ExtraSlots = math.clamp(math.floor(tonumber(raw.ExtraSlots) or 0), 0, 3)
	data.AutoHatch = raw.AutoHatch == true
	-- Migrasi 0.0.15: AutoHatch aktif berarti sudah pernah membeli.
	data.AutoHatchOwned = raw.AutoHatchOwned == true or data.AutoHatch
	if not data.AutoHatchOwned then
		data.AutoHatch = false
	end
	data.Trail = raw.Trail == true
	-- Potion bertumpuk 15 menit; cap 30 hari mencegah Luck permanen
	-- dari data korup.
	data.LuckUntil = math.min(
		math.max(0, math.floor(tonumber(raw.LuckUntil) or 0)),
		os.time() + 30 * 24 * 3600)
	data.World2Unlocked = raw.World2Unlocked == true
	if type(raw.Unlocked) == "table" then
		for mapId = 2, 6 do
			-- Kunci DataStore bisa string setelah JSON.
			if raw.Unlocked[mapId] == true
				or raw.Unlocked[tostring(mapId)] == true then
				data.Unlocked[mapId] = true
			end
		end
	end
	if data.World2Unlocked then
		data.Unlocked[2] = true
	end
	-- Unlock berantai: map tinggi tanpa map sebelumnya tidak sah.
	for mapId = 3, 6 do
		if not data.Unlocked[mapId - 1] then
			data.Unlocked[mapId] = false
		end
	end
	data.World2Unlocked = data.Unlocked[2] == true
	if type(raw.Dragons) == "table" and #raw.Dragons > 0 then
		local dragons = {}
		for _, entry in ipairs(raw.Dragons) do
			if type(entry) == "table" and type(entry.Name) == "string"
				and #dragons < 10000 then
				local rarity = Config.GetRarity(entry.Rarity)
				-- Multiplier DITURUNKAN dari rarity + map, tidak
				-- dipercaya dari data tersimpan (anti data korup/
				-- tamper memberi power raksasa). Data lama tanpa
				-- field map dianggap Map 1 (x1).
				local mapId = math.clamp(math.floor(
					tonumber(entry.MapId) or 1), 1, 6)
				local dragon = {
					Name = entry.Name:sub(1, 64):gsub("[|;]", " "),
					Rarity = rarity.Name,
					PowerMultiplier = rarity.PowerMultiplier,
					MapId = mapId,
					MapPowerMultiplier =
						Config.GetMap(mapId).PowerMultiplier,
				}
				if rarity.Name == "God" then
					local variant = Config.GodTier.Variants[entry.GodVariant]
					if not variant then
						variant = Config.GodTier.Variants.Normal
						dragon.GodVariant = "Normal"
					else
						dragon.GodVariant = entry.GodVariant
					end
					dragon.PowerMultiplier = 0 -- power God dinamis
					dragon.GodPercent = math.clamp(
						tonumber(entry.GodPercent) or variant.MinPercent,
						variant.MinPercent, variant.MaxPercent)
				end
				table.insert(dragons, dragon)
			end
		end
		if #dragons > 0 then
			data.Dragons = dragons
		end
	end
	return data
end

-- ===== Session lock DataStore (0.0.16) =====
-- Lock disimpan di record yang sama dengan data pemain (field
-- _SessionLock = {sessionId, jobId, expiresAt}) agar acquire/load,
-- save, refresh, dan release atomik dalam satu UpdateAsync per key:
-- tidak ada celah dua key yang tidak sinkron. sanitizeData
-- mengabaikan field ini. Transform yang mengembalikan nil membatalkan
-- penulisan, jadi sesi lain tidak pernah ditimpa. Server crash:
-- tidak ada yang memperpanjang lock, ia kedaluwarsa sendiri maksimal
-- SESSION_LOCK_TTL detik lalu boleh diambil alih sesi baru.

local function newSessionId()
	local ok, guid = pcall(function()
		return HttpService:GenerateGUID(false)
	end)
	if ok and type(guid) == "string" and guid ~= "" then
		return guid
	end
	return string.format("%d-%d-%d", os.time(),
		math.random(1, 1000000000), math.random(1, 1000000000))
end

local function lockIsActive(lock, now)
	return type(lock) == "table"
		and type(lock.sessionId) == "string"
		and type(lock.expiresAt) == "number"
		and lock.expiresAt > now
end

-- 0.0.28 deep copy snapshot save agar tabel live tidak berubah
-- selama UpdateAsync yield.
local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in pairs(value) do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function shallowCopy(source)
	local copy = {}
	for key, value in pairs(source) do
		copy[key] = value
	end
	return copy
end

local function makeLock(sessionId, now)
	return {
		sessionId = sessionId,
		jobId = game.JobId,
		expiresAt = now + SESSION_LOCK_TTL,
	}
end

-- Lepas lock hanya bila masih milik sessionId ini; lock sesi lain
-- tidak disentuh. Menunggu save yang sedang berjalan (maks 12 dtk)
-- agar save terakhir tidak gagal karena lock keburu dilepas.
-- Kegagalan release tidak fatal: lock kedaluwarsa sendiri.
local function releaseSessionLock(player, sessionId)
	sessionId = sessionId or sessionLock[player]
	if not sessionId or not dataStore then
		if sessionLock[player] == sessionId then
			sessionLock[player] = nil
		end
		return
	end
	local deadline = os.clock() + 12
	while savingPlayers[player] and os.clock() < deadline do
		task.wait(0.1)
	end
	if sessionLock[player] == sessionId then
		sessionLock[player] = nil -- hentikan refresh loop
	end
	for attempt = 1, 2 do
		local ok, err = pcall(function()
			dataStore:UpdateAsync("player_" .. player.UserId,
				function(old)
					if type(old) == "table"
						and type(old._SessionLock) == "table"
						and old._SessionLock.sessionId == sessionId then
						local copy = shallowCopy(old)
						copy._SessionLock = nil
						return copy
					end
					return nil -- bukan milik kita: jangan timpa
				end)
		end)
		if ok then
			return
		end
		if attempt < 2 then
			task.wait(1)
		else
			warn("[HatchADragon] Gagal melepas session lock "
				.. player.Name .. ", lock kedaluwarsa sendiri:", err)
		end
	end
end

-- Perpanjang lock; hanya bila masih milik sesi ini.
-- Mengembalikan "ok" | "lost" | "error".
local function refreshSessionLock(player, sessionId)
	local outcome = nil
	local ok, err = pcall(function()
		dataStore:UpdateAsync("player_" .. player.UserId, function(old)
			if type(old) == "table"
				and type(old._SessionLock) == "table"
				and old._SessionLock.sessionId == sessionId then
				outcome = "ok"
				local copy = shallowCopy(old)
				copy._SessionLock = makeLock(sessionId, os.time())
				return copy
			end
			outcome = "lost"
			return nil
		end)
	end)
	if not ok then
		warn("[HatchADragon] Gagal refresh session lock "
			.. player.Name .. ":", err)
		return "error"
	end
	return outcome or "error"
end

local function startLockRefreshLoop(player, sessionId)
	task.spawn(function()
		while sessionLock[player] == sessionId
			and player.Parent and not serverClosing do
			task.wait(SESSION_LOCK_REFRESH)
			if sessionLock[player] ~= sessionId
				or not player.Parent or serverClosing then
				break
			end
			local result = refreshSessionLock(player, sessionId)
			local retries = 0
			while result == "error" and retries < 2
				and sessionLock[player] == sessionId
				and player.Parent and not serverClosing do
				retries += 1
				-- Backoff 5, 10 dtk; TTL 120 dtk memberi margin.
				task.wait(retries * 5)
				result = refreshSessionLock(player, sessionId)
			end
			if result == "lost" and sessionLock[player] == sessionId then
				-- Sesi lain mengambil alih (mis. lock sempat
				-- kedaluwarsa): berhenti menyimpan agar tidak
				-- menimpa progres sesi yang aktif.
				sessionLock[player] = nil
				loadFailed[player] = true
				warn("[HatchADragon] Session lock " .. player.Name
					.. " diambil sesi lain, sesi ini tidak disimpan")
				notify(player, "Sesi ini diambil alih server lain, "
					.. "progres sesi ini tidak disimpan agar data "
					.. "aman. Keluar lalu masuk lagi ya.",
					Color3.fromRGB(255, 150, 150))
				break
			end
		end
	end)
end

-- Muat data + ambil session lock secara atomik dalam satu
-- UpdateAsync. Mengembalikan (data, status):
-- "ok" | "locked" | "failed" | "nostore" | "left".
-- Status locked/failed/left: loadFailed diset, sesi TIDAK disimpan
-- dan data lama tidak ditimpa (perbaikan 0.0.15 dipertahankan).
local function loadData(player)
	if not dataStore then
		return starterData(), "nostore"
	end
	local sessionId = newSessionId()
	local errorRetries = 0
	local lockedRetries = 0
	while true do
		local outcome = nil -- acquired | locked | corrupt
		local rawSnapshot = nil
		local ok, err = pcall(function()
			dataStore:UpdateAsync("player_" .. player.UserId,
				function(old)
					if old ~= nil and type(old) ~= "table" then
						outcome = "corrupt"
						return nil
					end
					local lock = old and old._SessionLock
					if lockIsActive(lock, os.time())
						and lock.sessionId ~= sessionId then
						outcome = "locked"
						return nil -- jangan timpa sesi aktif lain
					end
					-- Lock kosong/kedaluwarsa/milik kita sendiri
					-- (retry setelah error yang ternyata
					-- ter-commit): ambil alih + snapshot data.
					outcome = "acquired"
					rawSnapshot = old
					local copy = old and shallowCopy(old) or {}
					copy._SessionLock = makeLock(sessionId, os.time())
					return copy
				end)
		end)
		if ok and outcome == "acquired" then
			sessionLock[player] = sessionId
			return sanitizeData(rawSnapshot), "ok"
		end
		if ok and outcome == "corrupt" then
			-- Data korup: jangan timpa, main sesi saja.
			loadFailed[player] = true
			warn("[HatchADragon] Data korup untuk " .. player.Name
				.. ", save lama tidak ditimpa")
			return starterData(), "failed"
		end
		if ok and outcome == "locked" then
			lockedRetries += 1
			-- Tunggu sebentar: kasus umum adalah server lama
			-- belum selesai release saat pemain rejoin/teleport.
			-- Bila tetap terkunci, masuk mode sesi tidak disimpan.
			if lockedRetries > 4 or not player.Parent
				or serverClosing then
				loadFailed[player] = true
				warn("[HatchADragon] Data " .. player.Name
					.. " terkunci sesi lain, sesi ini TIDAK disimpan")
				return starterData(), "locked"
			end
			task.wait(3)
		else
			-- Error DataStore: retry 3x total seperti 0.0.15 agar
			-- kegagalan sesaat tidak membuat pemain mulai dari
			-- nol lalu autosave menimpa save aslinya.
			errorRetries += 1
			if errorRetries >= 3 or not player.Parent
				or serverClosing then
				loadFailed[player] = true
				warn("[HatchADragon] Gagal memuat data " .. player.Name
					.. " setelah 3x coba, sesi ini TIDAK disimpan:",
					err)
				-- UpdateAsync yang error mungkin tetap ter-commit
				-- di server: bersihkan lock bila ternyata milik
				-- kita (release tidak menyentuh lock sesi lain).
				task.spawn(releaseSessionLock, player, sessionId)
				return starterData(), "failed"
			end
			task.wait(errorRetries) -- backoff 1, 2 dtk
		end
		if not player.Parent or serverClosing then
			-- Keluar/server tutup saat menunggu retry; pada jalur
			-- ini lock belum diambil.
			loadFailed[player] = true
			return starterData(), "left"
		end
	end
end

-- Save terserialisasi (0.0.15) + hanya bila lock masih milik sesi
-- ini, dicek atomik di dalam transform UpdateAsync. Save sekaligus
-- memperpanjang lock. Lock hilang/diambil sesi lain: save
-- dibatalkan tanpa menimpa, sesi beralih ke mode tidak disimpan.
local function saveData(player)
	local data = playerData[player]
	local sessionId = sessionLock[player]
	if not data or not dataStore or loadFailed[player]
		or not sessionId then
		return
	end
	if savingPlayers[player] then
		-- Save lain sedang berjalan: tandai kotor, save ulang
		-- setelahnya agar snapshot lama tidak menimpa yang baru.
		saveDirty[player] = true
		return
	end
	savingPlayers[player] = true
	repeat
		saveDirty[player] = false
		data = playerData[player]
		if not data or loadFailed[player]
			or sessionLock[player] ~= sessionId then
			break
		end
		local payload = {
			Gold = data.Gold,
			Gems = data.Gems,
			Rebirths = data.Rebirths,
			RebirthPoints = data.RebirthPoints or 0,
			Skills = deepCopy(data.Skills or {}),
			LuckPotions = data.LuckPotions or 0,
			ExtraSlots = data.ExtraSlots or 0,
			AutoHatch = data.AutoHatch == true,
			AutoHatchOwned = data.AutoHatchOwned == true,
			Trail = data.Trail == true,
			LuckUntil = data.LuckUntil or 0,
			World2Unlocked = data.Unlocked[2] == true,
			Unlocked = deepCopy(data.Unlocked),
			Dragons = deepCopy(data.Dragons),
		}
		local saved = false
		local lockLost = false
		local lastErr = nil
		for attempt = 1, 3 do
			local outcome = nil -- saved | lost
			local ok, err = pcall(function()
				dataStore:UpdateAsync("player_" .. player.UserId,
					function(old)
						if old == nil then
							-- Record belum ada: tidak ada lock
							-- sesi lain, tulis + klaim lock.
							outcome = "saved"
							local copy = shallowCopy(payload)
							copy._SessionLock =
								makeLock(sessionId, os.time())
							return copy
						end
						if type(old) == "table"
							and type(old._SessionLock) == "table"
							and old._SessionLock.sessionId
								== sessionId then
							-- Lock masih milik kita (termasuk
							-- baru kedaluwarsa tapi belum
							-- diambil sesi lain): simpan +
							-- perpanjang lock sekaligus.
							outcome = "saved"
							local copy = shallowCopy(payload)
							copy._SessionLock =
								makeLock(sessionId, os.time())
							return copy
						end
						-- Lock milik sesi lain / hilang / data
						-- korup: JANGAN timpa.
						outcome = "lost"
						return nil
					end)
			end)
			if ok and outcome == "saved" then
				saved = true
				break
			end
			if ok and outcome == "lost" then
				lockLost = true
				break -- retry tidak mengembalikan lock
			end
			lastErr = err
			if attempt < 3 then
				task.wait(attempt) -- backoff 1, 2 dtk
			end
		end
		if lockLost then
			if sessionLock[player] == sessionId then
				sessionLock[player] = nil
				loadFailed[player] = true
				warn("[HatchADragon] Session lock " .. player.Name
					.. " hilang/diambil sesi lain, save dibatalkan "
					.. "dan sesi ini tidak disimpan lagi")
				if player.Parent then
					notify(player, "Sesi ini diambil alih server "
						.. "lain, progres sesi ini tidak disimpan "
						.. "agar data aman. Keluar lalu masuk lagi ya.",
						Color3.fromRGB(255, 150, 150))
				end
			end
			break
		end
		if not saved then
			warn("[HatchADragon] Gagal menyimpan data "
				.. player.Name .. " setelah 3x coba:", lastErr)
		end
	until not saveDirty[player]
	savingPlayers[player] = nil
end

-- Save tertunda terkoalesi (mis. setelah hatch): banyak hatch cepat
-- cukup satu UpdateAsync, tidak menabrak throttle DataStore.
local function requestSave(player)
	if saveScheduled[player] then
		return
	end
	saveScheduled[player] = true
	task.delay(5, function()
		saveScheduled[player] = nil
		if playerData[player] then
			saveData(player)
		end
	end)
end

-- Map pemain ditentukan dari posisi karakter (z < -80 = Map 2).
local function currentMap(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return Config.GetMapAtPosition(root and root.Position)
end

-- Telur hanya bisa ditetaskan bila map-nya sudah terbuka untuk pemain.
local function mapUnlocked(data, mapId)
	if mapId <= 1 then
		return true
	end
	return data.Unlocked ~= nil and data.Unlocked[mapId] == true
end

local function hatchEgg(player, mapId, isGold, quiet, freeDebug)
	local data = playerData[player]
	if not data then
		return
	end
	if mapId == nil then
		mapId = currentMap(player).Id
	end
	-- Tolak tipe/range palsu dari client (string, NaN, 0, 999, tabel):
	-- GetMap() yang fallback ke Map 1 tidak boleh menyamarkan input.
	if type(mapId) ~= "number" or mapId ~= mapId
		or mapId ~= math.floor(mapId) or mapId < 1 or mapId > 6 then
		return
	end
	local map = Config.GetMap(mapId)
	if not mapUnlocked(data, mapId) then
		notify(player, "Telur Map " .. mapId ..
			" terkunci. Buka map-nya dulu ya!",
			Color3.fromRGB(255, 150, 150))
		return
	end
	-- freeDebug hanya dari menu debug pemilik (server-validated).
	local hatchCost = freeDebug and 0
		or Config.HatchCostForMap(map) * (isGold and 5 or 1)
	if data.Gold < hatchCost then
		notify(player, "Gold kurang! Telur di " .. map.Name .. " seharga " ..
			hatchCost .. " Gold. Lawan minion di AREA FARMING dulu.",
			Color3.fromRGB(255, 120, 120))
		return
	end

	data.Gold -= hatchCost
	local potionLuck = (data.LuckUntil or 0) > os.time() and 2 or 1
	-- Attribute luck dibatasi: nilai aneh/NaN tidak boleh mengacaukan roll.
	local attrLuck = tonumber(player:GetAttribute("LuckMultiplier")) or 1
	if attrLuck ~= attrLuck then
		attrLuck = 1
	end
	attrLuck = math.clamp(attrLuck, 1, 10)
	local luck = attrLuck
		* (isGold and 3 or 1) * potionLuck
		* (1 + skillBonus(data, "Keberuntungan"))
	local rarity = Config.RollRarity(randomObject, luck)
	local dragonName = rarity.Dragons[randomObject:NextInteger(1, #rarity.Dragons)]
	table.insert(data.Dragons, {
		Name = dragonName,
		Rarity = rarity.Name,
		PowerMultiplier = rarity.PowerMultiplier,
		MapId = map.Id,
		MapPowerMultiplier = map.PowerMultiplier,
	})

	-- Bonus Gems untuk rarity tinggi.
	local gemBonus = 0
	if rarity.Name == "Legendary" then
		gemBonus = 5
	elseif rarity.Name == "Mythical" then
		gemBonus = 25
	elseif rarity.Name == "Secret" then
		gemBonus = 100
	end
	data.Gems = math.min(MAX_CURRENCY, data.Gems + gemBonus)

	syncStats(player)
	requestSave(player)
	if quiet then
		rebuildFollowers(player)
		return
	end
	local newDragon = data.Dragons[#data.Dragons]
	local newPower = dragonPower(newDragon, data)
	-- Hatch sinematik Patch 2: telur muncul di depan pemain, bergoyang
	-- makin cepat, retak bercahaya, meledak, lalu reveal + naga keluar.
	task.spawn(function()
		local character = player.Character
		local root = character
			and character:FindFirstChild("HumanoidRootPart")
		if root then
			local eggPos = root.Position + root.CFrame.LookVector * 4
				+ Vector3.new(0, 2.2, 0)
			local egg = Instance.new("Part")
			egg.Name = "HatchingEgg"
			egg.Shape = Enum.PartType.Ball
			egg.Size = Vector3.new(1.9, 2.7, 1.9)
			egg.Color = rarity.Color
			egg.Material = Enum.Material.SmoothPlastic
			egg.Anchored = true
			egg.CanCollide = false
			egg.CanQuery = false
			egg.CFrame = CFrame.new(eggPos)
			egg.Parent = Workspace
			-- 0.0.22 bintik + pita telur gaya Pet Simulator,
			-- mengikuti goyangan telur tiap langkah.
			local eggDecor = {}
			for _, spec in ipairs({
				{ Vector3.new(0.55, 0.7, 0.3), Vector3.new(0, 0.55, -0.88) },
				{ Vector3.new(0.42, 0.55, 0.3), Vector3.new(-0.62, -0.1, -0.72) },
				{ Vector3.new(0.42, 0.55, 0.3), Vector3.new(0.62, -0.35, -0.72) },
			}) do
				local spot = Instance.new("Part")
				spot.Name = "HatchingEggSpot"
				spot.Shape = Enum.PartType.Ball
				spot.Size = spec[1]
				spot.Color = Color3.fromRGB(255, 255, 255)
				spot.Material = Enum.Material.SmoothPlastic
				spot.Anchored = true
				spot.CanCollide = false
				spot.CanQuery = false
				spot.Parent = Workspace
				table.insert(eggDecor, { spot, spec[2] })
			end
			local light = Instance.new("PointLight")
			light.Color = rarity.Color
			light.Range = 16
			light.Brightness = 1.2
			light.Parent = egg
			for step = 1, 14 do
				if not egg.Parent then
					break
				end
				local wobble = math.sin(step * 1.7) * 0.06 * step
				egg.CFrame = CFrame.new(eggPos
					+ Vector3.new(0, math.abs(math.sin(step)) * 0.18, 0))
					* CFrame.Angles(0, step * 0.22, wobble)
				for _, decor in ipairs(eggDecor) do
					decor[1].CFrame = egg.CFrame * CFrame.new(decor[2])
				end
				light.Brightness = 1.2 + step * 0.35
				if step == 10 then
					-- Retakan cahaya.
					for crack = 1, 3 do
						local line = Instance.new("Part")
						line.Name = "EggCrack"
						line.Size = Vector3.new(0.16, 1.7, 0.16)
						line.Color = Color3.fromRGB(255, 250, 220)
						line.Material = Enum.Material.Neon
						line.Anchored = true
						line.CanCollide = false
						line.CanQuery = false
						line.CFrame = CFrame.new(eggPos)
							* CFrame.Angles(0, crack * 2.1, 0.5)
							* CFrame.new(0, 0, -0.82)
						line.Parent = Workspace
						task.delay(0.45, function()
							line:Destroy()
						end)
					end
				end
				task.wait(0.075)
			end
			particleBurst(eggPos, rarity.Color, 12, 13)
			particleBurst(eggPos, Color3.fromRGB(255, 240, 190), 8, 9)
			playSoundAt(eggPos, "hatch", 0.8)
			egg:Destroy()
			for _, decor in ipairs(eggDecor) do
				decor[1]:Destroy()
			end
		end
		rebuildFollowers(player)
		local message = "Kamu menetaskan " .. dragonName .. " ("
			.. rarity.Name .. ", " .. map.Name .. ")! Power +" .. newPower
		if gemBonus > 0 then
			message ..= " dan +" .. gemBonus .. " Gems!"
		end
		notify(player, message, rarity.Color, "hatch", dragonName,
			rarity.Name, newPower)
	end)
end

-- God Tier (di atas Secret), dibuka SETELAH Update 2. Fungsi ini
-- INTERNAL server saja dan sengaja TIDAK diekspos ke RemoteEvent mana
-- pun (anti-eksploit); nanti dipanggil dari logika event Update 2.
-- Selama Config.GodTier.Enabled = false, fungsi ini selalu menolak.
local godExclusiveStore = nil
local function claimGodExclusiveSlot(player, maxOwners)
	-- Klaim slot global Exclusive lewat DataStore terpisah. Bila
	-- DataStore tidak tersedia/gagal, klaim ditolak demi menjaga cap.
	if not godExclusiveStore then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(
				"HatchADragonSimulator_GodExclusive_v1")
		end)
		if not ok then
			warn("[HatchADragon] DataStore God Exclusive tidak tersedia:",
				result)
			return false
		end
		godExclusiveStore = result
	end
	local userKey = tostring(player.UserId)
	local claimed = false
	local ok, err = pcall(function()
		godExclusiveStore:UpdateAsync("exclusive_owners", function(old)
			local record = type(old) == "table" and old or {}
			record.Count = math.max(0, math.floor(tonumber(record.Count) or 0))
			record.Owners = type(record.Owners) == "table"
				and record.Owners or {}
			if record.Owners[userKey] then
				claimed = true -- sudah terhitung, tidak makan slot baru
				return record
			end
			if record.Count >= maxOwners then
				claimed = false
				return nil -- batalkan update: cap penuh
			end
			record.Count += 1
			record.Owners[userKey] = true
			claimed = true
			return record
		end)
	end)
	if not ok then
		warn("[HatchADragon] Klaim God Exclusive gagal:", err)
		return false
	end
	return claimed
end

local function grantGodDragon(player, variantName)
	if not Config.GodTier.Enabled then
		return false, "God Tier terkunci sampai setelah Update "
			.. Config.GodTier.UnlockAfterUpdate
	end
	local data = playerData[player]
	local variant = Config.GodTier.Variants[variantName]
	if not data or not variant then
		return false, "Data pemain atau varian God tidak valid"
	end
	if variantName == "Exclusive" then
		local maxOwners = variant.MaxOwners or 100
		if not claimGodExclusiveSlot(player, maxOwners) then
			notify(player, "God Dragon Exclusive sudah habis (maks. " ..
				maxOwners .. " pemain).", Color3.fromRGB(255, 120, 120))
			return false, "Cap God Exclusive penuh / DataStore tidak tersedia"
		end
	end
	-- Persen di-roll sekali saat diperoleh, lalu tersimpan di data naga.
	local percent = math.floor(randomObject:NextNumber(
		variant.MinPercent, variant.MaxPercent) * 10) / 10
	local map = currentMap(player)
	local dragon = {
		Name = Config.GodTier.DragonName,
		Rarity = "God",
		PowerMultiplier = 0, -- power God dinamis dari GodPercent
		MapId = map.Id,
		MapPowerMultiplier = 1, -- power God tidak dikali multiplier map
		GodVariant = variantName,
		GodPercent = percent,
	}
	table.insert(data.Dragons, dragon)
	syncStats(player)
	rebuildFollowers(player)
	notify(player, "Kamu memperoleh " .. dragon.Name .. " (God " ..
		variantName .. ", " .. percent .. "% dari naga terkuatmu)! Power +" ..
		dragonPower(dragon, data), Config.GodTier.Color)
	saveData(player)
	return true, dragon
end

local function doRebirth(player)
	local data = playerData[player]
	if not data then
		return
	end
	local rebirthCost = Config.RebirthCostForCount(data.Rebirths)
	if data.Gold < rebirthCost then
		notify(player, "Rebirth butuh " .. rebirthCost ..
			" Gold. Gold kamu: " .. data.Gold, Color3.fromRGB(255, 120, 120))
		return
	end
	data.Gold = 0
	data.Rebirths += 1
	local points = Config.RebirthPointsForCount(data.Rebirths)
	data.RebirthPoints = (data.RebirthPoints or 0) + points
	syncStats(player)
	notify(player, "Rebirth berhasil! +" .. points
		.. " Rebirth Point (total " .. data.RebirthPoints
		.. "). Buka Skill Tree (tombol Skill) untuk upgrade!"
		.. " Naga kamu tetap aman.",
		Color3.fromRGB(120, 255, 190))
	saveData(player)
end

-- 0.0.10: beli level skill dengan Rebirth Point, server validasi
-- penuh (skill dikenal, belum maks, point cukup, naik satu-satu).
local function upgradeSkill(player, skillId)
	local data = playerData[player]
	if not data or type(skillId) ~= "string" then
		return
	end
	local skill = Config.GetSkill(skillId)
	if not skill then
		return
	end
	local level = skillLevel(data, skillId)
	local cost = Config.SkillUpgradeCost(skillId, level)
	if not cost then
		notify(player, skill.Name .. " sudah level maksimal ("
			.. skill.MaxLevel .. ").", Color3.fromRGB(255, 200, 140))
		return
	end
	if (data.RebirthPoints or 0) < cost then
		notify(player, "Rebirth Point kurang! " .. skill.Name
			.. " level " .. (level + 1) .. " butuh " .. cost
			.. " Point. Rebirth untuk mendapat Point.",
			Color3.fromRGB(255, 150, 150))
		return
	end
	data.RebirthPoints -= cost
	data.Skills = type(data.Skills) == "table" and data.Skills or {}
	data.Skills[skillId] = level + 1
	syncStats(player)
	applyWalkSpeed(player)
	if skillId == "Ketahanan" or skillId == "Kekuatan" then
		rebuildFollowers(player)
	end
	notify(player, skill.Name .. " naik ke level " .. (level + 1)
		.. "/" .. skill.MaxLevel .. "! Sisa Point: "
		.. data.RebirthPoints, Color3.fromRGB(170, 255, 200))
	saveData(player)
end

local function teleportPlayer(player, destinationPart)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and destinationPart then
		-- 0.0.15: preload streaming area tujuan DITUNGGU maks 4 dtk
		-- (audit: sebelumnya task.spawn, karakter pindah di frame sama
		-- sehingga preload tidak menjamin area siap). Timeout/gagal:
		-- tetap teleport, kegagalan dicatat warn.
		local streamed = false
		local done = false
		task.spawn(function()
			local ok = pcall(function()
				player:RequestStreamAroundAsync(
					destinationPart.Position, 4)
			end)
			streamed = ok
			done = true
		end)
		local waited = 0
		while not done and waited < 4 do
			task.wait(0.1)
			waited += 0.1
		end
		if not done or not streamed then
			warn("[Hatch] RequestStreamAroundAsync timeout/gagal untuk",
				player.Name, "- teleport tetap dilanjutkan")
		end
		if player.Parent and root.Parent then
			root.CFrame = destinationPart.CFrame + Vector3.new(0, 4, 0)
		end
	end
end

-- 0.0.32 gerbang mulus: cincin portal mengembang+memudar 0,55 dtk
-- sebelum teleport; gateBusy cegah double-charge/double-teleport.
local gateBusy = {}
local function smoothGateTeleport(player, destination, mapName)
	if gateBusy[player] then return end
	gateBusy[player] = true
	task.spawn(function()
		local character = player.Character
		local root = character
			and character:FindFirstChild("HumanoidRootPart")
		if root then
			local ring = Instance.new("Part")
			ring.Name = "GatePortalRing"
			ring.Shape = Enum.PartType.Cylinder
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CanTouch = false
			ring.Material = Enum.Material.Neon
			ring.Color = Color3.fromRGB(150, 220, 255)
			ring.Parent = Workspace
			for step = 1, 6 do
				if not root.Parent then break end
				local scale = 2 + step * 1.6
				ring.Size = Vector3.new(0.4, scale, scale)
				ring.CFrame = CFrame.new(root.Position
					+ Vector3.new(0, 0.4, 0))
					* CFrame.Angles(0, 0, math.rad(90))
				ring.Transparency = step / 8
				task.wait(0.09)
			end
			ring:Destroy()
		end
		teleportPlayer(player, destination)
		if mapName then
			notify(player, mapName, Color3.fromRGB(150, 255, 200))
		end
		gateBusy[player] = nil
	end)
end

local function useGate(player, mapId)
	local data = playerData[player]
	if not data then
		return
	end
	local map = Config.GetMap(mapId)
	local destination = Workspace:FindFirstChild(
		mapId == 2 and "World2Spawn" or ("World" .. mapId .. "Spawn"))
	if not destination then
		warn("[HatchADragon] Spawn Map " .. mapId .. " tidak ditemukan")
		notify(player, "Gerbang sedang bermasalah, coba lagi nanti ya.",
			Color3.fromRGB(255, 150, 150))
		return
	end
	if gateBusy[player] then return end
	if mapUnlocked(data, mapId) then
		smoothGateTeleport(player, destination,
			"Selamat datang di Map " .. mapId .. ": "
				.. map.Name .. "!")
		return
	end
	if not mapUnlocked(data, mapId - 1) then
		notify(player, "Buka Map " .. (mapId - 1) .. " dulu ya!",
			Color3.fromRGB(255, 150, 150))
		return
	end
	local unlockCost = Config.UnlockCostForMap(map)
	if data.Gold < unlockCost then
		notify(player, "Gerbang " .. map.Name .. " terkunci. Butuh "
			.. unlockCost .. " Gold. Gold kamu: " .. data.Gold,
			Color3.fromRGB(255, 120, 120))
		return
	end
	data.Gold -= unlockCost
	data.Unlocked[mapId] = true
	data.World2Unlocked = data.Unlocked[2] == true
	syncStats(player)
	saveData(player)
	smoothGateTeleport(player, destination,
		map.Name .. " terbuka! Selamat datang!")
end

-- Debounce PER AKSI: sebelumnya satu timestamp bersama membuat aksi
-- sah lain (mis. Skill sesaat setelah Hatch) diam-diam dibuang.
local function debounced(player, seconds, actionKey)
	local now = os.clock()
	local perPlayer = lastActionAt[player]
	if not perPlayer then
		perPlayer = {}
		lastActionAt[player] = perPlayer
	end
	local key = actionKey or "default"
	if perPlayer[key] and now - perPlayer[key] < seconds then
		return true
	end
	perPlayer[key] = now
	return false
end

-- 0.0.27 validasi RemoteEvent diperketat: tipe, integer, rentang,
-- whitelist aksi; semua keputusan tetap di server.
hatchRemote.OnServerEvent:Connect(function(player, mapId)
	if type(mapId) ~= "number" or mapId ~= mapId
		or mapId ~= math.floor(mapId) or mapId < 1 or mapId > 6 then
		return
	end
	if not debounced(player, 0.5, "hatch") then
		hatchEgg(player, mapId)
	end
end)

rebirthRemote.OnServerEvent:Connect(function(player)
	if not debounced(player, 0.5, "rebirth") then
		doRebirth(player)
	end
end)

local VALID_SKILLS = {}
for _, skill in ipairs(Config.SkillTree) do
	VALID_SKILLS[skill.Id] = true
end
skillRemote.OnServerEvent:Connect(function(player, skillId)
	if type(skillId) ~= "string" or not VALID_SKILLS[skillId] then
		return
	end
	if not debounced(player, 0.4, "skill") then
		upgradeSkill(player, skillId)
	end
end)

-- 0.0.27 menu debug KHUSUS pemilik: userId dicek di server, aksi
-- whitelist, debounce; pemain lain tidak bisa akses apa pun.
local DEBUG_ACTIONS = {
	AddGold = true, InstantHatch = true, ResetData = true,
	UnlockAll = true, -- 0.0.32 buka semua map/gerbang (pemilik)
	TeleportMap1 = true, TeleportMap2 = true,
	TeleportMap3 = true, TeleportMap4 = true,
	TeleportMap5 = true, TeleportMap6 = true,
}
ownerDebugRemote.OnServerEvent:Connect(function(player, action)
	if player.UserId ~= OWNER_USER_ID then
		-- 0.0.28: rate-limit log percobaan debug agar spam remote
		-- pemain lain tidak membanjiri log server.
		if not debounced(player, 10, "debugDenied") then
			logError("debug-ditolak",
				player.Name .. " (" .. player.UserId .. ")")
		end
		return
	end
	if type(action) ~= "string" or not DEBUG_ACTIONS[action] then
		return
	end
	if debounced(player, 1, "ownerDebug") then
		return
	end
	local data = playerData[player]
	if not data then
		return
	end
	if action == "AddGold" then
		data.Gold = math.min(MAX_CURRENCY, data.Gold + 50000)
		syncStats(player)
		requestSave(player)
		notify(player, "[Debug] +50.000 Gold",
			Color3.fromRGB(255, 230, 140))
	elseif action == "InstantHatch" then
		local map = currentMap(player)
		hatchEgg(player, map and map.Id or 1, false, true, true)
		notify(player, "[Debug] Hatch instan selesai",
			Color3.fromRGB(255, 230, 140))
	elseif action == "UnlockAll" then
		for mapId = 2, 6 do data.Unlocked[mapId] = true end
		data.World2Unlocked = true
		syncStats(player)
		saveData(player)
		notify(player, "[Debug] Semua map/gerbang terbuka!",
			Color3.fromRGB(150, 255, 200))
	elseif action:sub(1, 11) == "TeleportMap" then
		local mapId = tonumber(action:sub(12)) or 1
		if mapId > 1 and not mapUnlocked(data, mapId) then
			notify(player, "[Debug] Map " .. mapId
				.. " belum terbuka - ketuk Buka Semua Map dulu.",
				Color3.fromRGB(255, 200, 120))
			return
		end
		local dest = mapId == 1
			and Workspace:FindFirstChild("SpawnLocation")
			or Workspace:FindFirstChild("World" .. mapId .. "Spawn")
		if dest then
			smoothGateTeleport(player, dest,
				"[Debug] Teleport Map " .. mapId)
		else
			notify(player, "[Debug] Spawn Map " .. mapId
				.. " tidak ditemukan.",
				Color3.fromRGB(255, 150, 150))
		end
	elseif action == "ResetData" then
		if loadFailed[player] then
			notify(player, "[Debug] Reset ditolak: sesi tidak "
				.. "disimpan (data lama dilindungi).",
				Color3.fromRGB(255, 150, 150))
			return
		end
		playerData[player] = starterData()
		syncStats(player)
		rebuildFollowers(player)
		saveData(player)
		notify(player, "[Debug] Data direset ke awal",
			Color3.fromRGB(255, 230, 140))
	end
end)

-- 0.0.27 log error klien: rate-limit 5 dtk/pemain, truncate 300.
clientErrorRemote.OnServerEvent:Connect(function(player, message)
	if type(message) ~= "string" or #message == 0 then
		return
	end
	if debounced(player, 5, "clientError") then
		return
	end
	logError("client:" .. player.Name, message:sub(1, 300))
end)

-- ===== 0.0.4-0.0.7: rarity minion + area farming =====
-- Rate spawn final: Common 55,9%, Uncommon 27%, Rare 12%,
-- Epic 4,5%, Legendary 0,5%, Mythical 0,1%. Slot elite terjamin
-- Legendary (20% naik Mythical). Drop Gold x1/1,5/3/6/15/40,
-- Potion Luck 0/0/0/6%/26,25%/75% (0.0.19 drop -25%). 0.0.6: Gems tidak lagi pasti;
-- tiap minion di-roll chance drop Gems saat mati (maksimal 60%,
-- tidak ada yang pasti): 1%/3%/15%/30%/50%/60%, jumlah bila
-- drop 1/1/1/2-3/5-8/15. Tanpa Secret/God untuk minion.
-- 0.0.7: jumlah Gems dikali pengali map agar farming Gems
-- terbaik selalu di map tertinggi yang terbuka, bukan Map 1:
-- Map1 x1, Map2 x2, Map3 x4, Map4 x7, Map5 x12, Map6 x20.
-- Chance drop tidak berubah. Mythical: 15 Gems di Map 1,
-- 300 Gems di Map 6.
-- 0.0.8: makin besar jumlah drop Gems, makin kecil chance-nya,
-- agar ekonomi stabil. Pengali chance per map menurun:
-- Map1 x1,00, Map2 x0,80, Map3 x0,65, Map4 x0,50, Map5 x0,40,
-- Map6 x0,30. Contoh Mythical: Map1 60% x15 Gems, Map6 18%
-- x300 Gems. Nilai harapan tetap naik per map (farming map
-- tertinggi tetap terbaik) tapi jauh lebih terkendali.
local GEM_MAP_MULT = { 1, 2, 4, 7, 12, 20 }
local GEM_CHANCE_MAP_MULT = { 1.00, 0.80, 0.65, 0.50, 0.40, 0.30 }
local MINION_RARITIES = {
	-- Chance = rate spawn; GemChance = peluang drop Gems 0.0.6.
	{ Name = "Common", Chance = 55.9, Scale = 1, Size = 0.92,
		Color = Color3.fromRGB(190, 200, 215),
		GoldMult = 1, GemChance = 0.01, GemsMin = 1, GemsMax = 1,
		Potion = 0 },
	{ Name = "Uncommon", Chance = 27, Scale = 1.8, Size = 0.97,
		Color = Color3.fromRGB(95, 230, 120),
		GoldMult = 1.5, GemChance = 0.03, GemsMin = 1, GemsMax = 1,
		Potion = 0 },
	{ Name = "Rare", Chance = 12, Scale = 3.2, Size = 1.02,
		Color = Color3.fromRGB(80, 180, 255),
		GoldMult = 3, GemChance = 0.15, GemsMin = 1, GemsMax = 1,
		Potion = 0 },
	{ Name = "Epic", Chance = 4.5, Scale = 6, Size = 1.08,
		Color = Color3.fromRGB(190, 110, 255),
		GoldMult = 6, GemChance = 0.3, GemsMin = 2, GemsMax = 3,
		Potion = 0.06 },
	{ Name = "Legendary", Chance = 0.5, Scale = 12, Size = 1.15,
		Color = Color3.fromRGB(255, 205, 60),
		GoldMult = 15, GemChance = 0.5, GemsMin = 5, GemsMax = 8,
		Potion = 0.2625 },
	{ Name = "Mythical", Chance = 0.1, Scale = 25, Size = 1.25,
		Color = Color3.fromRGB(255, 90, 200),
		GoldMult = 40, GemChance = 0.6, GemsMin = 15, GemsMax = 15,
		Potion = 0.75 },
}
local function rollMinionRarity(elite)
	if elite then
		return math.random() < 0.2 and MINION_RARITIES[6]
			or MINION_RARITIES[5]
	end
	local roll = math.random() * 100
	local acc = 0
	for _, rarity in ipairs(MINION_RARITIES) do
		acc += rarity.Chance
		if roll <= acc then
			return rarity
		end
	end
	return MINION_RARITIES[1]
end

-- 0.0.5 AREA FARMING kotak gaya Pet Simulator 99, sama persis
-- dengan build_place.py: plaza di depan, farming berpagar di
-- belakang berisi HANYA minion. Tidak ada zona kebal; minion
-- tinggal di dalam pagar dan hanya melawan pemain yang masuk.
local FARM_ZONES = {}
for mapId = 1, 6 do
	local cz = (mapId - 1) * -200
	FARM_ZONES[mapId] = { X1 = -72, X2 = 72, Z1 = cz - 60, Z2 = cz - 26 }
end
local function isInFarmZone(pos, mapId)
	local zone = mapId and FARM_ZONES[mapId]
	if zone then
		return pos.X >= zone.X1 and pos.X <= zone.X2
			and pos.Z >= zone.Z1 and pos.Z <= zone.Z2
	end
	for _, z in ipairs(FARM_ZONES) do
		if pos.X >= z.X1 and pos.X <= z.X2
			and pos.Z >= z.Z1 and pos.Z <= z.Z2 then
			return true
		end
	end
	return false
end

-- Koin & peti yang bisa dihancurkan dengan klik/sentuh.
local function objectNumber(object, name, defaultValue)
	local attribute = object:GetAttribute(name)
	if type(attribute) == "number" then
		return attribute
	end
	local valueObject = object:FindFirstChild(name)
	if valueObject and valueObject:IsA("ValueBase") then
		return valueObject.Value
	end
	return defaultValue
end

local function setupBreakable(object)
	if not object:IsA("BasePart") then
		return
	end
	local isMinion = object.Parent
		and object.Parent.Name == "Minions"
	local maxHealth = objectNumber(object, "MaxHealth", 20)
	object:SetAttribute("CurrentMaxHealth", maxHealth)
	object:SetAttribute("CurrentHealth", maxHealth)
	object:SetAttribute("Alive", true)
	object:SetAttribute("OriginalTransparency", object.Transparency)
	object:SetAttribute("OriginalCanCollide", object.CanCollide)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthTag"
	billboard.Size = UDim2.new(1.9, 0, 0.6, 0)
	billboard.StudsOffset = Vector3.new(0, object.Size.Y / 2 + 1.2, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = object
	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(1, 0, 0, 12)
	barBack.Position = UDim2.new(0, 0, 1, -12)
	barBack.BackgroundColor3 = Color3.fromRGB(38, 42, 74)
	barBack.BackgroundTransparency = 0.25
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, 6)
	barCorner.Parent = barBack
	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.new(1, 0, 1, 0)
	barFill.BackgroundColor3 = Color3.fromRGB(105, 235, 140)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	local fillCorner = Instance.new("UICorner")
	--barFill corner
	fillCorner.CornerRadius = UDim.new(0, 6)
	fillCorner.Parent = barFill

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, -12)
	label.BackgroundTransparency = 1
	label.Text = "HP " .. maxHealth .. "/" .. maxHealth
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = billboard

	local rarityLabel = nil
	local rarityRing = nil
	if isMinion then
		billboard.Size = UDim2.new(1.9, 0, 0.78, 0)
		billboard.MaxDistance = 70
		rarityLabel = Instance.new("TextLabel")
		rarityLabel.Name = "RarityLabel"
		rarityLabel.Size = UDim2.new(1, 0, 0, 16)
		rarityLabel.Position = UDim2.new(0, 0, 0, -18)
		rarityLabel.BackgroundTransparency = 1
		rarityLabel.Font = Enum.Font.FredokaOne
		rarityLabel.TextScaled = true
		rarityLabel.TextStrokeTransparency = 0.25
		rarityLabel.Parent = billboard
		rarityRing = Instance.new("Part")
		rarityRing.Name = "RarityRing"
		rarityRing.Shape = Enum.PartType.Cylinder
		rarityRing.Material = Enum.Material.Neon
		rarityRing.Transparency = 0.3
		rarityRing.Anchored = true
		rarityRing.CanCollide = false
		rarityRing.CanQuery = false
		rarityRing.CanTouch = false
		rarityRing.Parent = object
	end
	local clickDetector = Instance.new("ClickDetector")
	clickDetector.MaxActivationDistance = 40
	clickDetector.Parent = object

	local lastTouchAt = {}

	local originalSize = object.Size
	local function applyMinionRarity()
		if not isMinion then
			return
		end
		local elite = objectNumber(object, "Elite", 0) == 1
		local rarity = rollMinionRarity(elite)
		local mapId = objectNumber(object, "MapId", 1)
		maxHealth = math.max(1, math.round(
			objectNumber(object, "MaxHealth", 90) * rarity.Scale))
		object:SetAttribute("CurrentMaxHealth", maxHealth)
		object:SetAttribute("CurrentHealth", maxHealth)
		object:SetAttribute("MinionRarity", rarity.Name)
		object:SetAttribute("CurrentDamage", math.max(1, math.round(
			objectNumber(object, "Damage", 6)
			* (0.7 + rarity.Scale * 0.3))))
		object:SetAttribute("CurrentGold", math.max(1, math.round(
			objectNumber(object, "RewardGold", 45) * rarity.GoldMult)))
		-- 0.0.6: Gems di-roll saat minion mati, bukan ditentukan
		-- saat spawn, jadi tiap kill punya chance sendiri.
		-- 0.0.8: chance dikali pengali map yang menurun saat
		-- jumlah Gems naik, agar ekonomi stabil.
		local mapIndex = math.clamp(mapId, 1, 6)
		-- Slot elite rarity-nya dijamin Legendary/Mythical, bukan
		-- hasil keberuntungan spawn, jadi chance Gems-nya dikali
		-- 0,5 tambahan agar farming elite tidak membanjiri ekonomi
		-- (keputusan final 0.0.8 setelah konsultasi tim AI).
		object:SetAttribute("GemChance", rarity.GemChance
			* (GEM_CHANCE_MAP_MULT[mapIndex] or 1)
			* (elite and 0.5 or 1))
		-- 0.0.7: jumlah Gems diskalakan pengali map.
		local gemMult = GEM_MAP_MULT[mapIndex] or 1
		object:SetAttribute("GemsMin", rarity.GemsMin * gemMult)
		object:SetAttribute("GemsMax", rarity.GemsMax * gemMult)
		object:SetAttribute("PotionChance", rarity.Potion)
		object.Color = rarity.Color
		-- 0.0.26 minion beda jelas dari naga: tint rarity pada mesh.
		local visualPart = object:FindFirstChild("Visual")
		if visualPart and visualPart:IsA("BasePart") then
			local mapTints = {
				Color3.fromRGB(190, 255, 200), Color3.fromRGB(190, 230, 255),
				Color3.fromRGB(255, 195, 160), Color3.fromRGB(175, 235, 255),
				Color3.fromRGB(255, 245, 200), Color3.fromRGB(220, 195, 255),
			}
			visualPart.Color = (mapTints[math.clamp(mapId, 1, 6)]
				:Lerp(rarity.Color, 0.45)):Lerp(Color3.new(1, 1, 1), 0.35)
		end
		if rarityLabel then
			rarityLabel.Text = (elite and "Elite " or "Minion ")
				.. rarity.Name
			rarityLabel.TextColor3 = rarity.Color
		end
		if rarityRing then
			local d = (elite and 4.0 or 3.0) * rarity.Size
			rarityRing.Size = Vector3.new(0.35, d, d)
			rarityRing.Color = rarity.Color
			rarityRing.Transparency = rarity.Name == "Common"
				and 0.65 or 0.25
			rarityRing.CFrame = CFrame.new(object.Position.X, 0.35,
				object.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
		end
		-- 0.0.17: skala visual MeshPart dari ukuran dasar builder.
		local entry = breakableModels[object]
		local visualHeight = (elite and 4 or 2.75) * rarity.Size
		if entry and entry.Model.Parent then
			entry.Height = visualHeight
			if entry.BaseSize and entry.Model:IsA("BasePart") then
				entry.Model.Size = entry.BaseSize * rarity.Size
			end
		end
		billboard.StudsOffset = Vector3.new(0,
			visualHeight - object.Size.Y / 2 + 0.55, 0)
		label.Text = "HP " .. maxHealth .. "/" .. maxHealth
		barFill.Size = UDim2.new(1, 0, 1, 0)
		barFill.BackgroundColor3 = rarity.Color
	end
	applyMinionRarity()
	-- Model Blender bisa termuat setelah roll pertama; samakan skala.
	task.delay(6, function()
		if object.Parent and isMinion then
			local name = object:GetAttribute("MinionRarity")
			for _, rarity in ipairs(MINION_RARITIES) do
				if rarity.Name == name then
					local entry = breakableModels[object]
					if entry and entry.Model.Parent and entry.BaseSize then
						entry.Height = entry.BaseHeight * rarity.Size
						entry.Model.Size = entry.BaseSize * rarity.Size
					end
				end
			end
		end
	end)
	-- 0.0.22: serangan napas elemen layaknya naga sungguhan.
	-- Kerucut neon berlapis dari mulut naga terdepan ke minion,
	-- warna elemen per map asal naga: daun/es/api/air/petir/galaksi.
	-- Hemat: 3 part, 0,28 dtk, partikel hanya di titik kena.
	local ELEMENT_COLORS = {
		Color3.fromRGB(110, 230, 120), Color3.fromRGB(150, 225, 255),
		Color3.fromRGB(255, 120, 45), Color3.fromRGB(70, 200, 255),
		Color3.fromRGB(255, 225, 90), Color3.fromRGB(200, 130, 255),
	}
	local function breathAttack(player)
		local models = followerModels[player]
		local dragonModel = models and models[1]
		if not dragonModel or not dragonModel.Parent then
			return
		end
		local mapId = math.clamp(
			dragonModel:GetAttribute("MapId") or 1, 1, 6)
		local rank = dragonModel:GetAttribute("RarityRank") or 1
		local color = ELEMENT_COLORS[mapId]
		local pivot = dragonModel:GetPivot()
		local dsM = dragonModel:GetAttribute("DragonScale") or 1
		local mouth = pivot.Position + pivot.LookVector * (2.6 * dsM)
			+ Vector3.new(0, 0.55 * dsM, 0)
		local target = object.Position
			+ Vector3.new(0, object.Size.Y / 2, 0)
		local dist = (target - mouth).Magnitude
		if dist < 1 or dist > 40 then
			return
		end
		particleBurst(target, color, math.min(10, 6 + rank), 9)
		task.spawn(function()
			local cones = {}
			for layer = 1, 3 do
				local cone = Instance.new("Part")
				cone.Name = "DragonBreath"
				cone.Shape = Enum.PartType.Cylinder
				local radius = (0.55 + layer * 0.5)
					* (0.75 + rank * 0.12)
				cone.Size = Vector3.new(dist, radius, radius)
				cone.Color = color
				cone.Material = Enum.Material.Neon
				cone.Transparency = 0.45 + layer * 0.14
				cone.Anchored = true
				cone.CanCollide = false
				cone.CanQuery = false
				cone.CanTouch = false
				cone.CFrame = CFrame.lookAt(
					(mouth + target) / 2, target)
					* CFrame.Angles(0, math.rad(90), 0)
				cone.Parent = Workspace
				table.insert(cones, cone)
			end
			for step = 1, 7 do
				for _, cone in ipairs(cones) do
					if cone.Parent then
						cone.Size += Vector3.new(0, 0.22, 0.22)
						cone.Transparency = math.min(1,
							cone.Transparency + 0.09)
					end
				end
				task.wait(0.04)
			end
			for _, cone in ipairs(cones) do
				cone:Destroy()
			end
		end)
	end
	local function hitEffect(damage, player)
		if player then
			breathAttack(player)
		end
		particleBurst(object.Position
			+ Vector3.new(0, object.Size.Y / 2, 0),
			Color3.fromRGB(255, 225, 120), 7, 8)
		-- 0.0.17: kilatan sabetan naga saat pukulan mendarat
		-- (1 part neon, 0,2 dtk, hemat partikel).
		task.spawn(function()
			local slash = Instance.new("Part")
			slash.Name = "DragonSlash"
			slash.Size = Vector3.new(2.6, 0.16, 0.65)
			slash.Color = Color3.fromRGB(255, 245, 190)
			slash.Material = Enum.Material.Neon
			slash.Anchored = true
			slash.CanCollide = false
			slash.CanQuery = false
			slash.CanTouch = false
			slash.CFrame = CFrame.new(object.Position
				+ Vector3.new(0, 1.3, 0))
				* CFrame.Angles(0, math.random() * math.pi,
					math.rad(math.random(-35, 35)))
			slash.Parent = Workspace
			for step = 1, 5 do
				if not slash.Parent then
					break
				end
				slash.Size += Vector3.new(0.55, 0, 0.22)
				slash.Transparency = step / 5
				task.wait(0.04)
			end
			slash:Destroy()
		end)
		playSoundAt(object.Position, "pop", 0.32)
		-- Target berdenyut sesaat agar pukulan terasa.
		object.Size = originalSize * 1.13
		task.delay(0.12, function()
			if object.Parent then
				object.Size = originalSize
			end
		end)
		local spark = Instance.new("Part")
		spark.Name = "HitSpark"
		spark.Shape = Enum.PartType.Ball
		spark.Size = Vector3.new(1, 1, 1)
		spark.Color = Color3.fromRGB(255, 225, 120)
		spark.Material = Enum.Material.Neon
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.CanTouch = false
		spark.CFrame = CFrame.new(object.Position + Vector3.new(
			math.random(-14, 14) / 10, object.Size.Y / 2 + 0.8,
			math.random(-8, 8) / 10))
		spark.Parent = Workspace
		local tag = Instance.new("BillboardGui")
		tag.Size = UDim2.new(3.1, 0, 0.95, 0)
		tag.StudsOffset = Vector3.new(0, 1.1, 0)
		tag.AlwaysOnTop = true
		tag.Parent = spark
		local dmg = Instance.new("TextLabel")
		dmg.Size = UDim2.new(1, 0, 1, 0)
		dmg.BackgroundTransparency = 1
		dmg.Text = "-" .. damage
		dmg.TextColor3 = Color3.fromRGB(255, 235, 150)
		dmg.TextStrokeTransparency = 0.25
		dmg.Font = Enum.Font.FredokaOne
		dmg.TextScaled = true
		dmg.Parent = tag
		task.spawn(function()
			for step = 1, 10 do
				if not spark.Parent then
					break
				end
				spark.Size += Vector3.new(0.35, 0.35, 0.35)
				spark.Transparency = step / 10
				spark.CFrame += Vector3.new(0, 0.16, 0)
				task.wait(0.04)
			end
			spark:Destroy()
		end)
	end

	-- Pemain harus berada di AREA FARMING map minion ini dan map-nya
	-- sudah terbuka: mencegah farming aman dari plaza di luar pagar
	-- dan farming map terkunci (mis. terbang melewati gerbang).
	local function playerCanAttack(player)
		local data = playerData[player]
		if not data then
			return false
		end
		local minionMapId = math.clamp(math.floor(
			objectNumber(object, "MapId", 1)), 1, 6)
		if not mapUnlocked(data, minionMapId) then
			return false
		end
		local character = player.Character
		local root = character
			and character:FindFirstChild("HumanoidRootPart")
		return root ~= nil and isInFarmZone(root.Position, minionMapId)
	end

	local function applyHit(player)
		local data = playerData[player]
		if not data or object:GetAttribute("Alive") ~= true
			or not playerCanAttack(player) then
			return
		end
		local damage = totalPower(data)
		hitEffect(damage, player)
		local health = (object:GetAttribute("CurrentHealth") or maxHealth) - damage
		if health > 0 then
			object:SetAttribute("CurrentHealth", health)
			object:SetAttribute("HurtAt", os.clock()) -- 0.0.29 reaksi kena pukul
			label.Text = "HP " .. health .. "/" .. maxHealth
			barFill.Size = UDim2.new(math.clamp(health / maxHealth, 0, 1), 0, 1, 0)
			return
		end

		object:SetAttribute("Alive", false)
		object:SetAttribute("CurrentHealth", 0)
		object.Size = originalSize
		particleBurst(object.Position, Color3.fromRGB(255, 215, 80),
			34, 12)
		particleBurst(object.Position, Color3.fromRGB(255, 255, 255),
			14, 8)
		playSoundAt(object.Position, "breakSound", 0.65)
		playSoundAt(object.Position, "coin", 0.55)
		-- Cincin ledakan membesar lalu memudar.
		task.spawn(function()
			local ring = Instance.new("Part")
			ring.Name = "BreakRing"
			ring.Shape = Enum.PartType.Cylinder
			ring.Size = Vector3.new(0.5, 3, 3)
			ring.Color = Color3.fromRGB(255, 225, 120)
			ring.Material = Enum.Material.Neon
			ring.Transparency = 0.25
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CFrame = CFrame.new(object.Position)
				* CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = Workspace
			for step = 1, 9 do
				if not ring.Parent then
					break
				end
				ring.Size += Vector3.new(0, 1.5, 1.5)
				ring.Transparency = 0.25 + step * 0.08
				task.wait(0.035)
			end
			ring:Destroy()
		end)
		-- Koin emas terbang ke pemain.
		task.spawn(function()
			local character = player.Character
			local root = character
				and character:FindFirstChild("HumanoidRootPart")
			if not root then
				return
			end
			for coinIndex = 1, 6 do
				local coin = Instance.new("Part")
				coin.Name = "FlyingCoin"
				coin.Shape = Enum.PartType.Ball
				coin.Size = Vector3.new(0.85, 0.85, 0.85)
				coin.Color = Color3.fromRGB(255, 210, 60)
				coin.Material = Enum.Material.Neon
				coin.Anchored = true
				coin.CanCollide = false
				coin.CanQuery = false
				local startPos = object.Position + Vector3.new(
					math.random(-16, 16) / 10, 1.2,
					math.random(-16, 16) / 10)
				coin.CFrame = CFrame.new(startPos)
				coin.Parent = Workspace
				task.spawn(function()
					for step = 1, 11 do
						if not coin.Parent or not root.Parent then
							break
						end
						local target = root.Position
							+ Vector3.new(0, 2.4, 0)
						local alpha = step / 11
						local pos = startPos:Lerp(target, alpha)
							+ Vector3.new(0,
								math.sin(alpha * math.pi) * 2.2, 0)
						coin.CFrame = CFrame.new(pos)
						task.wait(0.04)
					end
					coin:Destroy()
				end)
				task.wait(0.05)
			end
		end)
		label.Text = ""
		local potionChance = object:GetAttribute("PotionChance") or 0
		if potionChance > 0 and math.random() < potionChance then
			data.LuckPotions = (data.LuckPotions or 0) + 1
			notify(player, "Dapat Potion Luck! Pakai dari Toko Gems.",
				Color3.fromRGB(190, 255, 170))
		end
		if object:GetAttribute("MinionRarity") == "Mythical" then
			for _, other in ipairs(Players:GetPlayers()) do
				notify(other, player.Name
					.. " mengalahkan Minion MYTHICAL!",
					Color3.fromRGB(255, 90, 200))
			end
		end
		local goldReward = addGold(player,
			object:GetAttribute("CurrentGold")
			or objectNumber(object, "RewardGold", 10))
		-- 0.0.6: roll chance drop Gems per kill. Tidak ada rarity
		-- yang pasti (maksimal Mythical 60%), Gems selalu bonus.
		local gemReward = 0
		local gemChance = object:GetAttribute("GemChance") or 0
		-- Skill Pemburu Gems menaikkan chance secara relatif,
		-- tetapi chance akhir tidak pernah melewati 60%
		-- (prinsip ekonomi pengguna).
		gemChance = math.min(0.6,
			gemChance * (1 + skillBonus(data, "PemburuGems")))
		if gemChance > 0 and math.random() < gemChance then
			local gemsMin = object:GetAttribute("GemsMin") or 1
			local gemsMax = object:GetAttribute("GemsMax") or gemsMin
			gemReward = math.random(gemsMin, gemsMax)
			data.Gems = math.min(MAX_CURRENCY, data.Gems + gemReward)
			syncStats(player)
		end
		notify(player, "+" .. goldReward .. " Gold!",
			Color3.fromRGB(255, 225, 120))
		if gemReward > 0 then
			notify(player, "Beruntung! +" .. gemReward .. " Gems ◆",
				Color3.fromRGB(120, 230, 255))
		end

		barFill.Size = UDim2.new(0, 0, 1, 0)
		object.Transparency = 1
		object.CanCollide = false
		object.CanQuery = false
		for _, descendant in ipairs(object:GetDescendants()) do
			if descendant:IsA("BasePart") then
				descendant:SetAttribute("OriginalTransparency",
					descendant.Transparency)
				descendant.Transparency = 1
			end
		end
		local respawnSeconds = objectNumber(object, "RespawnSeconds", 8)
		-- 0.0.19 spawn elite -15%: respawn elite 1/0,85x lebih lama.
		if objectNumber(object, "Elite", 0) == 1 then
			respawnSeconds = respawnSeconds / 0.85
		end
		task.delay(respawnSeconds, function()
			if object.Parent then
				-- Pulihkan transparansi DULU, baru roll rarity: urutan
				-- lama menimpa transparansi cincin rarity baru dengan
				-- nilai rarity sebelumnya.
				object.Transparency = object:GetAttribute("OriginalTransparency") or 0
				object.CanCollide = object:GetAttribute("OriginalCanCollide") == true
				object.CanQuery = true
				for _, descendant in ipairs(object:GetDescendants()) do
					if descendant:IsA("BasePart") then
						descendant.Transparency =
							descendant:GetAttribute("OriginalTransparency") or 0
					end
				end
				applyMinionRarity()
				object:SetAttribute("Alive", true)
			end
		end)
	end

	local function hit(player)
		local data = playerData[player]
		if not data or object:GetAttribute("Alive") ~= true then
			return
		end
		if not playerCanAttack(player) then
			-- 0.0.28: umpan balik ter-throttle, bukan diam total,
			-- agar pemain baru paham harus masuk pagar dulu.
			if not debounced(player, 3, "farmHint") then
				notify(player, "Masuk ke dalam pagar AREA "
					.. "FARMING dulu ya, lalu ketuk minion kecil!",
					Color3.fromRGB(255, 230, 140))
			end
			return
		end
		local current = attackState[player]
		if current and current.Object == object then
			return -- sudah menyerang target ini
		end
		-- Naga menyerang terus sampai target hancur/menghilang.
		-- 0.0.17: attackState satu-satunya penentu minion yang boleh
		-- menyerang balik; ganti target = minion lama langsung tenang.
		local state = { Object = object, Until = math.huge,
			StartedAt = os.clock() }
		attackState[player] = state
		task.spawn(function()
			task.wait(0.35)
			while attackState[player] == state
				and object:GetAttribute("Alive") == true
				and player.Parent do
				-- Berhenti bila pemain berjalan terlalu jauh dari target.
				local character = player.Character
				local root = character
					and character:FindFirstChild("HumanoidRootPart")
				if not root
					or (root.Position - object.Position).Magnitude > 55
					or not playerCanAttack(player) then
					break
				end
				applyHit(player)
				task.wait(0.55)
			end
			if attackState[player] == state then
				attackState[player] = nil
			end
		end)
	end

	clickDetector.MouseClick:Connect(hit)
	object.Touched:Connect(function(otherPart)
		local character = otherPart.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if player then
			local now = os.clock()
			if not lastTouchAt[player] or now - lastTouchAt[player] >= 0.6 then
				lastTouchAt[player] = now
				hit(player)
			end
		end
	end)
end

for _, folderName in ipairs({ "Minions" }) do
	local folder = Workspace:WaitForChild(folderName)
	for _, object in ipairs(folder:GetChildren()) do
		setupBreakable(object)
	end
	folder.ChildAdded:Connect(setupBreakable)
end

-- ===== Toko Gems (di plaza luar area farming, server validasi) =====
local SHOP_PRICES = { Potion = 25, Slot = { 150, 300, 600 },
	AutoHatch = 200, Trail = 100 }
local function handleShop(player, action)
	local data = playerData[player]
	if not data or type(action) ~= "string" then
		return
	end
	local character = player.Character
	local root = character
		and character:FindFirstChild("HumanoidRootPart")
	local inPlaza = root and not isInFarmZone(root.Position)
	local function needPlaza()
		if not inPlaza then
			notify(player, "Toko Gems ada di plaza, di luar AREA FARMING.",
				Color3.fromRGB(255, 180, 120))
			return false
		end
		return true
	end
	local changed = false
	local function pay(price)
		if data.Gems < price then
			notify(player, "Gems kurang! Butuh " .. price
				.. " Gems. Berburu minion: makin langka makin besar chance-nya; "
			.. "map lebih tinggi memberi Gems lebih banyak tapi chance-nya lebih kecil.",
				Color3.fromRGB(255, 140, 140))
			return false
		end
		data.Gems -= price
		changed = true
		return true
	end
	if action == "BuyPotion" and needPlaza() and pay(SHOP_PRICES.Potion) then
		data.LuckPotions = (data.LuckPotions or 0) + 1
		notify(player, "Potion Luck dibeli! Stok: " .. data.LuckPotions,
			Color3.fromRGB(190, 255, 170))
	elseif action == "UsePotion" then
		if (data.LuckPotions or 0) < 1 then
			notify(player, "Tidak punya Potion Luck.",
				Color3.fromRGB(255, 180, 120))
		else
			data.LuckPotions -= 1
			changed = true
			data.LuckUntil = math.max(os.time(), data.LuckUntil or 0)
				+ 15 * 60
			notify(player, "Potion Luck aktif: Luck x2 selama 15 menit!",
				Color3.fromRGB(190, 255, 170))
		end
	elseif action == "BuySlot" and needPlaza() then
		local owned = data.ExtraSlots or 0
		if owned >= 3 then
			notify(player, "Slot naga tambahan sudah maksimal (+3).",
				Color3.fromRGB(255, 180, 120))
		elseif pay(SHOP_PRICES.Slot[owned + 1]) then
			data.ExtraSlots = owned + 1
			notify(player, "Slot naga terpasang kini "
				.. (Config.MaxEquippedDragons + data.ExtraSlots) .. "!",
				Color3.fromRGB(160, 230, 255))
			rebuildFollowers(player)
		end
	elseif action == "BuyAutoHatch" and needPlaza() then
		-- Sekali beli = milik selamanya; toggle on/off gratis.
		-- (Sebelumnya mematikan lalu menyalakan lagi membayar 200 lagi.)
		if data.AutoHatchOwned then
			data.AutoHatch = not data.AutoHatch
			changed = true
			notify(player, data.AutoHatch
				and "Hatch otomatis AKTIF di plaza!"
				or "Hatch otomatis DIMATIKAN.",
				Color3.fromRGB(160, 230, 255))
		elseif pay(SHOP_PRICES.AutoHatch) then
			data.AutoHatchOwned = true
			data.AutoHatch = true
			notify(player, "Hatch otomatis AKTIF di plaza!",
				Color3.fromRGB(160, 230, 255))
		end
	elseif action == "BuyTrail" and needPlaza() then
		if data.Trail then
			notify(player, "Trail naga sudah dimiliki.",
				Color3.fromRGB(255, 180, 120))
		elseif pay(SHOP_PRICES.Trail) then
			data.Trail = true
			notify(player, "Trail pelangi naga aktif!",
				Color3.fromRGB(255, 170, 230))
			rebuildFollowers(player)
		end
	end
	syncStats(player)
	-- Hanya simpan bila benar-benar berubah: aksi gagal/tidak dikenal
	-- sebelumnya tetap SetAsync dan membuang kuota DataStore.
	if changed then
		saveData(player)
	end
end
local VALID_SHOP_ACTIONS = {
	BuyPotion = true, UsePotion = true, BuySlot = true,
	BuyAutoHatch = true, BuyTrail = true,
}
shopRemote.OnServerEvent:Connect(function(player, action)
	if type(action) ~= "string" or not VALID_SHOP_ACTIONS[action] then
		return
	end
	if not debounced(player, 0.4, "shop") then
		handleShop(player, action)
	end
end)

-- Hatch otomatis: tiap 4 detik di plaza, telur biasa map saat ini.
task.spawn(function()
	while true do
		task.wait(4)
		for player, data in pairs(playerData) do
			if data.AutoHatch and player.Parent then
				local character = player.Character
				local root = character
					and character:FindFirstChild("HumanoidRootPart")
				if root and not isInFarmZone(root.Position) then
					local map = currentMap(player)
					if map and mapUnlocked(data, map.Id)
						and data.Gold >= Config.HatchCostForMap(map) then
						hatchEgg(player, map.Id, false, true)
					end
				end
			end
		end
	end
end)

-- ===== AI Minion 0.0.17: HANYA minion yang ditarget yang menyerang =====
-- Playtest pemilik: semua minion menyerang sekaligus. Sekarang minion
-- hanya mengejar/menyerang pemain yang sedang menargetnya (attackState
-- pemain itu menunjuk minion ini). Minion lain berkeliaran pelan di
-- sekitar titik spawn-nya dan tidak pernah menyerang. Ganti target /
-- target mati / pemain keluar area = minion kembali tenang.
-- Multiplayer: tiap pemain punya target sendiri; bila dua pemain
-- menarget minion yang sama, minion melawan yang paling baru menarget.
task.spawn(function()
	local minionFolder = Workspace:WaitForChild("Minions")
	local homes = {}
	local cooldowns = {}
	local wander = {} -- [minion] = {Goal = Vector3, NextAt = clock}
	local animatingUntil = {} -- [minion] = clock animasi serangan selesai
	for _, minion in ipairs(minionFolder:GetChildren()) do
		if minion:IsA("BasePart") then
			homes[minion] = minion.Position
		end
	end

	-- Pemain yang sedang menarget minion ini (terbaru bila lebih dari 1).
	local function targetingPlayer(minion, mapId)
		local bestPlayer, bestRoot, bestAt = nil, nil, -1
		for player, state in pairs(attackState) do
			if state.Object == minion and player.Parent
				and (state.StartedAt or 0) > bestAt then
				local character = player.Character
				local root = character
					and character:FindFirstChild("HumanoidRootPart")
				if root and isInFarmZone(root.Position, mapId)
					and (root.Position - minion.Position).Magnitude <= 55 then
					bestPlayer, bestRoot = player, root
					bestAt = state.StartedAt or 0
				end
			end
		end
		return bestPlayer, bestRoot
	end

	-- Animasi serangan minion: mundur ancang-ancang, lunge + miring,
	-- goyang, kilatan merah, lalu kembali. Hemat: tanpa partikel baru
	-- selain burst kecil yang sudah ada.
	local function animateMinionAttack(minion, home, facing, targetRoot, zone)
		animatingUntil[minion] = os.clock() + 0.5
		local startPos = minion.Position
		local dir = targetRoot.Position - startPos
		dir = Vector3.new(dir.X, 0, dir.Z)
		dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(0, 0, -1)
		task.spawn(function()
			local frames = {
				{ Offset = -dir * 1.2, Y = 0.45, Pitch = -0.50, Roll = 0 }, -- 0.0.30 lunge besar
				{ Offset = dir * 2.6, Y = 1.30, Pitch = 0.85, Roll = 0.40 },
				{ Offset = dir * 1.8, Y = 0.60, Pitch = 0.35, Roll = -0.50 },
				{ Offset = dir * 0.4, Y = 0.10, Pitch = 0.05, Roll = 0.15 },
				{ Offset = Vector3.zero, Y = 0, Pitch = 0, Roll = 0 },
			}
			-- 0.0.29 interpolasi halus antar pose, tidak patah-patah.
			local prev = { Offset = Vector3.zero, Y = 0, Pitch = 0, Roll = 0 }
			for _, frame in ipairs(frames) do
				for step = 1, 3 do
					if not minion.Parent
						or minion:GetAttribute("Alive") ~= true then
						break
					end
					local t = step / 3
					t = t * t * (3 - 2 * t)
					local pos = startPos + prev.Offset:Lerp(frame.Offset, t)
					pos = Vector3.new(
						math.clamp(pos.X, zone.X1 + 2, zone.X2 - 2),
						home.Y + prev.Y + (frame.Y - prev.Y) * t,
						math.clamp(pos.Z, zone.Z1 + 2, zone.Z2 - 2))
					minion.CFrame = CFrame.new(pos)
						* CFrame.Angles(0, facing, 0)
					syncBreakableModel(minion, facing,
						prev.Pitch + (frame.Pitch - prev.Pitch) * t,
						prev.Roll + (frame.Roll - prev.Roll) * t)
					task.wait(0.033)
				end
				prev = frame
			end
		end)
	end

	while true do
		local dt = task.wait(0.05) -- 0.0.30 20Hz agar goyangan terbaca
		-- Hanya map yang ada pemainnya di area farming yang di-update.
		local activeMaps = {}
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local root = character
				and character:FindFirstChild("HumanoidRootPart")
			if root then
				for mapId in pairs(FARM_ZONES) do
					if isInFarmZone(root.Position, mapId) then
						activeMaps[mapId] = true
					end
				end
			end
		end
		for minion, home in pairs(homes) do
			if minion.Parent
				and minion:GetAttribute("Alive") == true
				and activeMaps[objectNumber(minion, "MapId", 1)] then
				local elite = minion.Name:find("Elite") ~= nil
				local mapId = objectNumber(minion, "MapId", 1)
				local zone = FARM_ZONES[mapId]
				local pos = minion.Position
				-- Inti 0.0.17: target hanya dari attackState.
				local targetPlayer, targetRoot =
					targetingPlayer(minion, mapId)
				local goal, speed, facing
				if targetRoot then
					local flat = Vector3.new(targetRoot.Position.X,
						pos.Y, targetRoot.Position.Z)
					goal = (flat - pos).Magnitude > 4.2 and flat or pos
					speed = elite and 6 or 7.5
					local look = targetRoot.Position - pos
					facing = math.atan2(-look.X, -look.Z)
				else
					-- Tenang: berkeliaran pelan radius 4 stud dari
					-- titik spawn, berhenti-berjalan bergantian.
					local w = wander[minion]
					if not w or os.clock() >= w.NextAt then
						local ang = math.random() * math.pi * 2
						local rad = math.random() * 4
						w = {
							Goal = Vector3.new(
								math.clamp(home.X + math.cos(ang) * rad,
									zone.X1 + 3, zone.X2 - 3),
								home.Y,
								math.clamp(home.Z + math.sin(ang) * rad,
									zone.Z1 + 3, zone.Z2 - 3)),
							NextAt = os.clock() + 3 + math.random() * 3,
						}
						wander[minion] = w
					end
					goal = w.Goal
					speed = 1.3
					local look = goal - pos
					facing = look.Magnitude > 0.4
						and math.atan2(-look.X, -look.Z) or 0
				end
				local animating = os.clock()
					< (animatingUntil[minion] or 0)
				if not animating then
					local toGoal = goal - pos
					toGoal = Vector3.new(toGoal.X, 0, toGoal.Z)
					if toGoal.Magnitude > 0.4 then
						local step = toGoal.Unit
							* math.min(toGoal.Magnitude, speed * dt)
						local nextPos = pos + step
						nextPos = Vector3.new(
							math.clamp(nextPos.X, zone.X1 + 3, zone.X2 - 3),
							nextPos.Y,
							math.clamp(nextPos.Z, zone.Z1 + 3, zone.Z2 - 3))
						step = nextPos - pos
						-- 0.0.29 jalan bergoyang luwes + reaksi pukul.
						local wob = os.clock() * (targetRoot and 9 or 5)
							+ home.X + home.Z
						local hop = math.abs(math.sin(wob))
							* (targetRoot and 0.80 or 0.34) -- 0.0.30 hop besar
						local hurtAge = os.clock()
							- (minion:GetAttribute("HurtAt") or -9)
						local recoil = hurtAge < 0.35
							and math.sin(hurtAge / 0.35 * math.pi) or 0
						minion.CFrame = CFrame.new(pos + step
							+ Vector3.new(0, hop - (pos.Y - home.Y)
								+ recoil * 0.35, 0))
							* CFrame.Angles(0, facing, 0)
						syncBreakableModel(minion, facing,
							math.sin(wob * 2) * 0.18 - recoil * 0.65,
							math.sin(wob) * 0.42 + recoil * 0.45) -- 0.0.30 waddle besar
					else
						-- 0.0.29 idle bernapas + goyang pelan.
						local breath = math.sin(os.clock() * 3.2
							+ home.X) * 0.20 -- 0.0.30 idle jelas
						local hurtAge = os.clock()
							- (minion:GetAttribute("HurtAt") or -9)
						local recoil = hurtAge < 0.35
							and math.sin(hurtAge / 0.35 * math.pi) or 0
						minion.CFrame = CFrame.new(pos.X,
							home.Y + breath + recoil * 0.35, pos.Z)
							* CFrame.Angles(0, facing, 0)
						syncBreakableModel(minion, facing,
							breath * 0.8 - recoil * 0.45,
							math.sin(os.clock() * 2.6 + home.Z) * 0.20
								+ recoil * 0.3)
					end
				end
				-- Serang balik HANYA pemain yang menarget minion ini.
				if targetPlayer and targetRoot and not animating
					and (targetRoot.Position - minion.Position).Magnitude < 6.5
					and os.clock() >= (cooldowns[minion] or 0) then
					cooldowns[minion] = os.clock() + 1.4
					local amount = minion:GetAttribute("CurrentDamage")
						or 6
					animateMinionAttack(minion, home, facing,
						targetRoot, zone)
					-- 0.0.19 hitbox lunge radius wajar 7,5 stud:
					-- pemain yang sudah menjauh tidak kena damage.
					if (targetRoot.Position - minion.Position).Magnitude > 7.5 then
						continue
					end
					particleBurst(minion.Position
						+ Vector3.new(0, 1.4, 0),
						Color3.fromRGB(255, 130, 130), 6, 6)
					playSoundAt(minion.Position, "pop", 0.3)
					if not damageFollowerDragon(targetPlayer, amount) then
						local humanoid = targetPlayer.Character
							and targetPlayer.Character
								:FindFirstChildOfClass("Humanoid")
						if humanoid and humanoid.Health > 30 then
							humanoid:TakeDamage(math.min(5, amount * 0.4))
						end
						local push = (targetRoot.Position
							- minion.Position).Unit * 14
						targetRoot.AssemblyLinearVelocity = Vector3.new(
							push.X, 9, push.Z)
					end
				end
			elseif minion.Parent
				and (minion.Position - home).Magnitude > 0.05 then
				-- Mati: kembali ke rumah untuk respawn (sekali saja).
				minion.CFrame = CFrame.new(home)
				syncBreakableModel(minion, 0)
			end
		end
	end
end)

-- Patch 2: kilau ambient hemat di telur stand + telur berputar pelan.
local standEggs = {}
for _, descendant in ipairs(Workspace:GetChildren()) do
	if descendant:IsA("BasePart")
		and descendant.Name:sub(-3) == "Egg"
		and descendant.Name ~= "HatchingEgg" then
		table.insert(standEggs, descendant)
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(descendant.Color)
		sparkles.Rate = 1.2
		sparkles.Lifetime = NumberRange.new(0.8, 1.4)
		sparkles.Speed = NumberRange.new(0.7, 1.4)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Size = NumberSequence.new(0.32)
		sparkles.LightEmission = 0.8
		sparkles.Parent = descendant
	end
end
task.spawn(function()
	while true do
		for _, egg in ipairs(standEggs) do
			if egg.Parent then
				egg.CFrame = egg.CFrame
					* CFrame.Angles(0, math.rad(7), 0)
			end
		end
		task.wait(0.25)
	end
end)

-- Prompt interaksi di stand telur, gerbang, pad kembali, dan pad Rebirth.
local function addPrompt(partName, actionText, objectText, callback)
	local part = Workspace:FindFirstChild(partName)
	if not part then
		warn("[HatchADragon] Part tidak ditemukan:", partName)
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		-- Validasi jarak di server: prompt tidak boleh terpicu dari
		-- jauh (teleport/hatch/rebirth jarak jauh). Margin +6 untuk lag.
		local character = player.Character
		local root = character
			and character:FindFirstChild("HumanoidRootPart")
		if not root or not part:IsA("BasePart")
			or (root.Position - part.Position).Magnitude
				> prompt.MaxActivationDistance + 6 then
			return
		end
		callback(player)
	end)
end

local function eggPrompt(partName, mapId)
	local map = Config.GetMap(mapId)
	addPrompt(partName, "Tetaskan Telur",
		"Telur Map " .. mapId .. " - " ..
			Config.HatchCostForMap(map) .. " Gold",
		function(player)
			if not debounced(player, 0.5, "hatch") then
				hatchEgg(player, mapId)
			end
		end)
end

eggPrompt("EggStand", 1)
eggPrompt("World2EggStand", 2)
for mapId = 3, 6 do
	eggPrompt("World" .. mapId .. "EggStand", mapId)
end
for mapId = 1, 6 do
	eggPrompt("HomeEggStand" .. mapId, mapId)
end
local function goldEggPrompt(partName, mapId)
	local map = Config.GetMap(mapId)
	addPrompt(partName, "Tetaskan Telur GOLD",
		"Telur GOLD Map " .. mapId .. " - " ..
			(Config.HatchCostForMap(map) * 5) .. " Gold, Luck x3",
		function(player)
			if not debounced(player, 0.5, "hatch") then
				hatchEgg(player, mapId, true)
			end
		end)
end
goldEggPrompt("GoldEggStand1", 1)
goldEggPrompt("GoldEggStand2", 2)
for mapId = 3, 6 do
	goldEggPrompt("GoldEggStand" .. mapId, mapId)
end
for mapId = 1, 6 do
	goldEggPrompt("HomeGoldEggStand" .. mapId, mapId)
end
addPrompt("World2GatePad", "Buka / Masuk",
	"Map 2 " .. Config.GetMap(2).Name .. " - "
		.. Config.UnlockCostForMap(Config.GetMap(2)) .. " Gold",
	function(player)
		if not debounced(player, 0.5, "gate") then
			useGate(player, 2)
		end
	end)
for mapId = 3, 6 do
	local targetMap = mapId
	addPrompt("World" .. (mapId - 1) .. "GatePad" .. mapId, "Buka / Masuk",
		"Map " .. mapId .. " " .. Config.GetMap(mapId).Name .. " - "
			.. Config.UnlockCostForMap(Config.GetMap(mapId)) .. " Gold",
		function(player)
			if not debounced(player, 0.5, "gate") then
				useGate(player, targetMap)
			end
		end)
end
addPrompt("World2ReturnPad", "Kembali", "Map 1", function(player)
	teleportPlayer(player, Workspace:FindFirstChild("SpawnLocation"))
end)
for mapId = 3, 6 do
	local prev = mapId - 1
	addPrompt("World" .. mapId .. "ReturnPad", "Kembali",
		"Map " .. prev, function(player)
			teleportPlayer(player, Workspace:FindFirstChild(
				prev == 1 and "SpawnLocation"
					or ("World" .. prev .. "Spawn")))
		end)
	addPrompt("World" .. mapId .. "HomePad", "Masuk", "World Home",
		function(player)
			teleportPlayer(player,
				Workspace:FindFirstChild("HomeSpawn"))
		end)
end
addPrompt("HomePad", "Masuk", "World Home", function(player)
	teleportPlayer(player, Workspace:FindFirstChild("HomeSpawn"))
	notify(player, "Selamat datang di World Home! Semua telur ada di sini.",
		Color3.fromRGB(255, 180, 220))
end)
addPrompt("World2HomePad", "Masuk", "World Home", function(player)
	teleportPlayer(player, Workspace:FindFirstChild("HomeSpawn"))
end)
addPrompt("HomeReturnPad1", "Pergi", "Map 1", function(player)
	teleportPlayer(player, Workspace:FindFirstChild("SpawnLocation"))
end)
for mapId = 2, 6 do
	local targetMap = mapId
	addPrompt("HomeReturnPad" .. mapId, "Pergi", "Map " .. mapId,
		function(player)
			local data = playerData[player]
			if data and mapUnlocked(data, targetMap) then
				teleportPlayer(player, Workspace:FindFirstChild(
					"World" .. targetMap .. "Spawn"))
			else
				notify(player, "Map " .. targetMap
					.. " belum terbuka. Buka gerbangnya di Map "
					.. (targetMap - 1) .. " dengan "
					.. Config.UnlockCostForMap(Config.GetMap(targetMap))
					.. " Gold.", Color3.fromRGB(255, 150, 150))
			end
		end)
end
-- Rebirth adalah menu fisik di tiap map dan World Home. Dua ketuk:
-- ketuk pertama menampilkan konsekuensi, ketuk kedua (<=5 detik)
-- menjalankan. Satu ketuk tidak sengaja tidak boleh mengosongkan Gold.
for _, padName in ipairs({ "RebirthPad", "World2RebirthPad",
	"World3RebirthPad", "World4RebirthPad", "World5RebirthPad",
	"World6RebirthPad", "HomeRebirthPad" }) do
	addPrompt(padName, "Rebirth",
		"Mulai " .. Config.BaseRebirthCost .. " Gold, naik x3, dapat Rebirth Point",
		function(player)
			if debounced(player, 0.5, "rebirth") then
				return
			end
			local data = playerData[player]
			if not data then
				return
			end
			local now = os.clock()
			if rebirthArmedAt[player]
				and now - rebirthArmedAt[player] <= 5 then
				rebirthArmedAt[player] = nil
				doRebirth(player)
				return
			end
			rebirthArmedAt[player] = now
			local cost = Config.RebirthCostForCount(data.Rebirths)
			local points = Config.RebirthPointsForCount(data.Rebirths + 1)
			notify(player, "Rebirth? Butuh " .. cost
				.. " Gold, SEMUA Gold jadi 0, dapat +" .. points
				.. " Rebirth Point, naga tetap aman. "
				.. "Ketuk pad lagi dalam 5 detik untuk konfirmasi.",
				Color3.fromRGB(255, 220, 150))
		end)
end

local function onPlayerAdded(player)
	-- 0.0.27: menu debug hanya tampil untuk pemilik (server tetap
	-- memvalidasi userId pada setiap aksi debug).
	player:SetAttribute("IsOwner", player.UserId == OWNER_USER_ID)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	for _, statName in ipairs({ "Gold", "Gems", "Rebirths" }) do
		-- NumberValue (double), bukan IntValue 32-bit: Gold di atas
		-- 2,1 miliar (biaya Rebirth x3) akan overflow/wrap negatif.
		local value = Instance.new("NumberValue")
		value.Name = statName
		value.Value = 0
		value.Parent = leaderstats
	end
	leaderstats.Parent = player

	local loaded, loadStatus = loadData(player)
	-- Pemain bisa keluar (atau server tutup) saat load berjalan:
	-- jangan pasang data setelah ia pergi, dan lepas lock yang
	-- mungkin sudah diambil agar rejoin tidak menunggu kedaluwarsa.
	if not player.Parent or serverClosing then
		releaseSessionLock(player)
		loadFailed[player] = nil
		sessionLock[player] = nil
		return
	end
	playerData[player] = loaded
	if loadStatus == "nostore" then
		-- 0.0.28: tanpa DataStore = sesi tidak disimpan, bukan
		-- "loading" selamanya di HUD.
		loadFailed[player] = true
	end
	if loadStatus == "locked" then
		-- Tunda agar handler Notify client sudah terhubung.
		task.delay(3, function()
			if player.Parent then
				notify(player, "Datamu sedang aktif di server lain, "
					.. "sesi ini tidak disimpan agar progresmu aman. "
					.. "Keluar lalu masuk lagi ya.",
					Color3.fromRGB(255, 150, 150))
			end
		end)
	elseif loadFailed[player] then
		task.delay(3, function()
			if player.Parent then
				notify(player, "Data gagal dimuat, sesi ini tidak "
					.. "disimpan agar progres lamamu aman. "
					.. "Keluar lalu masuk lagi ya.",
					Color3.fromRGB(255, 150, 150))
			end
		end)
	end
	if loadStatus == "ok" and sessionLock[player] then
		startLockRefreshLoop(player, sessionLock[player])
	end
	syncStats(player)
	rebuildFollowers(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		applyWalkSpeed(player)
	end)
	applyWalkSpeed(player)
	notify(player, "Misi 1: masuk AREA FARMING, lawan minion, " ..
		"kumpulkan 300 Gold, " ..
		"lalu tetaskan telur pertamamu di stand pink!",
		Config.StarterDragon.Color)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	-- Save terakhir dulu, baru lepas lock (release menunggu save
	-- yang sedang berjalan agar snapshot terakhir ikut tersimpan).
	saveData(player)
	releaseSessionLock(player)
	playerData[player] = nil
	for _, model in ipairs(followerModels[player] or {}) do
		dragonHpBars[model] = nil
		wingCache[model] = nil -- 0.0.28: cegah leak cache sayap
	end
	followerModels[player] = nil
	savingPlayers[player] = nil
	lastActionAt[player] = nil
	attackState[player] = nil
	gateBusy[player] = nil -- 0.0.32 anti leak
	loadFailed[player] = nil
	rebirthArmedAt[player] = nil
	saveScheduled[player] = nil
	sessionLock[player] = nil
	saveDirty[player] = nil
	local folder = dragonsRoot:FindFirstChild(tostring(player.UserId))
	if folder then
		folder:Destroy()
	end
end)

game:BindToClose(function()
	serverClosing = true
	-- Paralel: retry satu pemain tidak menunda save pemain lain
	-- sampai batas waktu BindToClose habis. Save lalu release lock
	-- agar server berikutnya tidak menunggu lock kedaluwarsa.
	local pending = 0
	for _, player in ipairs(Players:GetPlayers()) do
		pending += 1
		task.spawn(function()
			saveData(player)
			releaseSessionLock(player)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(120)
		-- Autosave bertahap agar tidak semua UpdateAsync di tick yang sama.
		for index, player in ipairs(Players:GetPlayers()) do
			task.delay((index - 1) * 0.5, function()
				if player.Parent and playerData[player] then
					saveData(player)
				end
			end)
		end
	end
end)
