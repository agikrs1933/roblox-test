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
-- 0.0.39 mesin naga gold World 4 (remote + prompt fisik bila ada).
local goldMachineRemote = getOrCreateRemote("GoldMachine")
-- 0.0.50 menu Naga manual + tunggangan God Exclusive.
local dragonEquipRemote = getOrCreateRemote("DragonEquipToggle")
local rideRemote = getOrCreateRemote("RideGodExclusive")
-- 0.0.51 klik telur di map membuka panel pilihan hatch di klien.
local openEggHatchRemote = getOrCreateRemote("OpenEggHatch")
local function getOrCreateRemoteFunction(name)
	local remote = ReplicatedStorage:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteFunction")
		remote.Name = name
		remote.Parent = ReplicatedStorage
	end
	return remote
end
local dragonCollectionRemote = getOrCreateRemoteFunction("DragonCollection")
local OWNER_USER_ID = 2843132228 -- Raic1998, pemilik proyek

-- 0.0.27 log error otomatis server: ring buffer 50 entri terakhir,
-- tercetak rapi di output server agar kendala playtest tercatat.
local errorLog = {}
local function logError(source, message)
	local text = tostring(message):sub(1, 300)
	table.insert(errorLog, {
		At = os.time(),
		Source = source,
		Message = text,
	})
	if #errorLog > 50 then
		table.remove(errorLog, 1)
	end
	warn("[HatchErrorLog][" .. source .. "] " .. text)
end
LogService.MessageOut:Connect(function(message, messageType)
	if
		messageType == Enum.MessageType.MessageError
		and not tostring(message):find("HatchErrorLog", 1, true)
	then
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
local rideState = {} -- [Player] = tunggangan God Exclusive aktif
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

local function notify(player, message, color, kind, dragonName, rarityName, power, extra)
	notifyRemote:FireClient(player, message, color, kind, dragonName, rarityName, power, extra)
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
				local power = math.floor(
					Config.BaseDragonPower
						* (dragon.PowerMultiplier or 1)
						* (dragon.MapPowerMultiplier or 1)
						* (dragon.Gold == true and Config.ClampGoldPower(dragon.GoldPower) or 1)
				)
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
		return math.max(1, math.floor(strongestNonGodPower(data) * percent / 100))
	end
	-- 0.0.39 naga gold: power normal x GoldPower tersimpan
	-- (1,5-1,7, di-roll sekali saat diperoleh).
	return math.floor(
		Config.BaseDragonPower
			* (dragon.PowerMultiplier or 1)
			* (dragon.MapPowerMultiplier or 1)
			* (dragon.Gold == true and Config.ClampGoldPower(dragon.GoldPower) or 1)
	)
end

-- 0.0.50 ID persisten tiap naga: pilihan equip manual menunjuk ID,
-- bukan urutan/power, jadi naga identik tetap bisa dibedakan dan
-- pilihan tersimpan tidak bergeser saat koleksi berubah.
local function newDragonId(prefix)
	local ok, guid = pcall(function()
		return HttpService:GenerateGUID(false)
	end)
	if ok and type(guid) == "string" and guid ~= "" then
		return (prefix or "dragon") .. "-" .. guid
	end
	return string.format(
		"%s-%d-%d-%d",
		prefix or "dragon",
		os.time(),
		math.random(1, 1000000000),
		math.random(1, 1000000000)
	)
end

-- Equip limit: 6 slot dasar (+3 beli Gems). Secara bawaan naga
-- terkuat terpasang otomatis; sejak pemain memilih sendiri di menu
-- Naga, pilihan manualnya yang dipakai dan tersimpan.
-- Urutan naga deterministik: power turun, seri dipecah nama/rarity/map
-- agar daftar koleksi, penanda terpasang, dan pilihan equip konsisten
-- (table.sort tidak stabil untuk power yang sama). Power dihitung
-- sekali per naga, bukan di tiap perbandingan sort.
local function sortedDragons(data)
	local entries = {}
	for _, dragon in ipairs(data.Dragons) do
		table.insert(entries, { Dragon = dragon, Power = dragonPower(dragon, data) })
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
		if (a.Dragon.MapId or 1) ~= (b.Dragon.MapId or 1) then
			return (a.Dragon.MapId or 1) < (b.Dragon.MapId or 1)
		end
		return tostring(a.Dragon.Id) < tostring(b.Dragon.Id)
	end)
	return entries
end

local function equipLimit(data)
	return Config.MaxEquippedDragons + math.clamp(math.floor(tonumber(data.ExtraSlots) or 0), 0, 3)
end

-- Pilihan manual tersimpan sebagai daftar ID. nil = mode otomatis
-- lama (terkuat). ID yang sudah tidak dimiliki (mis. terkonsumsi
-- mesin Gold) dibuang; bila tidak ada yang tersisa, kembali otomatis
-- agar pemain tidak pernah bertarung tanpa naga.
local function equippedIdSet(data)
	if type(data.EquippedDragonIds) ~= "table" then
		return nil
	end
	local owned = {}
	for _, dragon in ipairs(data.Dragons) do
		if type(dragon.Id) == "string" then
			owned[dragon.Id] = true
		end
	end
	local set, cleaned = {}, {}
	for _, id in ipairs(data.EquippedDragonIds) do
		if type(id) == "string" and owned[id] and not set[id] and #cleaned < equipLimit(data) then
			set[id] = true
			table.insert(cleaned, id)
		end
	end
	if #cleaned == 0 then
		data.EquippedDragonIds = nil
		return nil
	end
	data.EquippedDragonIds = cleaned
	return set
end

local function equippedEntries(data)
	local entries = sortedDragons(data)
	local manual = equippedIdSet(data)
	local equipped = {}
	if manual then
		for _, entry in ipairs(entries) do
			if manual[entry.Dragon.Id] then
				table.insert(equipped, entry)
			end
		end
	else
		local limit = equipLimit(data)
		for index, entry in ipairs(entries) do
			if index > limit then
				break
			end
			table.insert(equipped, entry)
		end
	end
	return equipped, entries
end

local function equippedDragons(data)
	local equipped = {}
	for _, entry in ipairs(equippedEntries(data)) do
		table.insert(equipped, entry.Dragon)
	end
	return equipped
end

local function totalPower(data)
	local total = 0
	for _, entry in ipairs(equippedEntries(data)) do
		total += entry.Power
	end
	-- 0.0.19 hard cap: multiplier damage skill maks x1,40.
	local damageMult = math.min(1.40, 1 + skillBonus(data, "Kekuatan"))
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
	-- 0.0.50 terpasang mengikuti pilihan manual menu Naga bila ada.
	local equipped, entries = equippedEntries(data)
	local equippedSet = {}
	local powerTotal = 0
	local hasEquippedGodExclusive = false
	for _, entry in ipairs(equipped) do
		equippedSet[entry.Dragon.Id] = true
		powerTotal += entry.Power
		if entry.Dragon.Rarity == "God" and entry.Dragon.GodVariant == "Exclusive" then
			hasEquippedGodExclusive = true
		end
	end
	local dragonList = {}
	for index, entry in ipairs(entries) do
		if index <= 12 then
			-- Format: Nama|Rarity|Power|Terpasang(1/0)|Gold(1/0).
			-- Pemisah dibuang dari nama agar parsing client tidak rusak.
			local safeName = tostring(entry.Dragon.Name):gsub("[|;]", " ")
			table.insert(
				dragonList,
				safeName
					.. "|"
					.. tostring(entry.Dragon.Rarity)
					.. "|"
					.. math.floor(entry.Power)
					.. "|"
					.. (equippedSet[entry.Dragon.Id] and "1" or "0")
					.. "|"
					.. (entry.Dragon.Gold == true and "1" or "0")
			)
		end
	end
	powerTotal = math.floor(powerTotal * math.min(1.40, 1 + skillBonus(data, "Kekuatan")))
	player:SetAttribute("DragonPower", math.max(powerTotal, Config.BaseDragonPower))
	player:SetAttribute("DragonCount", #data.Dragons)
	player:SetAttribute("EquipLimit", equipLimit(data))
	player:SetAttribute("HasEquippedGodExclusive", hasEquippedGodExclusive)
	player:SetAttribute("MaxHatchCount", Config.MaxHatchCountNow)
	-- 0.0.39 grup naga biasa identik terbesar untuk UI mesin gold:
	-- "MapId|Rarity|Jumlah|Nama" (kosong bila tidak ada kandidat).
	do
		local groups, best = {}, nil
		for _, dragon in ipairs(data.Dragons) do
			if dragon.Gold ~= true and dragon.Rarity ~= "God" then
				local key = (dragon.MapId or 1) .. "|" .. dragon.Rarity
				local group = groups[key]
				if not group then
					group = {
						MapId = dragon.MapId or 1,
						Rarity = dragon.Rarity,
						Count = 0,
						Name = dragon.Name,
					}
					groups[key] = group
				end
				group.Count += 1
				if not best or group.Count > best.Count then
					best = group
				end
			end
		end
		player:SetAttribute(
			"GoldMachineInfo",
			best
					and (best.MapId .. "|" .. best.Rarity .. "|" .. best.Count .. "|" .. tostring(
						best.Name
					):gsub("[|;]", " "))
				or ""
		)
	end
	player:SetAttribute("DragonList", table.concat(dragonList, ";"))
	player:SetAttribute("EquippedDragonCount", #equipped)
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
	player:SetAttribute(
		"SessionLockState",
		loadFailed[player] and "unsaved" or (sessionLock[player] and "locked" or "loading")
	)
	for _, skill in ipairs(Config.SkillTree) do
		player:SetAttribute("Skill_" .. skill.Id, skillLevel(data, skill.Id))
	end
end

-- Kecepatan jalan dari skill Kecepatan (maks +10%).
local function applyWalkSpeed(player)
	local data = playerData[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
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
	[1] = 120563992219989,
	[2] = 127069023633228,
	[3] = 129236259110646,
	[4] = 111165022397654,
	[5] = 85337917476082,
	[6] = 136789689865761,
}
-- Warna tema map untuk fallback part selama template belum termuat,
-- agar naga tidak pernah terlihat polos/belum berwarna.
local MAP_BODY_COLORS = {
	[1] = Color3.fromRGB(64, 217, 77),
	[2] = Color3.fromRGB(89, 191, 255),
	[3] = Color3.fromRGB(255, 89, 26),
	[4] = Color3.fromRGB(13, 166, 230),
	[5] = Color3.fromRGB(255, 191, 64),
	[6] = Color3.fromRGB(128, 64, 242),
}
-- 0.0.13: template naga MeshPart tertanam di ServerStorage oleh builder.
-- LoadAsset async lama gagal/lambat di HP pengguna (model tidak terlihat).
local dragonTemplates = {}
local dragonTemplateFolder = game:GetService("ServerStorage"):FindFirstChild("DragonTemplates")
do
	local folder = dragonTemplateFolder
	for mapId = 1, 6 do
		local template = folder and folder:FindFirstChild("DragonTemplate" .. mapId)
		if template then
			dragonTemplates[mapId] = template
		else
			warn("[HatchADragon] Template naga tertanam hilang, map", mapId)
		end
	end
	-- 0.0.35: template Secret ungu bermahkota + God galaksi.
	if folder then
		dragonTemplates.Secret = folder:FindFirstChild("DragonTemplateSecret")
		dragonTemplates.God = folder:FindFirstChild("DragonTemplateGod")
	end
end

-- 0.0.39 template naga baru per map+rarity:
-- DragonTemplate{map}_{rarityKey} (basic..secret,
-- god_normal/god_limited/god_exclusive). Bila belum ada, fallback
-- template lama (Secret/God khusus, lalu DragonTemplate{map}).
-- Mengembalikan (template, isNewTemplate).
local function pickDragonTemplate(dragon, rarity)
	local mapId = dragon.MapId or 1
	local folder = dragonTemplateFolder
		or game:GetService("ServerStorage"):FindFirstChild("DragonTemplates")
	dragonTemplateFolder = folder
	if folder then
		local key = Config.RarityKey(rarity.Name, dragon.GodVariant)
		local fresh = folder:FindFirstChild("DragonTemplate" .. mapId .. "_" .. key)
		if fresh then
			return fresh, true
		end
	end
	local legacy = (rarity.Name == "God" and dragonTemplates.God)
		or (rarity.Name == "Secret" and dragonTemplates.Secret)
		or dragonTemplates[mapId]
	return legacy, false
end

-- 0.0.39 template minion baru per map+rarity di
-- ServerStorage/MinionTemplates: MinionTemplate{map}_{rarityKey}
-- (common..mythical, elite: ..._elite didahulukan), fallback
-- MinionTemplate{map} lalu visual tertanam lama (nil di sini).
local function pickMinionTemplate(mapId, rarityName, elite)
	local folder = game:GetService("ServerStorage"):FindFirstChild("MinionTemplates")
	if not folder then
		return nil
	end
	local key = tostring(rarityName or "Common"):lower()
	if elite then
		local eliteTemplate =
			folder:FindFirstChild("MinionTemplate" .. mapId .. "_" .. key .. "_elite")
		if eliteTemplate then
			return eliteTemplate
		end
	end
	return folder:FindFirstChild("MinionTemplate" .. mapId .. "_" .. key)
		or folder:FindFirstChild("MinionTemplate" .. mapId)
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
		{ "eggstand_pink", -40, 14 },
		{ "eggstand_gold", -40, -14 },
		{ "eggstand_pink", -58, -180 },
		{ "eggstand_gold", -58, -208 },
		{ "eggstand_pink", 230, -14 },
		{ "eggstand_gold", 245, -14 },
		{ "eggstand_gold", 275, -14 },
		{ "eggstand_pink", 290, -14 },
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
	for _, pos in ipairs({
		{ -76, 52 },
		{ 76, -52 },
		{ -76, -52 },
		{ -76, 8 },
		{ 76, 8 },
		{ 204, 28 },
		{ 316, 28 },
		{ 204, -54 },
		{ 316, -54 },
	}) do
		placeProp("tree", pos[1], pos[2], 14, pos[1] * 3 % 360)
	end
	-- Prop tema per map di empat sudut.
	local themes = {
		{ "pine", -200, 16 },
		{ "lavarock", -400, 12 },
		{ "coral", -600, 12 },
		{ "cloud", -800, 11 },
		{ "galaxy_crystal", -1000, 14 },
	}
	for _, theme in ipairs(themes) do
		for _, pos in ipairs({
			{ -76, 44 },
			{ 76, 44 },
			{ -76, -44 },
			{ 76, -44 },
			{ -76, 0 },
			{ 76, 0 },
		}) do
			placeProp(theme[1], pos[1], theme[2] + pos[2], theme[3], pos[1] + pos[2])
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
		{ "tree", 0 },
		{ "pine", -200 },
		{ "lavarock", -400 },
		{ "coral", -600 },
		{ "cloud", -800 },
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
	breakableModels[object] = {
		Model = model,
		Height = height,
		Spin = spin == true,
		BaseScale = scaledSize.Y > 0 and height / scaledSize.Y or 1,
	}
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
				attachBreakableModel(
					object,
					elite and "minion_elite" or "minion",
					elite and 4 or 2.75,
					false
				)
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
			if visual and (visual:IsA("MeshPart") or visual:IsA("Model")) then
				local elite = object.Name:find("Elite") ~= nil
				-- 0.0.17: minion diperkecil ~45% (5->2.75 stud,
				-- elite 7->4) agar tidak menutupi layar HP.
				local crest = Instance.new("Part")
				crest.Name = "MinionCrest"
				crest.Shape = Enum.PartType.Wedge
				crest.Size = Vector3.new(0.35, elite and 1.3 or 0.9, 1.1)
				crest.Color = elite and Color3.fromRGB(255, 205, 60) or Color3.fromRGB(255, 90, 90)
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
					BaseSize = visual:IsA("BasePart") and visual.Size or nil,
					TemplateHeight = visual:IsA("Model") and select(2, visual:GetBoundingBox()).Y
						or nil,
					Spin = false,
				}
				if visual:IsA("BasePart") then
					visual:SetAttribute("OriginalTransparency", 0)
				end
				object:SetAttribute("OriginalTransparency", 1)
				object.Transparency = 1
				attached += 1
			else
				missing += 1
				warn("[HatchADragon] Visual minion tertanam hilang:", object.Name)
			end
		end
	end
	print("[HatchADragon] Visual minion tertanam:", attached, "hilang:", missing)
end
attachEmbeddedMinionVisuals()

-- 0.0.35: permukaan lantai farming. Map 1 ubin R34FarmTile
-- (y 0,42 tebal 0,28 -> permukaan 0,56); map lain FarmFloor
-- (y 0,09 tebal 0,18 -> permukaan 0,18). Dulu kaki visual
-- ditanam di y=0 sehingga tenggelam 0,56 stud di Map 1.
local function minionFloorY(object)
	local mapValue = object:FindFirstChild("MapId")
	local mapId = mapValue and mapValue:IsA("ValueBase") and mapValue.Value or 1
	return mapId == 1 and 0.56 or 0.18
end

-- Sinkronkan visual breakable/minion ke posisi part-nya.
local function syncBreakableModel(object, spinAngle, pitch, roll)
	local entry = breakableModels[object]
	if not entry or not entry.Model.Parent then
		return
	end
	local model = entry.Model
	if model:IsA("BasePart") then
		-- 0.0.35: kaki visual persis di permukaan lantai farming
		-- (bounds minion tinggi 3,137 -> diskala Height 2,75/elite
		-- 4,0; pusat = lantai + Height/2), bukan mengikuti pusat
		-- part klik yang lebih rendah.
		local floorY = minionFloorY(object)
		local y = floorY + entry.Height / 2 + 0.02
		-- 0.0.24 DEFINITIF: GLB wajah +Z (mata z=+1,518, ekor
		-- z=-1,668 terukur dari file), tetapi konversi upload
		-- Open Cloud membalik Z: wajah lokal Roblox -Z. Yaw pi
		-- lama = flip ganda (pemilik: membelakangi). facing=
		-- atan2(-look.X,-look.Z) memetakan -Z ke target, jadi
		-- tanpa pi dot(wajah, target)=+1. Pitch/roll dinegasikan.
		model.CFrame = CFrame.new(object.Position.X, y, object.Position.Z)
			* CFrame.Angles(-(pitch or 0), spinAngle or 0, -(roll or 0))
		local ring = object:FindFirstChild("RarityRing")
		if ring then
			ring.CFrame = CFrame.new(object.Position.X, floorY + 0.07, object.Position.Z)
				* CFrame.Angles(0, 0, math.rad(90))
		end
		if entry.Shadow then
			-- Bayangan bulat di atas lantai (dulu 0,32 = di bawah
			-- permukaan ubin Map 1 0,56, jadi tak terlihat).
			entry.Shadow.CFrame = CFrame.new(object.Position.X, floorY + 0.04, object.Position.Z)
				* CFrame.Angles(0, 0, math.rad(90))
		end
		if entry.Crest then
			entry.Crest.CFrame = CFrame.new(
				object.Position.X,
				y + entry.Height / 2 + 0.35,
				object.Position.Z
			) * CFrame.Angles(-(pitch or 0), spinAngle or 0, -(roll or 0))
		end
		return
	end
	entry.Yaw = spinAngle or entry.Yaw or 0
	local bbCF, bbSize = model:GetBoundingBox()
	local offset = model:GetPivot():Inverse() * bbCF
	local y = object.Position.Y
	if object.Parent and object.Parent.Name == "Minions" then
		-- 0.0.39 visual Model template: kaki di lantai farming.
		y = minionFloorY(object) + bbSize.Y / 2 + 0.02
	end
	local desired = CFrame.new(object.Position.X, y, object.Position.Z)
		* CFrame.Angles(-(pitch or 0), spinAngle or 0, -(roll or 0))
	model:PivotTo(desired * offset:Inverse())
	local ring = object:FindFirstChild("RarityRing")
	if ring then
		ring.CFrame = CFrame.new(object.Position.X, 0.35, object.Position.Z)
			* CFrame.Angles(0, 0, math.rad(90))
	end
end

-- 0.0.35: tanam semua visual minion di lantai sejak spawn,
-- tidak menunggu gerakan AI pertama.
do
	local folder = Workspace:FindFirstChild("Minions")
	if folder then
		for _, object in ipairs(folder:GetChildren()) do
			if object:IsA("BasePart") then
				syncBreakableModel(object, 0)
			end
		end
	end
end

local function buildDragonModel(dragon)
	-- Gaya chibi 3D ala pet simulator: badan kubus membulat, wajah besar
	-- di depan, tanduk kecil, sayap kelelawar mungil, kaki pendek.
	local rarity = Config.GetRarity(dragon.Rarity)
	local template, isNewTemplate = pickDragonTemplate(dragon, rarity)
	if template then
		-- 0.0.23: mesh chibi IMUT (kepala besar bulat, mata besar,
		-- pipi pink, badan mungil) garang secukupnya; rarity makin
		-- tinggi makin besar/garang. Ukuran keseluruhan diturunkan
		-- ~40% dari 0.0.22 agar tidak memenuhi layar HP.
		local model = template:Clone()
		model.Name = dragon.Name
		local mapId = dragon.MapId or 1
		local rank = ({
			Basic = 1,
			Uncommon = 2,
			Rare = 3,
			Epic = 4,
			Legendary = 5,
			Mythical = 6,
			Secret = 7,
			God = 8,
		})[rarity.Name] or 1
		local rarityScale = {
			-- 0.0.26 lebih kecil agar tidak makan space; God terbesar.
			Basic = 0.19,
			Uncommon = 0.225,
			Rare = 0.265,
			Epic = 0.31,
			Legendary = 0.365,
			Mythical = 0.43,
			Secret = 0.5,
			God = 0.59,
		}
		local scale = rarityScale[rarity.Name] or 0.36
		if rarity.Name == "God" then
			local variant = dragon.GodVariant or "Normal"
			-- 0.0.35: semua skala dibagi dua (pemilik: naga
			-- menumpuk menutupi layar); God tetap terbesar relatif.
			scale = variant == "Exclusive" and 0.74 or variant == "Limited" and 0.66 or 0.59
		end
		-- 0.0.39 bagian template baru: Body/LeftWing/RightWing/
		-- Tail (satu bagian)/LowerJaw; Body jadi PrimaryPart.
		local body = model:FindFirstChild("Body") or model:FindFirstChildWhichIsA("BasePart", true)
		if body and body:IsA("BasePart") then
			model.PrimaryPart = body
		else
			body = model:FindFirstChildWhichIsA("BasePart", true)
			if body then
				model.PrimaryPart = body
			end
		end
		pcall(function()
			model:ScaleTo(scale)
		end)
		-- Simpan CFrame relatif tiap bagian berengsel setelah
		-- skala: engsel generik server+klien berputar dari pivot
		-- attribute (PivotOffset/CenterOffset) bila template
		-- menyediakannya, selain itu dari posisi dasar bagian.
		local modelPivot = model:GetPivot()
		for _, partName in ipairs({
			"Body",
			"LeftWing",
			"RightWing",
			"Tail",
			"TailSeg1",
			"TailSeg2",
			"TailSeg3",
			"LowerJaw",
		}) do
			local piece = model:FindFirstChild(partName)
			if piece and piece:IsA("BasePart") then
				piece:SetAttribute("BaseRelCFrame", modelPivot:Inverse() * piece.CFrame)
				-- 0.0.39 engsel asli template: Vector3Value anak
				-- part (satuan template) -> attribute ter-skala.
				local pv = piece:FindFirstChild("PivotOffsetValue")
				local cv = piece:FindFirstChild("CenterOffsetValue")
				if pv and cv and pv:IsA("Vector3Value") and cv:IsA("Vector3Value") then
					piece:SetAttribute("PivotOffset", pv.Value * scale)
					piece:SetAttribute("CenterOffset", cv.Value * scale)
				end
			end
		end
		-- 0.0.24: wajah lokal Roblox -Z, lookAt murni, MeshYaw 0.
		model:SetAttribute("MeshYaw", 0)
		model:SetAttribute("DragonId", dragon.Id)
		model:SetAttribute("RarityName", rarity.Name)
		model:SetAttribute("GodVariant", dragon.GodVariant)
		model:SetAttribute("MapId", mapId)
		model:SetAttribute("RarityRank", rank)
		model:SetAttribute("DragonScale", scale)
		model:SetAttribute("TemplateName", template.Name)
		model:SetAttribute("NewTemplate", isNewTemplate == true)
		model:SetAttribute("Gold", dragon.Gold == true)
		model:SetAttribute("AttackState", "Idle")
		model:SetAttribute("AttackAt", 0)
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
			-- 0.0.35: tint semua bagian mesh (body/sayap/ekor/rahang)
			for _, piece in ipairs(model:GetChildren()) do
				if piece:IsA("BasePart") then
					-- 0.0.39 varian emas: tint emas penuh
					-- (sayap emas lebih pekat), rarity sama.
					if dragon.Gold == true then
						piece.Color = (piece.Name == "LeftWing" or piece.Name == "RightWing")
								and Config.GoldWingColor
							or Config.GoldColor
					elseif not isNewTemplate then
						-- Template baru sudah berwarna per
						-- map/rarity: jangan ditimpa tint lama.
						piece.Color = tints[rarity.Name] or tints.Basic
					end
				end
			end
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
		-- 0.0.35 rahang = bagian mesh LowerJaw berengsel.
		-- Cincin rarity di bawah: makin besar dan menyala per rank.
		orn(
			"RarityRing",
			Enum.PartType.Cylinder,
			Vector3.new(0.16, 2.2 + rank * 0.28, 2.2 + rank * 0.28),
			Vector3.new(0, -1.35, -0.1),
			accent,
			rank >= 3 and Enum.Material.Neon or nil,
			CFrame.Angles(0, 0, math.rad(90)),
			0.32 - rank * 0.02
		)
		-- 0.0.35 wajah/sayap = mesh berengsel, overlay lama dihapus.
		-- Ornamen rarity tinggi: permata, mahkota, halo, aura.
		if rank >= 4 and rarity.Name ~= "God" and not isNewTemplate then
			local gem = orn(
				"ForeheadGem",
				Enum.PartType.Ball,
				Vector3.new(0.5, 0.5, 0.3) * (0.7 + rank * 0.12),
				Vector3.new(0, 0.78, 1.18),
				wing,
				Enum.Material.Neon
			)
			local sparkles = Instance.new("ParticleEmitter")
			sparkles.Rate = math.min(8, 2 + rank) -- 0.0.25 aura maks 8/dtk
			sparkles.Lifetime = NumberRange.new(0.5, 1)
			sparkles.Speed = NumberRange.new(0.6, 1.4)
			sparkles.Color = ColorSequence.new(accent)
			sparkles.LightEmission = 1
			sparkles.Parent = gem
		end
		if rank >= 5 and rarity.Name ~= "God" and not isNewTemplate then
			for i = 0, 4 do
				local ang = i / 5 * math.pi * 2
				orn(
					"GoldCrown" .. i,
					Enum.PartType.Wedge,
					Vector3.new(0.34, 0.95, 0.34) * (0.7 + rank * 0.12),
					Vector3.new(math.cos(ang) * 0.48, 1.12, 0.50 + math.sin(ang) * 0.48),
					gold,
					Enum.Material.Neon
				)
			end
		end
		if rank >= 6 and rarity.Name ~= "God" and not isNewTemplate then
			orn(
				"MythicHalo",
				Enum.PartType.Cylinder,
				Vector3.new(0.15, 2.1, 2.1),
				Vector3.new(0, 1.62, 0.50),
				Color3.fromRGB(255, 235, 150),
				Enum.Material.Neon,
				CFrame.Angles(0, 0, math.rad(90)),
				0.18
			)
		end
		if rank >= 5 and not isNewTemplate then
			-- Aura makin kuat: Legendary tipis, Secret/God pekat.
			orn(
				"RarityAura",
				Enum.PartType.Ball,
				Vector3.new(3.0, 2.6, 3.4),
				Vector3.new(0, 0.1, 0),
				accent,
				Enum.Material.Neon,
				nil,
				0.92 - (rank - 5) * 0.07
			)
		end
		if rank == 7 and not isNewTemplate then
			for i = 0, 5 do
				local ang = i / 6 * math.pi * 2
				orn(
					"OrbitStar" .. i,
					Enum.PartType.Ball,
					Vector3.new(0.42, 0.42, 0.42),
					Vector3.new(
						math.cos(ang) * 1.8,
						0.7 + math.sin(ang * 2) * 0.55,
						0.1 + math.sin(ang) * 1.8
					),
					Color3.fromRGB(255, 240, 170),
					Enum.Material.Neon
				)
			end
		end
		if rarity.Name == "God" and not isNewTemplate then
			local variant = dragon.GodVariant or "Normal"
			local mapColor = MAP_BODY_COLORS[mapId] or accent
			local auraColor = variant == "Exclusive" and Color3.fromRGB(190, 140, 255)
				or variant == "Limited" and gold
				or mapColor
			if variant ~= "Normal" then
				orn(
					"GodSwirlRing",
					Enum.PartType.Cylinder,
					Vector3.new(0.16, 5.2, 5.2),
					Vector3.new(0, 0.1, 0),
					auraColor,
					Enum.Material.Neon,
					CFrame.Angles(math.rad(24), 0, math.rad(90)),
					0.3
				)
			end
			local crownColor = variant == "Normal" and mapColor or gold
			for i = 0, 4 do
				local ang = i / 5 * math.pi * 2
				local cx = math.cos(ang) * 0.58
				local cz = 0.50 + math.sin(ang) * 0.48
				if variant == "Exclusive" then
					orn(
						"GodStarCrown" .. i,
						Enum.PartType.Ball,
						Vector3.new(0.46, 0.46, 0.46),
						Vector3.new(cx, 1.28, cz),
						Color3.fromRGB(255, 240, 170),
						Enum.Material.Neon
					)
				else
					orn(
						"GodCrown" .. i,
						Enum.PartType.Wedge,
						Vector3.new(0.34, 0.9, 0.34),
						Vector3.new(cx, 1.16, cz),
						crownColor,
						Enum.Material.Neon
					)
				end
			end
		end
		-- 0.0.35 ekor = TailSeg1-3 mesh berengsel.
		if body then
			local billboard = Instance.new("BillboardGui")
			billboard.Name = "DragonTag"
			-- 0.0.35: label ikut mengecil bersama naga.
			billboard.Size = UDim2.new(1.6, 0, 0.46, 0)
			billboard.StudsOffset = Vector3.new(0, 0.75 + scale, 0)
			billboard.AlwaysOnTop = true
			billboard.MaxDistance = 42
			billboard.Parent = body
			local label = Instance.new("TextLabel")
			label.Size = UDim2.new(1, 0, 1, 0)
			label.BackgroundTransparency = 1
			label.Text = dragon.Name
				.. (dragon.Gold == true and " ★GOLD" or "")
				.. "\n"
				.. rarity.Name
			label.TextColor3 = dragon.Gold == true and Config.GoldColor
				or tints[rarity.Name]
				or Color3.fromRGB(255, 255, 255)
			label.TextStrokeTransparency = 0.25
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.Parent = billboard
		end
		return model
	end
	local bodyColor = dragon.Gold == true and Config.GoldColor
		or MAP_BODY_COLORS[dragon.MapId or 1]
		or rarity.Color
	local wingColor = dragon.Gold == true and Config.GoldWingColor or rarity.WingColor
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
	local body = part(
		"Body",
		Enum.PartType.Ball,
		Vector3.new(2.45, 2.35, 2.2),
		Vector3.new(0, 0, 0),
		bodyColor
	)
	for _, side in ipairs({ -1, 1 }) do
		part(
			"Cheek",
			Enum.PartType.Ball,
			Vector3.new(0.95, 0.95, 0.95),
			Vector3.new(0.92 * side, -0.28, -0.62),
			bodyColor
		)
	end
	part(
		"HeadTop",
		Enum.PartType.Ball,
		Vector3.new(1.9, 1.15, 1.8),
		Vector3.new(0, 0.82, -0.12),
		bodyColor
	)
	-- Perut terang di depan bawah
	part(
		"Belly",
		Enum.PartType.Ball,
		Vector3.new(1.35, 1.25, 0.55),
		Vector3.new(0, -0.52, -0.88),
		Color3.fromRGB(255, 246, 224)
	)
	-- Mata putih besar + pupil + kilau
	for _, side in ipairs({ -1, 1 }) do
		part(
			"EyeWhite",
			Enum.PartType.Ball,
			Vector3.new(0.78, 0.62, 0.34),
			Vector3.new(0.52 * side, 0.38, -1.02),
			Color3.fromRGB(255, 255, 255)
		)
		part(
			"Pupil",
			Enum.PartType.Ball,
			Vector3.new(0.38, 0.44, 0.2),
			Vector3.new(0.52 * side, 0.34, -1.18),
			Color3.fromRGB(28, 30, 48)
		)
		part(
			"Sparkle",
			Enum.PartType.Ball,
			Vector3.new(0.16, 0.16, 0.1),
			Vector3.new(0.4 * side, 0.52, -1.28),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.Neon
		)
		-- Alis tegas miring ke tengah (garang)
		part(
			"Brow",
			Enum.PartType.Block,
			Vector3.new(0.85, 0.2, 0.16),
			Vector3.new(0.52 * side, 0.78, -1.08),
			Color3.fromRGB(38, 42, 60),
			nil,
			CFrame.Angles(0, 0, math.rad(26 * side))
		)
		-- Pipi merona
		local blush = part(
			"Blush",
			Enum.PartType.Ball,
			Vector3.new(0.42, 0.26, 0.12),
			Vector3.new(0.92 * side, -0.08, -1.0),
			Color3.fromRGB(255, 150, 180)
		)
		blush.Transparency = 0.35
		-- Lubang hidung
		part(
			"Nostril",
			Enum.PartType.Ball,
			Vector3.new(0.11, 0.11, 0.08),
			Vector3.new(0.16 * side, -0.02, -1.06),
			Color3.fromRGB(70, 60, 80)
		)
	end
	-- Moncong membulat + rahang bawah tegas
	part(
		"Muzzle",
		Enum.PartType.Ball,
		Vector3.new(1.15, 0.72, 0.7),
		Vector3.new(0, -0.28, -0.95),
		Color3.fromRGB(255, 246, 224)
	)
	part(
		"Jaw",
		Enum.PartType.Ball,
		Vector3.new(0.95, 0.4, 0.6),
		Vector3.new(0, -0.62, -0.88),
		bodyColor
	)
	-- Senyum kecil + dua taring
	for i, dx in ipairs({ -0.3, -0.15, 0, 0.15, 0.3 }) do
		part(
			"Smile" .. i,
			Enum.PartType.Block,
			Vector3.new(0.16, 0.09, 0.08),
			Vector3.new(dx, -0.3 + math.abs(dx) * 0.55, -1.07),
			Color3.fromRGB(70, 50, 70)
		)
	end
	for _, side in ipairs({ -1, 1 }) do
		part(
			"Fang",
			Enum.PartType.Wedge,
			Vector3.new(0.22, 0.52, 0.14),
			Vector3.new(0.3 * side, -0.5, -1.07),
			Color3.fromRGB(255, 255, 255),
			nil,
			CFrame.Angles(math.rad(180), 0, 0)
		)
	end
	-- Tanduk kecil di kepala + duri tengah
	for _, side in ipairs({ -1, 1 }) do
		part(
			"Horn",
			Enum.PartType.Wedge,
			Vector3.new(0.55, 1.35, 0.55),
			Vector3.new(0.78 * side, 1.62, -0.2),
			wingColor,
			nil,
			CFrame.Angles(math.rad(-18), 0, math.rad(-24 * side))
		)
		part(
			"HornTip",
			Enum.PartType.Wedge,
			Vector3.new(0.36, 0.95, 0.36),
			Vector3.new(1.08 * side, 2.28, -0.42),
			wingColor,
			nil,
			CFrame.Angles(math.rad(-38), 0, math.rad(-42 * side))
		)
		-- Sirip telinga
		part(
			"EarFin",
			Enum.PartType.Wedge,
			Vector3.new(0.14, 0.8, 0.6),
			Vector3.new(1.18 * side, 0.72, -0.35),
			wingColor,
			nil,
			CFrame.Angles(0, 0, math.rad(-42 * side))
		)
	end
	part(
		"HeadSpike",
		Enum.PartType.Wedge,
		Vector3.new(0.4, 0.75, 0.4),
		Vector3.new(0, 1.45, -0.1),
		wingColor
	)
	-- Sayap kelelawar mungil berlapis (mengepak di Heartbeat)
	for _, side in ipairs({ -1, 1 }) do
		local wingName = side < 0 and "LeftWing" or "RightWing"
		part(
			wingName,
			Enum.PartType.Wedge,
			Vector3.new(3.1, 2.1, 0.16),
			Vector3.new(2.35 * side, 0.75, 0.42),
			wingColor,
			nil,
			CFrame.Angles(0, math.rad(18 * side), math.rad(-30 * side))
		)
		part(
			wingName .. "Membrane",
			Enum.PartType.Wedge,
			Vector3.new(2.5, 1.5, 0.1),
			Vector3.new(2.3 * side, 0.42, 0.36),
			Color3.fromRGB(255, 240, 248),
			nil,
			CFrame.Angles(0, math.rad(18 * side), math.rad(-30 * side))
		)
		part(
			wingName .. "Tip",
			Enum.PartType.Wedge,
			Vector3.new(2.2, 1.5, 0.14),
			Vector3.new(3.6 * side, 0.15, 0.85),
			wingColor,
			nil,
			CFrame.Angles(0, math.rad(30 * side), math.rad(-52 * side))
		)
		-- Tangan mungil
		part(
			"Arm",
			Enum.PartType.Ball,
			Vector3.new(0.58, 0.72, 0.58),
			Vector3.new(1.18 * side, -0.62, -0.78),
			bodyColor
		)
		-- Kaki pendek
		part(
			"Foot",
			Enum.PartType.Block,
			Vector3.new(0.66, 0.45, 0.95),
			Vector3.new(0.58 * side, -1.28, -0.42),
			bodyColor
		)
	end
	-- Duri punggung + ekor mungil berujung menyala
	for i, z in ipairs({ 0.35, 0.75, 1.1 }) do
		part(
			"BackSpike" .. i,
			Enum.PartType.Wedge,
			Vector3.new(0.46, 0.95 - i * 0.14, 0.46),
			Vector3.new(0, 1.18 - i * 0.16, z),
			wingColor,
			nil,
			CFrame.Angles(math.rad(24), 0, 0)
		)
	end
	part(
		"Tail",
		Enum.PartType.Ball,
		Vector3.new(0.72, 0.62, 1.15),
		Vector3.new(0, -0.62, 1.35),
		bodyColor
	)
	part(
		"TailTip",
		Enum.PartType.Ball,
		Vector3.new(0.55, 0.55, 0.55),
		Vector3.new(0, -0.35, 1.95),
		wingColor,
		Enum.Material.Neon
	)
	-- Ciri khas tiap map: aksesori unik sesuai asal naga.
	local mapId = dragon.MapId or 1
	if mapId == 1 then
		-- Dragon Meadow: tunas daun + bunga di kepala
		part(
			"SproutStem",
			Enum.PartType.Cylinder,
			Vector3.new(0.55, 0.12, 0.12),
			Vector3.new(0.3, 1.72, -0.55),
			Color3.fromRGB(80, 190, 100),
			nil,
			CFrame.Angles(0, 0, math.rad(90))
		)
		for _, side in ipairs({ -1, 1 }) do
			part(
				"Leaf",
				Enum.PartType.Ball,
				Vector3.new(0.62, 0.22, 0.4),
				Vector3.new(0.3 + 0.3 * side, 2.02, -0.55),
				Color3.fromRGB(95, 220, 120),
				nil,
				CFrame.Angles(0, 0, math.rad(28 * side))
			)
		end
		for i = 0, 4 do
			local ang = i / 5 * math.pi * 2
			part(
				"FlowerPetal" .. i,
				Enum.PartType.Ball,
				Vector3.new(0.3, 0.16, 0.3),
				Vector3.new(-0.62 + math.cos(ang) * 0.26, 1.32, -0.72 + math.sin(ang) * 0.26),
				Color3.fromRGB(255, 150, 205)
			)
		end
		part(
			"FlowerCore",
			Enum.PartType.Ball,
			Vector3.new(0.28, 0.2, 0.28),
			Vector3.new(-0.62, 1.38, -0.72),
			Color3.fromRGB(255, 220, 90),
			Enum.Material.Neon
		)
	elseif mapId == 2 then
		-- Frost Dragon Peaks: mahkota kristal es + topi salju
		part(
			"SnowCap",
			Enum.PartType.Ball,
			Vector3.new(1.7, 0.62, 1.6),
			Vector3.new(0, 1.28, -0.15),
			Color3.fromRGB(245, 252, 255)
		)
		for i, dx in ipairs({ -0.55, 0, 0.55 }) do
			part(
				"IceCrystal" .. i,
				Enum.PartType.Wedge,
				Vector3.new(0.34, 1.05 - math.abs(dx) * 0.55, 0.34),
				Vector3.new(dx, 1.95 - math.abs(dx) * 0.3, -0.35),
				Color3.fromRGB(165, 232, 255),
				Enum.Material.Neon,
				CFrame.Angles(math.rad(-10), 0, math.rad(-14 * dx * 2))
			)
		end
		for _, side in ipairs({ -1, 1 }) do
			part(
				"Icicle",
				Enum.PartType.Wedge,
				Vector3.new(0.2, 0.62, 0.2),
				Vector3.new(1.05 * side, -0.25, -0.85),
				Color3.fromRGB(195, 240, 255),
				Enum.Material.Neon,
				nil
			)
		end
	elseif mapId == 3 then
		-- Map 3 (api): jambul api + retakan lava menyala
		for i, dx in ipairs({ -0.4, 0, 0.4 }) do
			part(
				"Flame" .. i,
				Enum.PartType.Wedge,
				Vector3.new(0.42, 1.15 - math.abs(dx), 0.42),
				Vector3.new(dx, 1.85 - math.abs(dx) * 0.4, -0.3),
				i == 2 and Color3.fromRGB(255, 205, 80) or Color3.fromRGB(255, 120, 55),
				Enum.Material.Neon,
				CFrame.Angles(math.rad(-12), 0, math.rad(-18 * dx * 2))
			)
		end
		for i, pos in ipairs({ { -0.8, 0.75 }, { 0.85, 0.2 }, { -0.7, -0.75 }, { 0.75, -0.9 } }) do
			part(
				"LavaCrack" .. i,
				Enum.PartType.Block,
				Vector3.new(0.42, 0.12, 0.08),
				Vector3.new(pos[1], pos[2], -1.04),
				Color3.fromRGB(255, 150, 60),
				Enum.Material.Neon,
				nil,
				CFrame.Angles(0, 0, math.rad(24 * i))
			)
		end
	elseif mapId == 4 then
		-- Map 4 (laut): sirip gelombang + gelembung + kerang
		for i, dx in ipairs({ -0.55, 0, 0.55 }) do
			part(
				"WaveFin" .. i,
				Enum.PartType.Ball,
				Vector3.new(0.55, 0.85 - math.abs(dx) * 0.5, 0.2),
				Vector3.new(dx, 1.62 - math.abs(dx) * 0.35, -0.3),
				Color3.fromRGB(90, 205, 255),
				Enum.Material.Neon
			)
		end
		for i, pos in ipairs({ { -1.25, 0.9 }, { 1.3, 1.25 }, { 1.15, 0.45 } }) do
			local bubble = part(
				"Bubble" .. i,
				Enum.PartType.Ball,
				Vector3.new(0.42, 0.42, 0.42),
				Vector3.new(pos[1], pos[2], -0.6),
				Color3.fromRGB(200, 240, 255),
				Enum.Material.Neon
			)
			bubble.Transparency = 0.45
		end
		part(
			"Shell",
			Enum.PartType.Ball,
			Vector3.new(0.62, 0.55, 0.3),
			Vector3.new(-0.78, 1.25, -0.7),
			Color3.fromRGB(255, 205, 225)
		)
	elseif mapId == 5 then
		-- Map 5 (langit): kerah awan + halo emas
		for i = 0, 6 do
			local ang = i / 7 * math.pi * 2
			part(
				"CloudCollar" .. i,
				Enum.PartType.Ball,
				Vector3.new(0.72, 0.52, 0.72),
				Vector3.new(math.cos(ang) * 1.05, -1.02, math.sin(ang) * 0.92),
				Color3.fromRGB(255, 255, 255)
			)
		end
		local halo = part(
			"Halo",
			Enum.PartType.Cylinder,
			Vector3.new(0.14, 1.35, 1.35),
			Vector3.new(0, 2.35, -0.3),
			Color3.fromRGB(255, 220, 110),
			Enum.Material.Neon,
			nil,
			CFrame.Angles(0, 0, math.rad(90))
		)
		halo.Transparency = 0.15
	else
		-- Map 6 (galaksi): bintang melayang + bintik nebula
		for i, pos in ipairs({
			{ -1.2, 1.5 },
			{ 1.25, 1.8 },
			{ 0, 2.35 },
			{ -1.35, 0.5 },
			{ 1.4, 0.7 },
		}) do
			part(
				"Star" .. i,
				Enum.PartType.Ball,
				Vector3.new(0.3, 0.3, 0.16),
				Vector3.new(pos[1], pos[2], -0.55),
				Color3.fromRGB(255, 240, 170),
				Enum.Material.Neon
			)
			part(
				"StarArm" .. i,
				Enum.PartType.Block,
				Vector3.new(0.62, 0.13, 0.1),
				Vector3.new(pos[1], pos[2], -0.55),
				Color3.fromRGB(255, 240, 170),
				Enum.Material.Neon
			)
		end
		for i, pos in ipairs({ { -0.85, 0.85 }, { 0.9, -0.35 }, { -0.75, -0.95 } }) do
			local spot = part(
				"Nebula" .. i,
				Enum.PartType.Ball,
				Vector3.new(0.5, 0.4, 0.14),
				Vector3.new(pos[1], pos[2], -1.03),
				Color3.fromRGB(215, 150, 255),
				Enum.Material.Neon
			)
			spot.Transparency = 0.3
		end
	end

	-- Bayangan lembut
	local shadow = part(
		"Shadow",
		Enum.PartType.Cylinder,
		Vector3.new(0.08, 2.7, 2.7),
		Vector3.new(0, -1.85, 0.1),
		Color3.fromRGB(40, 45, 70),
		nil,
		CFrame.Angles(0, 0, math.rad(90))
	)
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
		Basic = 0.19,
		Uncommon = 0.225,
		Rare = 0.265,
		Epic = 0.31,
		Legendary = 0.365,
		Mythical = 0.43,
		Secret = 0.5,
		God = 0.59,
	}
	model.PrimaryPart = body
	-- Kemewahan naik per rarity: permata dahi (Epic+), mahkota emas
	-- (Legendary+), halo (Mythical+), bintang melayang (Secret+).
	local rank = ({
		Basic = 1,
		Uncommon = 2,
		Rare = 3,
		Epic = 4,
		Legendary = 5,
		Mythical = 6,
		Secret = 7,
		God = 8,
	})[rarity.Name] or 1
	if rank >= 4 then
		part(
			"ForeheadGem",
			Enum.PartType.Ball,
			Vector3.new(0.42, 0.42, 0.24),
			Vector3.new(0, 0.95, -1.05),
			wingColor,
			Enum.Material.Neon
		)
	end
	if rank >= 5 and rarity.Name ~= "God" then
		for i = 0, 4 do
			local ang = i / 5 * math.pi * 2
			part(
				"Crown" .. i,
				Enum.PartType.Wedge,
				Vector3.new(0.3, 0.8, 0.3),
				Vector3.new(math.cos(ang) * 0.58, 2.0, -0.25 + math.sin(ang) * 0.58),
				Color3.fromRGB(255, 220, 90),
				Enum.Material.Neon
			)
		end
	end
	if rank >= 6 then
		local halo = part(
			"Halo",
			Enum.PartType.Cylinder,
			Vector3.new(0.16, 1.7, 1.7),
			Vector3.new(0, 2.85, -0.25),
			Color3.fromRGB(255, 235, 150),
			Enum.Material.Neon,
			nil,
			CFrame.Angles(0, 0, math.rad(90))
		)
		halo.Transparency = 0.25
	end
	if rank >= 7 then
		for i = 0, 5 do
			local ang = i / 6 * math.pi * 2
			part(
				"OrbitStar" .. i,
				Enum.PartType.Ball,
				Vector3.new(0.3, 0.3, 0.3),
				Vector3.new(math.cos(ang) * 2.1, 0.9 + math.sin(ang * 2) * 0.5, math.sin(ang) * 2.1),
				Color3.fromRGB(255, 240, 170),
				Enum.Material.Neon
			)
		end
	end
	local scale = rarityScale[rarity.Name] or 0.265
	if rarity.Name == "God" then
		local variant = dragon.GodVariant or "Normal"
		-- 0.0.35: disamakan jalur mesh (dulu 1,48/2,1/1,9 tidak
		-- konsisten), lalu dibagi dua: 0,74/0,66/0,59.
		scale = variant == "Exclusive" and 0.74 or variant == "Limited" and 0.66 or 0.59
		local auraColor = variant == "Exclusive" and Color3.fromRGB(190, 140, 255)
			or variant == "Limited" and Color3.fromRGB(255, 215, 90)
			or wingColor
		local aura = part(
			"GodAura",
			Enum.PartType.Ball,
			Vector3.new(4.6, 4.6, 4.6),
			Vector3.new(0, 0.2, 0.2),
			auraColor,
			Enum.Material.Neon
		)
		aura.Transparency = variant == "Exclusive" and 0.72 or 0.82
		for i = 0, 4 do
			local ang = i / 5 * math.pi * 2
			part(
				"GodCrown" .. i,
				Enum.PartType.Wedge,
				Vector3.new(0.34, 0.95, 0.34),
				Vector3.new(math.cos(ang) * 0.62, 2.15, -0.25 + math.sin(ang) * 0.62),
				Color3.fromRGB(255, 220, 90),
				Enum.Material.Neon
			)
		end
	end
	model:ScaleTo(scale)
	model:SetAttribute("DragonScale", scale)
	model:SetAttribute("DragonId", dragon.Id)
	model:SetAttribute("RarityName", rarity.Name)
	model:SetAttribute("GodVariant", dragon.GodVariant)
	model:SetAttribute("MapId", dragon.MapId or 1)
	model:SetAttribute("RarityRank", rank)
	model:SetAttribute("MeshYaw", 0)
	model:SetAttribute("TemplateName", "FallbackParts")
	model:SetAttribute("NewTemplate", false)
	model:SetAttribute("Gold", dragon.Gold == true)
	model:SetAttribute("AttackState", "Idle")
	model:SetAttribute("AttackAt", 0)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DragonTag"
	billboard.Size = UDim2.new(1.6, 0, 0.46, 0)
	billboard.StudsOffset = Vector3.new(0, 1.35, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 42
	billboard.Parent = body

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = dragon.Name .. (dragon.Gold == true and " ★GOLD" or "") .. "\n" .. rarity.Name
	label.TextColor3 = dragon.Gold == true and Config.GoldColor or Color3.fromRGB(255, 255, 255)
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
	local maxHp = math.max(
		60,
		math.floor(12 * dragonPower(dragon, data) * (1 + skillBonus(data, "Ketahanan")))
	)
	model:SetAttribute("MaxHP", maxHp)
	model:SetAttribute("HP", maxHp)
	model:SetAttribute("Fainted", false)
	model:SetAttribute("LastHurtAt", 0)
	local anchorPart = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not anchorPart then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DragonHpBar"
	billboard.Size = UDim2.new(1.25, 0, 0.18, 0)
	billboard.StudsOffset = Vector3.new(0, 0.55 + (model:GetAttribute("DragonScale") or 0.3), 0)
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
	fill.BackgroundColor3 = ratio > 0.5 and Color3.fromRGB(105, 235, 140)
		or (ratio > 0.25 and Color3.fromRGB(255, 205, 70) or Color3.fromRGB(255, 95, 95))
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
				notify(
					player,
					model.Name .. " pingsan! Bangkit lagi sebentar lagi.",
					Color3.fromRGB(255, 170, 170)
				)
				task.delay(6, function()
					if model.Parent then
						model:SetAttribute("HP", model:GetAttribute("MaxHP") or 60)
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

-- 0.0.50 TUNGGANGAN GOD EXCLUSIVE: avatar duduk LANGSUNG di
-- punggung naga, TANPA pelana visual. Seat tak terlihat hanya
-- mekanisme duduk Roblox; tidak ada mesh/part pelana yang tampil.
local function rideBoundsFor(position)
	if position.X > 170 then
		return { MinX = 176, MaxX = 344, MinZ = -92, MaxZ = 92 }
	end
	local mapIndex = math.clamp(math.floor(-position.Z / 200 + 0.5) + 1, 1, 6)
	local centerZ = -(mapIndex - 1) * 200
	return { MinX = -92, MaxX = 92, MinZ = centerZ - 94, MaxZ = centerZ + 94 }
end

local function rideGroundY(player, model, seat, position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excluded = { model }
	if player.Character then
		table.insert(excluded, player.Character)
	end
	if seat then
		table.insert(excluded, seat)
	end
	params.FilterDescendantsInstances = excluded
	local result =
		Workspace:Raycast(position + Vector3.new(0, 28, 0), Vector3.new(0, -75, 0), params)
	if result then
		return result.Position.Y + 3.45
	end
	return position.Y
end

local function clearRide(player, placeBeside)
	local state = rideState[player]
	if not state then
		player:SetAttribute("RidingGodExclusive", false)
		return
	end
	rideState[player] = nil
	player:SetAttribute("RidingGodExclusive", false)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid then
		humanoid.Sit = false
		-- 0.0.54: pulihkan kontrol lompat/putar yang dikunci
		-- selama menunggangi (anti auto-dismount tombol lompat).
		if state.JumpPower ~= nil then
			humanoid.JumpPower = state.JumpPower
		end
		if state.JumpHeight ~= nil then
			humanoid.JumpHeight = state.JumpHeight
		end
		if state.AutoRotate ~= nil then
			humanoid.AutoRotate = state.AutoRotate
		end
	end
	if placeBeside and root and state.Model and state.Model.Parent then
		local pivot = state.Model:GetPivot()
		root.CFrame = CFrame.new(pivot.Position + pivot.RightVector * 4.5 + Vector3.new(0, 1.5, 0))
			* CFrame.Angles(0, state.Yaw or 0, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	if state.Seat then
		state.Seat:Destroy()
	end
end

local function findEquippedGodExclusive(player)
	local data = playerData[player]
	if not data then
		return nil, nil
	end
	local dragon = nil
	for _, entry in ipairs(equippedEntries(data)) do
		if entry.Dragon.Rarity == "God" and entry.Dragon.GodVariant == "Exclusive" then
			dragon = entry.Dragon
			break
		end
	end
	if not dragon then
		return nil, nil
	end
	for _, model in ipairs(followerModels[player] or {}) do
		if model.Parent and model:GetAttribute("DragonId") == dragon.Id then
			return dragon, model
		end
	end
	return dragon, nil
end

local function toggleRideGodExclusive(player)
	if rideState[player] then
		clearRide(player, true)
		notify(player, "Turun dari God Exclusive.", Color3.fromRGB(190, 230, 255))
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	local dragon, model = findEquippedGodExclusive(player)
	if not dragon then
		notify(
			player,
			"God Exclusive belum terpasang. Pasang dulu lewat menu Naga.",
			Color3.fromRGB(255, 220, 150)
		)
		return
	end
	if not model then
		notify(
			player,
			"Model God Exclusive belum siap, coba lagi sebentar.",
			Color3.fromRGB(255, 220, 150)
		)
		return
	end
	if model:GetAttribute("Fainted") == true then
		notify(
			player,
			"God Exclusive sedang pingsan, tunggu bangkit dulu.",
			Color3.fromRGB(255, 190, 170)
		)
		return
	end
	local bounds = rideBoundsFor(root.Position)
	local start = root.Position + root.CFrame.LookVector * 6
	start = Vector3.new(
		math.clamp(start.X, bounds.MinX, bounds.MaxX),
		root.Position.Y,
		math.clamp(start.Z, bounds.MinZ, bounds.MaxZ)
	)
	start = Vector3.new(start.X, rideGroundY(player, model, nil, start), start.Z)
	local yaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)
	model:PivotTo(CFrame.new(start) * CFrame.Angles(0, yaw, 0))
	local _, boundsSize = model:GetBoundingBox()
	local seatOffsetY = math.clamp(boundsSize.Y * 0.34, 1.55, 3.1)
	local seatBack = math.clamp(boundsSize.Z * 0.035, -0.4, 0.9)
	local seat = Instance.new("Seat")
	seat.Name = "RideSeatNoSaddle"
	seat.Size = Vector3.new(2, 0.6, 2)
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanQuery = false
	seat.CanTouch = false
	seat.Massless = true
	seat:SetAttribute("NoSaddle", true)
	seat.CFrame = CFrame.new(start + Vector3.new(0, seatOffsetY, 0)) * CFrame.Angles(0, yaw, 0)
	-- 0.0.54 AKAR BUG auto-dismount: Seat TIDAK lagi anak model
	-- naga. AnimClient PivotTo model tiap frame (bob/roll lokal)
	-- ikut menggeser Seat anak model menjauhi avatar di klien,
	-- SeatWeld putus, SeatPart hilang, server menganggap turun.
	-- Seat di Workspace hanya digerakkan server mengikuti punggung.
	seat.Parent = Workspace
	rideState[player] = {
		DragonId = dragon.Id,
		Model = model,
		Seat = seat,
		Position = start,
		Velocity = Vector3.zero,
		Yaw = yaw,
		Bounds = bounds,
		SeatOffsetY = seatOffsetY,
		SeatBack = seatBack,
		StartedAt = os.clock(),
		LastSitAt = os.clock(),
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
		AutoRotate = humanoid.AutoRotate,
	}
	player:SetAttribute("RidingGodExclusive", true)
	-- Kunci lompat selama menunggangi: di HP tombol lompat dekat
	-- analog/tombol Turun dan lompat = lepas Seat di Roblox.
	-- Turun hanya lewat tombol Turun (atau teleport/respawn sah).
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.AutoRotate = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	humanoid:Sit(seat)
	notify(
		player,
		"Menunggangi God Exclusive tanpa pelana. Gerakkan analog untuk terbang, ketuk Turun untuk turun.",
		Color3.fromRGB(220, 190, 255)
	)
end

local function updateRideTarget(player, model, deltaTime, now)
	local state = rideState[player]
	if not state or state.Model ~= model then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or model:GetAttribute("Fainted") == true then
		clearRide(player, false)
		return nil
	end
	-- 0.0.54: SeatPart hilang sesaat BUKAN perintah turun.
	-- Dudukkan ulang (throttle) dan tetap menunggangi sampai
	-- tombol Turun ditekan / teleport / respawn sah.
	if humanoid.SeatPart ~= state.Seat and now - (state.LastSitAt or 0) > 0.35 then
		state.LastSitAt = now
		humanoid:Sit(state.Seat)
	end
	local move = humanoid.MoveDirection
	if state.InputDirection and now - (state.InputAt or 0) < 0.35 then
		move = state.InputDirection
	end
	move = Vector3.new(move.X, 0, move.Z)
	local desired = Vector3.zero
	if move.Magnitude > 0.08 then
		move = move.Unit
		desired = move * 18 -- 0.0.54 terbang tunggangan lebih pelan natural
		local targetYaw = math.atan2(-move.X, -move.Z)
		local diff = (targetYaw - state.Yaw + math.pi) % (math.pi * 2) - math.pi
		state.Yaw += diff * (1 - math.exp(-deltaTime * 4.5))
		state.TurnRate = diff
	else
		state.TurnRate = 0
	end
	state.Velocity = state.Velocity:Lerp(desired, 1 - math.exp(-deltaTime * 3.2))
	local nextPosition = state.Position + state.Velocity * deltaTime
	nextPosition = Vector3.new(
		math.clamp(nextPosition.X, state.Bounds.MinX, state.Bounds.MaxX),
		nextPosition.Y,
		math.clamp(nextPosition.Z, state.Bounds.MinZ, state.Bounds.MaxZ)
	)
	local groundY = rideGroundY(player, model, state.Seat, nextPosition)
	nextPosition = Vector3.new(
		nextPosition.X,
		nextPosition.Y + (groundY - nextPosition.Y) * (1 - math.exp(-deltaTime * 3.2)),
		nextPosition.Z
	)
	state.Position = nextPosition
	local speedRatio = math.clamp(state.Velocity.Magnitude / 18, 0, 1)
	local bob = math.sin(now * 5.34) * 0.18 -- 0.0.54 bob 0,85Hz
	local pitch = -0.06 - speedRatio * 0.12 + math.sin(now * 4.8) * 0.025
	local roll = math.clamp(-(state.TurnRate or 0) * 0.35, -0.38, 0.38)
	return CFrame.new(nextPosition + Vector3.new(0, bob, 0))
		* CFrame.Angles(0, state.Yaw, 0)
		* CFrame.Angles(pitch, 0, roll)
end

local function rebuildFollowers(player)
	local data = playerData[player]
	if not data then
		return
	end
	-- Model lama akan dihancurkan: turun dulu agar avatar tidak
	-- tertinggal duduk di Seat yang hilang.
	clearRide(player, true)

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

	-- Naga terpasang (otomatis terkuat atau pilihan manual menu Naga)
	-- mengikuti pemain; hanya power mereka yang dihitung.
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
-- 0.0.35: formasi diperlebar + diturunkan (naga separuh ukuran,
-- tetap melayang di atas tanah, tidak menutupi layar).
local FOLLOW_OFFSETS = {
	Vector3.new(-5.0, 2.0, 5.0),
	Vector3.new(5.0, 2.0, 5.0),
	Vector3.new(-6.4, 2.7, 8.6),
	Vector3.new(6.4, 2.7, 8.6),
	Vector3.new(-3.2, 3.4, 11.6),
	Vector3.new(3.2, 3.4, 11.6),
	-- 0.0.28 slot tambahan (maks 9) tidak lagi bertumpuk.
	Vector3.new(-7.6, 3.9, 12.4),
	Vector3.new(0, 4.4, 14.2),
	Vector3.new(7.6, 3.9, 12.4),
}

-- 0.0.39 engsel generik bagian naga template baru: putar bagian
-- pada pivot attribute (PivotOffset/HingeOffset + CenterOffset,
-- dalam ruang model setelah skala) bila template menyediakannya;
-- selain itu putar mengelilingi posisi dasar bagian
-- (BaseRelCFrame tersimpan saat model dibangun).
local function hingePart(pivot, piece, rotation)
	local pivotOffset = piece:GetAttribute("PivotOffset") or piece:GetAttribute("HingeOffset")
	local centerOffset = piece:GetAttribute("CenterOffset")
	if typeof(pivotOffset) == "Vector3" and typeof(centerOffset) == "Vector3" then
		piece.CFrame = pivot * CFrame.new(pivotOffset) * rotation * CFrame.new(centerOffset)
		return
	end
	local base = piece:GetAttribute("BaseRelCFrame")
	if typeof(base) == "CFrame" then
		piece.CFrame = pivot
			* CFrame.new(base.Position)
			* rotation
			* CFrame.new(-base.Position)
			* base
	end
end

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
			local attacking = attack
				and attack.Object.Parent
				and attack.Object:GetAttribute("Alive") == true
				and os.clock() < attack.Until
			-- 0.0.19 animasi responsif tanpa kalkulasi idle berat:
			-- pemain idle dianimasikan ~20Hz, menyerang tiap frame.
			-- 0.0.30: tanpa skip frame; skip+lerp membuat animasi
			-- tidak terlihat di HP pemilik.
			for index, model in ipairs(models) do
				if model.Parent then
					local rideTarget = updateRideTarget(player, model, deltaTime, now)
					-- 0.0.32 reset naga stuck: jauh >70 stud atau
					-- nyaris diam 2,5 dtk padahal formasi jauh ->
					-- snap balik ke formasi (tanpa rebuild model).
					local pivotPos = model:GetPivot().Position
					local distOwner = (pivotPos - root.Position).Magnitude
					local lastCheck = model:GetAttribute("StuckCheckAt") or 0
					if not rideTarget and distOwner > 70 then
						local off = FOLLOW_OFFSETS[index] or Vector3.new(0, 2.5, 4 + index)
						model:PivotTo(
							root.CFrame
								* CFrame.new(off)
								* CFrame.Angles(0, model:GetAttribute("MeshYaw") or 0, 0)
						)
						model:SetAttribute("StuckCheckAt", now)
						model:SetAttribute("StuckPos", root.Position)
						continue
					elseif not rideTarget and now - lastCheck > 2.5 then
						local prev = model:GetAttribute("StuckPos")
						if prev and distOwner > 16 and (pivotPos - prev).Magnitude < 0.6 then
							local off = FOLLOW_OFFSETS[index] or Vector3.new(0, 2.5, 4 + index)
							model:PivotTo(
								root.CFrame
									* CFrame.new(off)
									* CFrame.Angles(0, model:GetAttribute("MeshYaw") or 0, 0)
							)
						end
						model:SetAttribute("StuckCheckAt", now)
						model:SetAttribute("StuckPos", pivotPos)
					end
					-- 0.0.19 LOD naga >50 stud dari pemilik: snap
					-- ke posisi ikut tanpa squash/flap/trigonometri.
					if
						not rideTarget
						and not attacking
						and (model:GetPivot().Position - root.Position).Magnitude > 50
					then
						local offset = FOLLOW_OFFSETS[index] or Vector3.new(0, 2.5, 4 + index)
						model:PivotTo(
							root.CFrame
								* CFrame.new(offset)
								* CFrame.Angles(0, model:GetAttribute("MeshYaw") or 0, 0)
						)
						continue
					end
					-- 0.0.25 throttling (Antigravity): >45 stud
					-- update tiap 4 frame (~15Hz), hemat HP/kuota.
					if
						not rideTarget
						and not attacking
						and heartbeatFrame % 4 ~= 0
						and (model:GetPivot().Position - root.Position).Magnitude > 45
					then
						continue
					end
					local target
					-- 0.0.39 state serangan untuk AnimClient
					-- (gigit/sembur bergantian per slot; kibasan
					-- sayap dioverlay klien berkala). AttackAt =
					-- waktu server agar fase sinkron di klien.
					local attackStateName = attacking and (index % 2 == 1 and "Bite" or "Breath")
						or "Idle"
					if model:GetAttribute("AttackState") ~= attackStateName then
						model:SetAttribute("AttackState", attackStateName)
						model:SetAttribute("AttackAt", Workspace:GetServerTimeNow())
					end
					-- 0.0.17 animasi serangan jelas: tiap naga meluncur
					-- masuk (dive) bergantian mengikuti siklus hit 0,55 dtk,
					-- menunduk + miring saat memukul, lalu mundur lagi.
					local strike = 0
					local biteOpen = 0
					if rideTarget then
						-- Rider mengendalikan posisi; animasi serang tetap
						-- jalan lewat strike/biteOpen di bawah.
						target = rideTarget
						if attacking then
							strike = math.max(0, math.sin(now * 4.6 + index * 1.7)) * 0.5
							biteOpen = strike
						end
					elseif attacking then
						-- 0.0.26 serangan naga sungguhan: slot tetap
						-- mengelilingi target; ganjil MENGGIGIT (ancang,
						-- rahang membuka, snap), genap MENYEMBUR (hover
						-- jauh, kepala menunduk). Bukan orbit maju-mundur.
						local angle = (index - 1) * (math.pi * 2 / math.max(1, #models)) -- 0.0.28 slot aktual
						local center = attack.Object.Position + Vector3.new(0, 1.2, 0)
						local cycle = (os.clock() * 0.72 + index * 0.37) % 1 -- 0.0.54 siklus serang lebih pelan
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
							height = 3.0 + math.sin(os.clock() * 4.4 + index) * 0.18
							strike = math.max(0, math.sin(os.clock() * 4.6 + index * 1.7)) * 0.5
							biteOpen = strike
						end
						local pos = center
							+ Vector3.new(
								math.cos(angle) * radius,
								height - 1.2,
								math.sin(angle) * radius
							)
						target = CFrame.lookAt(pos, center)
					else
						local offset = FOLLOW_OFFSETS[index] or Vector3.new(0, 2.5, 4 + index)
						-- Badan naik-turun mengikuti kepakan 2,5Hz.
						local ownBob = math.sin(now * 5.34 + index * 1.4) * 0.18 -- 0.0.54 bob server 0,85Hz amp 0,18 (klien +0,22)
						local targetPosition = (root.CFrame * CFrame.new(
							offset.X,
							offset.Y + ownBob,
							offset.Z
						)).Position
						target =
							CFrame.lookAt(targetPosition, targetPosition + root.CFrame.LookVector)
					end
					-- Miring hidup: roll bergoyang + menunduk saat pingsan.
					local fainted = model:GetAttribute("Fainted") == true
					-- Banking: miring mengikuti laju belok player
					-- (selisih yaw root) + goyangan kepakan.
					local yawRate = root.AssemblyAngularVelocity.Y
					local bank = math.clamp(-yawRate * 0.55, -0.45, 0.45)
					local roll = rideTarget and 0
						or bank
							+ math.sin(now * 5.34 + index * 1.4 - 0.6) * 0.16 -- 0.0.54 roll pelan
							+ strike * 0.45 * (index % 2 == 0 and 1 or -1)
					-- 0.0.25 pitch dibatasi +-15 derajat (0,26 rad)
					-- agar tidak terbalik; strike maks 0,45.
					local pitch = rideTarget and 0
						or fainted and 0.85
						or math.clamp(
							math.sin(now * 5.34 + index * 1.4 - 0.9) * 0.15 + strike * 0.35,
							-0.42,
							0.55
						) -- 0.0.30 pitch besar
					-- 0.0.20: yaw mesh + goyangan kepala hidup;
					-- wajah ke arah gerak/target, bukan punggung.
					local sway = rideTarget and 0 or math.sin(now * 1.5 + index * 2.0) * 0.10 -- 0.0.29 kepala menoleh, dot>=0,99
					target = target
						* CFrame.Angles(0, (model:GetAttribute("MeshYaw") or 0) - sway, 0)
						* CFrame.Angles(-pitch, 0, -roll)
					-- Regen HP pelan di luar pertarungan.
					local hp = model:GetAttribute("HP") or 0
					local maxHp = model:GetAttribute("MaxHP") or hp
					if
						not fainted
						and hp < maxHp
						and now - (model:GetAttribute("LastHurtAt") or 0) > 5
					then
						model:SetAttribute("HP", math.min(maxHp, hp + maxHp * 0.02 * deltaTime))
						updateDragonHpBar(model)
					end
					local alpha = rideTarget and 1
						or 1 - math.exp(-deltaTime * (attacking and 10 or 7)) -- 0.0.54 follow lembut tidak menyentak
					model:PivotTo(model:GetPivot():Lerp(target, alpha))
					if rideTarget and rideState[player] and rideState[player].Model == model then
						local state = rideState[player]
						local pivotNow = model:GetPivot()
						local forward = Vector3.new(-math.sin(state.Yaw), 0, -math.cos(state.Yaw))
						state.Seat.CFrame = CFrame.new(
							pivotNow.Position
								+ Vector3.new(0, state.SeatOffsetY, 0)
								+ forward * state.SeatBack
						) * CFrame.Angles(0, state.Yaw, 0)
					end
					-- Squash-stretch hidup: badan memampat-memanjang
					-- mengikuti bob/dive, tidak kaku seperti patung.
					local bodyPart = model.PrimaryPart
					if bodyPart then
						local base = bodyPart:GetAttribute("BaseSize")
						if not base then
							base = bodyPart.Size
							bodyPart:SetAttribute("BaseSize", base)
						end
						local squash = 1 + math.sin(now * 5.34 + index * 1.4) * 0.07 - strike * 0.10 -- 0.0.54 squash halus
						bodyPart.Size = Vector3.new(
							base.X * (2 - squash) ^ 0.5,
							base.Y * squash,
							base.Z * (2 - squash) ^ 0.5
						)
					end
					-- Kepakan sayap: putar sayap mengelilingi badan.
					-- Kepakan penuh 2,5Hz (serang lebih cepat),
					-- amplitudo besar agar terbang terasa sungguhan.
					local flap = math.sin(now * (attacking and 8.48 or 5.34) + index * 1.4)
						* (attacking and 1.15 or 1.05) -- 0.0.54 kepakan 0,85Hz, serang 1,35Hz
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
							if model:GetAttribute("NewTemplate") then
								hingePart(pivot, wing, CFrame.Angles(0, 0, flap * side))
								continue
							end
							-- 0.0.35: putar pada engsel bahu (x 0,75*ds),
							-- bukan pusat sayap: pusat digeser keluar
							-- sejauh setengah panjang sayap setelah rotasi.
							-- 0.0.35 engsel bahu mesh: hinge
							-- (0,45*side, -0,04, 0,56)*ds, pusat
							-- sayap offset (1,02*side, 0,62, 0,17)*ds.
							wing.CFrame = pivot
								* CFrame.new(0.45 * side * ds, -0.04 * ds, 0.56 * ds)
								* CFrame.Angles(0, 0, flap * side)
								* CFrame.new(1.02 * side * ds, 0.62 * ds, 0.17 * ds)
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
						if model:GetAttribute("NewTemplate") then
							hingePart(pivot, jaw, CFrame.Angles(-biteOpen * 0.55, 0, 0))
						else
							local dsJ = model:GetAttribute("DragonScale") or 1
							-- engsel rahang (0,-0,16,-0,27)*ds
							jaw.CFrame = pivot
								* CFrame.new(0, -0.16 * dsJ, -0.27 * dsJ)
								* CFrame.Angles(-biteOpen * 0.55, 0, 0)
								* CFrame.new(0, -0.14 * dsJ, -0.46 * dsJ)
						end
					end
					-- 0.0.39 ekor satu bagian (template baru):
					-- gelombang yaw+pitch pada engsel pangkalnya.
					local tail = model:FindFirstChild("Tail")
					if tail and model:GetAttribute("NewTemplate") then
						hingePart(
							pivot,
							tail,
							CFrame.Angles(
								math.sin(now * 3.8 - 1.1 + index * 1.4) * 0.22,
								math.sin(now * 3.8 + index * 1.4) * 0.38,
								0
							)
						)
					end
					for i = 1, 3 do
						local seg = tails[i]
						if seg and model:GetAttribute("NewTemplate") then
							hingePart(
								pivot,
								seg,
								CFrame.Angles(
									math.sin(now * 3.8 - i * 1.1 + index * 1.4) * 0.18 * i,
									math.sin(now * 3.8 - i * 1.1 + index * 1.4) * 0.30 * i,
									0
								)
							)
						elseif seg then
							local wave = math.sin(now * 3.8 - i * 1.1 + index * 1.4) * 0.35 * i
							local tb = ({
								{ 0.31, -1.28, 0.76 },
								{ 0.90, -1.50, 0.65 },
								{ 1.21, -1.13, 0.12 },
							})[i]
							seg.CFrame = pivot
								* CFrame.new(
									(tb[1] + wave) * ds2,
									(tb[2] + math.sin(now * 8.0 + index * 1.4 - i * 0.5) * 0.12)
										* ds2,
									tb[3] * ds2
								)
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
		Unlocked = { [2] = false, [3] = false, [4] = false, [5] = false, [6] = false },
		Dragons = {
			{
				Id = newDragonId("starter"),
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
			data.Skills[skill.Id] =
				math.clamp(math.floor(tonumber(raw.Skills[skill.Id]) or 0), 0, skill.MaxLevel)
		end
	end
	if tonumber(raw.RebirthPoints) ~= nil then
		data.RebirthPoints = capped(raw.RebirthPoints, MAX_CURRENCY)
	else
		data.RebirthPoints = Config.TotalRebirthPointsEarned(data.Rebirths)
	end
	-- Invarian: point hanya berasal dari Rebirth, jadi tidak mungkin
	-- melebihi total yang pernah diperoleh dari jumlah Rebirth ini.
	data.RebirthPoints =
		math.min(data.RebirthPoints, Config.TotalRebirthPointsEarned(data.Rebirths))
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
	data.LuckUntil =
		math.min(math.max(0, math.floor(tonumber(raw.LuckUntil) or 0)), os.time() + 30 * 24 * 3600)
	data.World2Unlocked = raw.World2Unlocked == true
	if type(raw.Unlocked) == "table" then
		for mapId = 2, 6 do
			-- Kunci DataStore bisa string setelah JSON.
			if raw.Unlocked[mapId] == true or raw.Unlocked[tostring(mapId)] == true then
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
		local seenIds = {}
		for _, entry in ipairs(raw.Dragons) do
			if type(entry) == "table" and type(entry.Name) == "string" and #dragons < 10000 then
				local rarity = Config.GetRarity(entry.Rarity)
				-- Multiplier DITURUNKAN dari rarity + map, tidak
				-- dipercaya dari data tersimpan (anti data korup/
				-- tamper memberi power raksasa). Data lama tanpa
				-- field map dianggap Map 1 (x1).
				local mapId = math.clamp(math.floor(tonumber(entry.MapId) or 1), 1, 6)
				-- 0.0.50 migrasi ID: data lama diberi ID baru sekali,
				-- lalu ID itu tersimpan dan stabil. ID duplikat/aneh
				-- diganti agar pilihan equip tidak ambigu.
				local dragonId = type(entry.Id) == "string" and entry.Id:sub(1, 96) or ""
				if dragonId == "" or seenIds[dragonId] then
					dragonId = newDragonId("dragon")
				end
				seenIds[dragonId] = true
				local dragon = {
					Id = dragonId,
					Name = entry.Name:sub(1, 64):gsub("[|;]", " "),
					Rarity = rarity.Name,
					PowerMultiplier = rarity.PowerMultiplier,
					MapId = mapId,
					MapPowerMultiplier = Config.GetMap(mapId).PowerMultiplier,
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
						variant.MinPercent,
						variant.MaxPercent
					)
					dragon.OwnerTrial = entry.OwnerTrial == true or nil
				end
				-- 0.0.39 varian emas: flag + GoldPower tersimpan
				-- di-clamp 1,5-1,7 (God tidak pernah gold).
				if rarity.Name ~= "God" and entry.Gold == true then
					dragon.Gold = true
					dragon.GoldPower = Config.ClampGoldPower(entry.GoldPower)
				end
				table.insert(dragons, dragon)
			end
		end
		if #dragons > 0 then
			data.Dragons = dragons
		end
	end
	-- 0.0.50 pilihan equip manual: hanya ID naga yang benar-benar
	-- dimiliki, unik, dan tidak melebihi slot. Kosong/tidak sah =
	-- mode otomatis terkuat (data lama sebelum patch ini).
	if type(raw.EquippedDragonIds) == "table" then
		local owned = {}
		for _, dragon in ipairs(data.Dragons) do
			owned[dragon.Id] = true
		end
		local chosen, seen = {}, {}
		for _, id in ipairs(raw.EquippedDragonIds) do
			if
				type(id) == "string"
				and owned[id]
				and not seen[id]
				and #chosen < equipLimit(data)
			then
				seen[id] = true
				table.insert(chosen, id)
			end
		end
		if #chosen > 0 then
			data.EquippedDragonIds = chosen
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
	return string.format(
		"%d-%d-%d",
		os.time(),
		math.random(1, 1000000000),
		math.random(1, 1000000000)
	)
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
			dataStore:UpdateAsync("player_" .. player.UserId, function(old)
				if
					type(old) == "table"
					and type(old._SessionLock) == "table"
					and old._SessionLock.sessionId == sessionId
				then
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
			warn(
				"[HatchADragon] Gagal melepas session lock "
					.. player.Name
					.. ", lock kedaluwarsa sendiri:",
				err
			)
		end
	end
end

-- Perpanjang lock; hanya bila masih milik sesi ini.
-- Mengembalikan "ok" | "lost" | "error".
local function refreshSessionLock(player, sessionId)
	local outcome = nil
	local ok, err = pcall(function()
		dataStore:UpdateAsync("player_" .. player.UserId, function(old)
			if
				type(old) == "table"
				and type(old._SessionLock) == "table"
				and old._SessionLock.sessionId == sessionId
			then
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
		warn("[HatchADragon] Gagal refresh session lock " .. player.Name .. ":", err)
		return "error"
	end
	return outcome or "error"
end

local function startLockRefreshLoop(player, sessionId)
	task.spawn(function()
		while sessionLock[player] == sessionId and player.Parent and not serverClosing do
			task.wait(SESSION_LOCK_REFRESH)
			if sessionLock[player] ~= sessionId or not player.Parent or serverClosing then
				break
			end
			local result = refreshSessionLock(player, sessionId)
			local retries = 0
			while
				result == "error"
				and retries < 2
				and sessionLock[player] == sessionId
				and player.Parent
				and not serverClosing
			do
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
				warn(
					"[HatchADragon] Session lock "
						.. player.Name
						.. " diambil sesi lain, sesi ini tidak disimpan"
				)
				notify(
					player,
					"Sesi ini diambil alih server lain, "
						.. "progres sesi ini tidak disimpan agar data "
						.. "aman. Keluar lalu masuk lagi ya.",
					Color3.fromRGB(255, 150, 150)
				)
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
			dataStore:UpdateAsync("player_" .. player.UserId, function(old)
				if old ~= nil and type(old) ~= "table" then
					outcome = "corrupt"
					return nil
				end
				local lock = old and old._SessionLock
				if lockIsActive(lock, os.time()) and lock.sessionId ~= sessionId then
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
			warn("[HatchADragon] Data korup untuk " .. player.Name .. ", save lama tidak ditimpa")
			return starterData(), "failed"
		end
		if ok and outcome == "locked" then
			lockedRetries += 1
			-- Tunggu sebentar: kasus umum adalah server lama
			-- belum selesai release saat pemain rejoin/teleport.
			-- Bila tetap terkunci, masuk mode sesi tidak disimpan.
			if lockedRetries > 4 or not player.Parent or serverClosing then
				loadFailed[player] = true
				warn(
					"[HatchADragon] Data "
						.. player.Name
						.. " terkunci sesi lain, sesi ini TIDAK disimpan"
				)
				return starterData(), "locked"
			end
			task.wait(3)
		else
			-- Error DataStore: retry 3x total seperti 0.0.15 agar
			-- kegagalan sesaat tidak membuat pemain mulai dari
			-- nol lalu autosave menimpa save aslinya.
			errorRetries += 1
			if errorRetries >= 3 or not player.Parent or serverClosing then
				loadFailed[player] = true
				warn(
					"[HatchADragon] Gagal memuat data "
						.. player.Name
						.. " setelah 3x coba, sesi ini TIDAK disimpan:",
					err
				)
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
	if not data or not dataStore or loadFailed[player] or not sessionId then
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
		if not data or loadFailed[player] or sessionLock[player] ~= sessionId then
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
				dataStore:UpdateAsync("player_" .. player.UserId, function(old)
					if old == nil then
						-- Record belum ada: tidak ada lock
						-- sesi lain, tulis + klaim lock.
						outcome = "saved"
						local copy = shallowCopy(payload)
						copy._SessionLock = makeLock(sessionId, os.time())
						return copy
					end
					if
						type(old) == "table"
						and type(old._SessionLock) == "table"
						and old._SessionLock.sessionId == sessionId
					then
						-- Lock masih milik kita (termasuk
						-- baru kedaluwarsa tapi belum
						-- diambil sesi lain): simpan +
						-- perpanjang lock sekaligus.
						outcome = "saved"
						local copy = shallowCopy(payload)
						copy._SessionLock = makeLock(sessionId, os.time())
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
				warn(
					"[HatchADragon] Session lock "
						.. player.Name
						.. " hilang/diambil sesi lain, save dibatalkan "
						.. "dan sesi ini tidak disimpan lagi"
				)
				if player.Parent then
					notify(
						player,
						"Sesi ini diambil alih server "
							.. "lain, progres sesi ini tidak disimpan "
							.. "agar data aman. Keluar lalu masuk lagi ya.",
						Color3.fromRGB(255, 150, 150)
					)
				end
			end
			break
		end
		if not saved then
			warn(
				"[HatchADragon] Gagal menyimpan data " .. player.Name .. " setelah 3x coba:",
				lastErr
			)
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

-- 0.0.39 hatch 1-3 telur sekaligus (pilihan jumlah; 5/10/Max
-- terkunci update berikutnya). Telur gold: 8x harga normal,
-- naga sama world sama varian emas power 1,5-1,7x, TANPA Luck
-- tambahan. Server memvalidasi jumlah + saldo total sebelum
-- memotong Gold sekali untuk semua telur.
local function hatchEgg(player, mapId, isGold, quiet, freeDebug, count)
	local data = playerData[player]
	if not data then
		return false
	end
	if mapId == nil then
		mapId = currentMap(player).Id
	end
	-- Tolak tipe/range palsu dari client (string, NaN, 0, 999, tabel):
	-- GetMap() yang fallback ke Map 1 tidak boleh menyamarkan input.
	if
		type(mapId) ~= "number"
		or mapId ~= mapId
		or mapId ~= math.floor(mapId)
		or mapId < 1
		or mapId > 6
	then
		return false
	end
	isGold = isGold == true
	if freeDebug then
		count = 1
	elseif count == nil then
		count = 1
	elseif not Config.IsHatchCountAllowed(count) then
		notify(
			player,
			"Jumlah hatch saat ini 1-"
				.. Config.MaxHatchCountNow
				.. " telur. Pilihan 5/10/Max dibuka update berikutnya "
				.. "(equipment/skill/buff).",
			Color3.fromRGB(255, 200, 140)
		)
		return false
	end
	local map = Config.GetMap(mapId)
	if not mapUnlocked(data, mapId) then
		notify(
			player,
			"Telur Map " .. mapId .. " terkunci. Buka map-nya dulu ya!",
			Color3.fromRGB(255, 150, 150)
		)
		return false
	end
	-- freeDebug hanya dari menu debug pemilik (server-validated).
	local unitCost = isGold and Config.GoldEggCostForMap(map) or Config.HatchCostForMap(map)
	local hatchCost = freeDebug and 0 or unitCost * count
	if data.Gold < hatchCost then
		notify(
			player,
			"Gold kurang! "
				.. count
				.. " telur"
				.. (isGold and " GOLD" or "")
				.. " di "
				.. map.Name
				.. " seharga "
				.. hatchCost
				.. " Gold ("
				.. unitCost
				.. "/telur). Lawan minion di AREA "
				.. "FARMING dulu.",
			Color3.fromRGB(255, 120, 120)
		)
		return false
	end

	data.Gold -= hatchCost
	local potionLuck = (data.LuckUntil or 0) > os.time() and 2 or 1
	-- Attribute luck dibatasi: nilai aneh/NaN tidak boleh mengacaukan roll.
	local attrLuck = tonumber(player:GetAttribute("LuckMultiplier")) or 1
	if attrLuck ~= attrLuck then
		attrLuck = 1
	end
	attrLuck = math.clamp(attrLuck, 1, 10)
	-- 0.0.39: telur gold tidak lagi memberi Luck x3; peluang rarity
	-- persis sama dengan telur normal world yang sama.
	local luck = attrLuck * potionLuck * (1 + skillBonus(data, "Keberuntungan"))
	local results = {}
	local gemBonusTotal = 0
	for _ = 1, count do
		local rarity = Config.RollRarity(randomObject, luck)
		local dragonName = rarity.Dragons[randomObject:NextInteger(1, #rarity.Dragons)]
		local dragon = {
			Id = newDragonId("dragon"),
			Name = dragonName,
			Rarity = rarity.Name,
			PowerMultiplier = rarity.PowerMultiplier,
			MapId = map.Id,
			MapPowerMultiplier = map.PowerMultiplier,
		}
		if isGold then
			dragon.Gold = true
			dragon.GoldPower = Config.RollGoldPower(randomObject)
		end
		table.insert(data.Dragons, dragon)
		-- Bonus Gems untuk rarity tinggi.
		local gemBonus = 0
		if rarity.Name == "Legendary" then
			gemBonus = 5
		elseif rarity.Name == "Mythical" then
			gemBonus = 25
		elseif rarity.Name == "Secret" then
			gemBonus = 100
		end
		gemBonusTotal += gemBonus
		table.insert(results, { Dragon = dragon, Rarity = rarity, GemBonus = gemBonus })
	end
	data.Gems = math.min(MAX_CURRENCY, data.Gems + gemBonusTotal)
	for _, result in ipairs(results) do
		result.Power = dragonPower(result.Dragon, data)
	end

	syncStats(player)
	requestSave(player)
	if quiet then
		rebuildFollowers(player)
		return true
	end
	-- Animasi telur retak di klien (HudClient) mulai bersamaan
	-- sinematik telur di dunia.
	notify(player, "", nil, "hatchAnim", count, isGold and "Gold" or map.Name, nil, isGold)
	-- Hatch sinematik: telur (1-3 berjajar) muncul di depan pemain,
	-- bergoyang makin cepat, retak bercahaya, meledak, lalu reveal.
	task.spawn(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local eggs = {}
			for index, result in ipairs(results) do
				local spread = (index - (count + 1) / 2) * 2.6
				local eggPos = root.Position
					+ root.CFrame.LookVector * 4
					+ root.CFrame.RightVector * spread
					+ Vector3.new(0, 2.2, 0)
				local egg = Instance.new("Part")
				egg.Name = "HatchingEgg"
				egg.Shape = Enum.PartType.Ball
				egg.Size = Vector3.new(1.9, 2.7, 1.9)
				egg.Color = isGold and Config.GoldColor or result.Rarity.Color
				egg.Material = isGold and Enum.Material.Neon or Enum.Material.SmoothPlastic
				egg.Anchored = true
				egg.CanCollide = false
				egg.CanQuery = false
				egg.CFrame = CFrame.new(eggPos)
				egg.Parent = Workspace
				-- Bintik telur gaya Pet Simulator mengikuti goyangan.
				local decor = {}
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
					table.insert(decor, { spot, spec[2] })
				end
				if isGold then
					-- Mahkota kecil telur gold.
					local crown = Instance.new("Part")
					crown.Name = "HatchingEggCrown"
					crown.Shape = Enum.PartType.Wedge
					crown.Size = Vector3.new(0.9, 0.7, 0.9)
					crown.Color = Config.GoldWingColor
					crown.Material = Enum.Material.Neon
					crown.Anchored = true
					crown.CanCollide = false
					crown.CanQuery = false
					crown.Parent = Workspace
					table.insert(decor, { crown, Vector3.new(0, 1.55, 0) })
				end
				local light = Instance.new("PointLight")
				light.Color = egg.Color
				light.Range = 16
				light.Brightness = 1.2
				light.Parent = egg
				table.insert(eggs, {
					Egg = egg,
					Pos = eggPos,
					Decor = decor,
					Light = light,
					Rarity = result.Rarity,
				})
			end
			for step = 1, 14 do
				for _, entry in ipairs(eggs) do
					if entry.Egg.Parent then
						local wobble = math.sin(step * 1.7) * 0.06 * step
						entry.Egg.CFrame = CFrame.new(
							entry.Pos + Vector3.new(0, math.abs(math.sin(step)) * 0.18, 0)
						) * CFrame.Angles(0, step * 0.22, wobble)
						for _, decor in ipairs(entry.Decor) do
							decor[1].CFrame = entry.Egg.CFrame * CFrame.new(decor[2])
						end
						entry.Light.Brightness = 1.2 + step * 0.35
					end
				end
				if step == 6 or step == 9 or step == 12 then
					-- 0.0.53 retakan cahaya bertahap makin banyak.
					playSoundAt(eggs[1].Pos, "breakSound", 0.35)
					for _, entry in ipairs(eggs) do
						for crack = 1, step - 5 do
							local line = Instance.new("Part")
							line.Name = "EggCrack"
							line.Size = Vector3.new(0.16, 1.7, 0.16)
							line.Color = Color3.fromRGB(255, 250, 220)
							line.Material = Enum.Material.Neon
							line.Anchored = true
							line.CanCollide = false
							line.CanQuery = false
							line.CFrame = CFrame.new(entry.Pos)
								* CFrame.Angles(0, crack * 2.1, 0.5)
								* CFrame.new(0, 0, -0.82)
							line.Parent = Workspace
							task.delay(0.9, function()
								line:Destroy()
							end)
						end
					end
				end
				task.wait(0.075)
			end
			-- 0.0.53 energi berkumpul: cincin menyusut ke telur.
			for _, entry in ipairs(eggs) do
				local ring = Instance.new("Part")
				ring.Name = "HatchEnergyRing"
				ring.Shape = Enum.PartType.Cylinder
				ring.Material = Enum.Material.Neon
				ring.Color = entry.Rarity.Color
				ring.Transparency = 0.35
				ring.Anchored = true
				ring.CanCollide = false
				ring.CanQuery = false
				ring.CanTouch = false
				ring.Parent = Workspace
				for ringStep = 1, 5 do
					local scale = 9 - ringStep * 1.4
					ring.Size = Vector3.new(0.25, scale, scale)
					ring.CFrame = CFrame.new(entry.Pos) * CFrame.Angles(0, 0, math.rad(90))
					task.wait(0.05)
				end
				ring:Destroy()
			end
			for _, entry in ipairs(eggs) do
				particleBurst(entry.Pos, entry.Rarity.Color, 12, 13)
				-- Cangkang terbelah dua terbang ke samping.
				for _, dir in ipairs({ -1, 1 }) do
					local shell = Instance.new("Part")
					shell.Name = "EggShellHalf"
					shell.Shape = Enum.PartType.Ball
					shell.Size = Vector3.new(0.95, 2.2, 1.7)
					shell.Color = entry.Egg.Color
					shell.Material = Enum.Material.SmoothPlastic
					shell.Anchored = true
					shell.CanCollide = false
					shell.CanQuery = false
					shell.CanTouch = false
					shell.Parent = Workspace
					task.spawn(function()
						for shellStep = 1, 8 do
							if not shell.Parent then
								break
							end
							local t = shellStep / 8
							shell.CFrame = CFrame.new(
								entry.Pos + Vector3.new(dir * t * 2.6, 0.6 - t * t * 1.8, 0)
							) * CFrame.Angles(0, 0, dir * t * 2.2)
							shell.Transparency = t * 0.9
							task.wait(0.05)
						end
						shell:Destroy()
					end)
				end
				particleBurst(entry.Pos, Color3.fromRGB(255, 240, 190), 8, 9)
				entry.Egg:Destroy()
				for _, decor in ipairs(entry.Decor) do
					decor[1]:Destroy()
				end
			end
			if eggs[1] then
				playSoundAt(eggs[1].Pos, "hatch", 0.8)
			end
		end
		rebuildFollowers(player)
		local names = {}
		for _, result in ipairs(results) do
			table.insert(
				names,
				result.Dragon.Name
					.. (result.Dragon.Gold and " ★GOLD" or "")
					.. " ("
					.. result.Rarity.Name
					.. ")"
			)
		end
		local message = "Kamu menetaskan "
			.. table.concat(names, ", ")
			.. " dari "
			.. map.Name
			.. "!"
		if gemBonusTotal > 0 then
			message ..= " +" .. gemBonusTotal .. " Gems!"
		end
		notify(player, message, isGold and Config.GoldColor or results[1].Rarity.Color)
		-- Reveal satu-satu; HudClient mengantrekan tampilannya.
		for _, result in ipairs(results) do
			notify(
				player,
				"",
				result.Rarity.Color,
				"hatch",
				result.Dragon.Name .. (result.Dragon.Gold and " ★GOLD" or ""),
				result.Rarity.Name,
				result.Power,
				result.Dragon.Gold == true
			)
			task.wait(0.9)
		end
	end)
	return true
end

-- 0.0.39 MESIN NAGA GOLD (World 4): masukkan naga biasa identik
-- (map + rarity sama, bukan gold/God). 10 naga = sukses 100%;
-- kurang dari 10 boleh dengan peluang n/10 (5 = 50%). Naga yang
-- dimasukkan terkonsumsi baik berhasil maupun gagal. Seluruh
-- cek + konsumsi + pemberian naga gold berjalan tanpa yield
-- (atomik) dengan guard reentry + rate limit di pemanggil,
-- jadi klik/remote ganda tidak bisa menduplikasi naga.
local goldMachineBusy = {}
local GOLD_MACHINE_PART_NAMES = {
	"GoldDragonMachine",
	"GoldMachine",
	"World4GoldMachine",
	"GoldMachinePad",
	"GoldDragonMachinePad",
}
local function goldMachinePart()
	for _, name in ipairs(GOLD_MACHINE_PART_NAMES) do
		local part = Workspace:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function useGoldMachine(player, mapId, rarityName, count)
	local data = playerData[player]
	if not data or goldMachineBusy[player] then
		return false
	end
	if not mapUnlocked(data, Config.GoldMachineMapId) then
		notify(
			player,
			"Mesin Gold ada di World 4 ("
				.. Config.GetMap(Config.GoldMachineMapId).Name
				.. "). Buka map-nya dulu ya!",
			Color3.fromRGB(255, 200, 140)
		)
		return false
	end
	-- Lokasi divalidasi server: dekat mesin fisik bila ada,
	-- selain itu harus benar-benar berada di World 4.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local machine = goldMachinePart()
	if
		not root
		or (machine and (root.Position - machine.Position).Magnitude > 24)
		or (not machine and currentMap(player).Id ~= Config.GoldMachineMapId)
	then
		notify(
			player,
			"Mesin Gold ada di World 4 ("
				.. Config.GetMap(Config.GoldMachineMapId).Name
				.. "). Datangi mesinnya dulu ya!",
			Color3.fromRGB(255, 200, 140)
		)
		return false
	end
	-- Grup tidak disebut: pakai grup identik terbesar.
	if mapId == nil or rarityName == nil then
		local groups, best = {}, nil
		for _, dragon in ipairs(data.Dragons) do
			if dragon.Gold ~= true and dragon.Rarity ~= "God" then
				local key = (dragon.MapId or 1) .. "|" .. dragon.Rarity
				groups[key] = (groups[key] or 0) + 1
				if not best or groups[key] > best.Count then
					best = {
						MapId = dragon.MapId or 1,
						Rarity = dragon.Rarity,
						Count = groups[key],
					}
				end
			end
		end
		if not best then
			notify(player, "Tidak ada naga biasa untuk mesin Gold.", Color3.fromRGB(255, 200, 140))
			return false
		end
		mapId, rarityName = best.MapId, best.Rarity
	end
	if
		type(mapId) ~= "number"
		or mapId ~= mapId
		or mapId ~= math.floor(mapId)
		or mapId < 1
		or mapId > 6
		or type(rarityName) ~= "string"
		or rarityName == "God"
		or Config.GetRarity(rarityName).Name ~= rarityName
	then
		return false
	end
	-- Jumlah tidak disebut = jalur aman 10 (100%); jumlah lebih
	-- sedikit harus eksplisit dari UI setelah peluang ditampilkan.
	if count == nil then
		count = Config.GoldMachineDragonCost
	end
	if
		type(count) ~= "number"
		or count ~= count
		or count ~= math.floor(count)
		or count < 1
		or count > Config.GoldMachineDragonCost
	then
		return false
	end
	local indices, sampleName = {}, nil
	for index, dragon in ipairs(data.Dragons) do
		if dragon.Gold ~= true and dragon.Rarity == rarityName and (dragon.MapId or 1) == mapId then
			table.insert(indices, index)
			sampleName = sampleName or dragon.Name
		end
	end
	if #indices < count then
		notify(
			player,
			"Mesin Gold butuh "
				.. count
				.. " naga "
				.. rarityName
				.. " Map "
				.. mapId
				.. " yang sama; "
				.. "kamu punya "
				.. #indices
				.. ".",
			Color3.fromRGB(255, 200, 140)
		)
		return false
	end
	local chance = Config.GoldMachineSuccessChance(count)
	-- === atomik: tanpa yield dari sini sampai mutasi selesai ===
	goldMachineBusy[player] = true
	for i = count, 1, -1 do
		table.remove(data.Dragons, indices[i])
	end
	local success = count >= Config.GoldMachineDragonCost or randomObject:NextNumber(0, 1) < chance
	local newDragon = nil
	if success then
		local rarity = Config.GetRarity(rarityName)
		newDragon = {
			Id = newDragonId("gold"),
			Name = sampleName,
			Rarity = rarityName,
			PowerMultiplier = rarity.PowerMultiplier,
			MapId = mapId,
			MapPowerMultiplier = Config.GetMap(mapId).PowerMultiplier,
			Gold = true,
			GoldPower = Config.RollGoldPower(randomObject),
		}
		table.insert(data.Dragons, newDragon)
	end
	goldMachineBusy[player] = nil
	-- === akhir bagian atomik ===
	syncStats(player)
	rebuildFollowers(player)
	requestSave(player)
	if success then
		notify(
			player,
			"Mesin Gold berhasil ("
				.. count
				.. " naga, "
				.. math.floor(chance * 100 + 0.5)
				.. "%)! "
				.. newDragon.Name
				.. " ★GOLD ("
				.. rarityName
				.. ", Map "
				.. mapId
				.. ") power +"
				.. dragonPower(newDragon, data)
				.. "!",
			Config.GoldColor,
			"hatch",
			newDragon.Name .. " ★GOLD",
			rarityName,
			dragonPower(newDragon, data),
			true
		)
	else
		notify(
			player,
			"Mesin Gold gagal (peluang "
				.. math.floor(chance * 100 + 0.5)
				.. "% dari "
				.. count
				.. " naga). Naga yang dimasukkan terkonsumsi. "
				.. "10 naga identik = pasti berhasil!",
			Color3.fromRGB(255, 170, 150)
		)
	end
	return success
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
			return DataStoreService:GetDataStore("HatchADragonSimulator_GodExclusive_v1")
		end)
		if not ok then
			warn("[HatchADragon] DataStore God Exclusive tidak tersedia:", result)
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
			record.Owners = type(record.Owners) == "table" and record.Owners or {}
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

-- options.OwnerTrial hanya boleh diisi pemanggil internal yang
-- sudah memvalidasi pemilik (menu debug). Jalur topup/event nanti
-- tetap tunduk GodTier.Enabled; player lain tidak bisa memicu ini.
local function grantGodDragon(player, variantName, options)
	options = type(options) == "table" and options or {}
	local ownerTrial = options.OwnerTrial == true and player.UserId == OWNER_USER_ID
	if not Config.GodTier.Enabled and not ownerTrial then
		return false, "God Tier terkunci sampai setelah Update " .. Config.GodTier.UnlockAfterUpdate
	end
	local data = playerData[player]
	local variant = Config.GodTier.Variants[variantName]
	if not data or not variant then
		return false, "Data pemain atau varian God tidak valid"
	end
	if variantName == "Exclusive" and not ownerTrial then
		local maxOwners = variant.MaxOwners or 100
		if not claimGodExclusiveSlot(player, maxOwners) then
			notify(
				player,
				"God Dragon Exclusive sudah habis (maks. " .. maxOwners .. " pemain).",
				Color3.fromRGB(255, 120, 120)
			)
			return false, "Cap God Exclusive penuh / DataStore tidak tersedia"
		end
	end
	-- Persen di-roll sekali saat diperoleh, lalu tersimpan di data naga.
	local percent = math.floor(randomObject:NextNumber(variant.MinPercent, variant.MaxPercent) * 10)
		/ 10
	local mapId = ownerTrial and 6 or currentMap(player).Id
	local dragon = {
		Id = newDragonId("god"),
		Name = Config.GodTier.DragonName,
		Rarity = "God",
		PowerMultiplier = 0, -- power God dinamis dari GodPercent
		MapId = mapId,
		MapPowerMultiplier = 1, -- power God tidak dikali multiplier map
		GodVariant = variantName,
		GodPercent = percent,
		OwnerTrial = ownerTrial or nil,
	}
	table.insert(data.Dragons, dragon)
	syncStats(player)
	rebuildFollowers(player)
	if not options.Quiet then
		notify(
			player,
			"Kamu memperoleh "
				.. dragon.Name
				.. " (God "
				.. variantName
				.. ", "
				.. percent
				.. "% dari naga terkuatmu)! Power +"
				.. dragonPower(dragon, data),
			Config.GodTier.Color
		)
	end
	saveData(player)
	return true, dragon
end

-- 0.0.50 pemilik mencoba masing-masing satu God Normal/Limited/
-- Exclusive (Map 6). Idempoten: varian yang sudah dimiliki tidak
-- digandakan, persen lama tidak di-roll ulang.
-- 0.0.51: juga dipanggil otomatis saat pemilik join (pemilik
-- melaporkan belum mendapat God-nya), tanpa bergantung tombol Debug.
local function grantOwnerTrialGods(player, automatic)
	if player.UserId ~= OWNER_USER_ID then
		return
	end
	local data = playerData[player]
	if not data then
		return
	end
	local granted = {}
	for _, variantName in ipairs({ "Normal", "Limited", "Exclusive" }) do
		local owned = false
		for _, dragon in ipairs(data.Dragons) do
			if dragon.Rarity == "God" and dragon.GodVariant == variantName then
				owned = true
				break
			end
		end
		if not owned then
			local ok = grantGodDragon(
				player,
				variantName,
				{ OwnerTrial = true, Quiet = automatic == true }
			)
			if ok then
				table.insert(granted, variantName)
			end
		end
	end
	if #granted > 0 then
		notify(
			player,
			(
				automatic and "God uji pemilik ditambahkan otomatis: "
				or "[Debug] God uji ditambahkan: "
			)
				.. table.concat(granted, ", ")
				.. ". Atur pasang/lepas di menu Naga.",
			Color3.fromRGB(255, 230, 140)
		)
	elseif not automatic then
		notify(
			player,
			"[Debug] God Normal, Limited, dan Exclusive sudah kamu miliki masing-masing satu.",
			Color3.fromRGB(255, 230, 140)
		)
	end
	return #granted
end

local function doRebirth(player)
	local data = playerData[player]
	if not data then
		return
	end
	local rebirthCost = Config.RebirthCostForCount(data.Rebirths)
	if data.Gold < rebirthCost then
		notify(
			player,
			"Rebirth butuh " .. rebirthCost .. " Gold. Gold kamu: " .. data.Gold,
			Color3.fromRGB(255, 120, 120)
		)
		return
	end
	data.Gold = 0
	data.Rebirths += 1
	local points = Config.RebirthPointsForCount(data.Rebirths)
	data.RebirthPoints = (data.RebirthPoints or 0) + points
	syncStats(player)
	notify(
		player,
		"Rebirth berhasil! +"
			.. points
			.. " Rebirth Point (total "
			.. data.RebirthPoints
			.. "). Buka Skill Tree (tombol Skill) untuk upgrade!"
			.. " Naga kamu tetap aman.",
		Color3.fromRGB(120, 255, 190)
	)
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
		notify(
			player,
			skill.Name .. " sudah level maksimal (" .. skill.MaxLevel .. ").",
			Color3.fromRGB(255, 200, 140)
		)
		return
	end
	if (data.RebirthPoints or 0) < cost then
		notify(
			player,
			"Rebirth Point kurang! "
				.. skill.Name
				.. " level "
				.. (level + 1)
				.. " butuh "
				.. cost
				.. " Point. Rebirth untuk mendapat Point.",
			Color3.fromRGB(255, 150, 150)
		)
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
	notify(
		player,
		skill.Name
			.. " naik ke level "
			.. (level + 1)
			.. "/"
			.. skill.MaxLevel
			.. "! Sisa Point: "
			.. data.RebirthPoints,
		Color3.fromRGB(170, 255, 200)
	)
	saveData(player)
end

local function teleportPlayer(player, destinationPart)
	clearRide(player, false) -- turun sebelum teleport antar map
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
				player:RequestStreamAroundAsync(destinationPart.Position, 4)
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
			warn(
				"[Hatch] RequestStreamAroundAsync timeout/gagal untuk",
				player.Name,
				"- teleport tetap dilanjutkan"
			)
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
	if gateBusy[player] then
		return
	end
	gateBusy[player] = true
	task.spawn(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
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
				if not root.Parent then
					break
				end
				local scale = 2 + step * 1.6
				ring.Size = Vector3.new(0.4, scale, scale)
				ring.CFrame = CFrame.new(root.Position + Vector3.new(0, 0.4, 0))
					* CFrame.Angles(0, 0, math.rad(90))
				ring.Transparency = step / 8
				task.wait(0.09)
			end
			ring:Destroy()
		end
		notify(player, "", Color3.fromRGB(150, 220, 255), "portal")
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
	local destination =
		Workspace:FindFirstChild(mapId == 2 and "World2Spawn" or ("World" .. mapId .. "Spawn"))
	if not destination then
		warn("[HatchADragon] Spawn Map " .. mapId .. " tidak ditemukan")
		notify(
			player,
			"Gerbang sedang bermasalah, coba lagi nanti ya.",
			Color3.fromRGB(255, 150, 150)
		)
		return
	end
	if gateBusy[player] then
		return
	end
	if mapUnlocked(data, mapId) then
		smoothGateTeleport(
			player,
			destination,
			"Selamat datang di Map " .. mapId .. ": " .. map.Name .. "!"
		)
		return
	end
	if not mapUnlocked(data, mapId - 1) then
		notify(player, "Buka Map " .. (mapId - 1) .. " dulu ya!", Color3.fromRGB(255, 150, 150))
		return
	end
	local unlockCost = Config.UnlockCostForMap(map)
	if data.Gold < unlockCost then
		notify(
			player,
			"Gerbang "
				.. map.Name
				.. " terkunci. Butuh "
				.. unlockCost
				.. " Gold. Gold kamu: "
				.. data.Gold,
			Color3.fromRGB(255, 120, 120)
		)
		return
	end
	data.Gold -= unlockCost
	data.Unlocked[mapId] = true
	data.World2Unlocked = data.Unlocked[2] == true
	syncStats(player)
	saveData(player)
	smoothGateTeleport(player, destination, map.Name .. " terbuka! Selamat datang!")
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
-- 0.0.39: (mapId, isGold, count); klien lama yang hanya mengirim
-- mapId tetap bekerja (telur normal x1). Semua divalidasi server.
-- 0.0.51: hatch hanya dari telur fisik di map (menu Telur kanan
-- dihapus). Server memvalidasi pemain dekat stand telur map itu
-- (stand map sendiri atau World Home), anti hatch jarak jauh.
local function nearEggStand(player, mapId, isGold)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local names = {}
	if isGold then
		table.insert(names, "GoldEggStand" .. mapId)
		table.insert(names, "HomeGoldEggStand" .. mapId)
	else
		if mapId == 1 then
			table.insert(names, "EggStand")
		else
			table.insert(names, "World" .. mapId .. "EggStand")
		end
		table.insert(names, "HomeEggStand" .. mapId)
	end
	for _, name in ipairs(names) do
		local part = Workspace:FindFirstChild(name)
		if part and part:IsA("BasePart") and (root.Position - part.Position).Magnitude <= 26 then
			return true
		end
	end
	return false
end

hatchRemote.OnServerEvent:Connect(function(player, mapId, isGold, count)
	if
		type(mapId) ~= "number"
		or mapId ~= mapId
		or mapId ~= math.floor(mapId)
		or mapId < 1
		or mapId > 6
	then
		return
	end
	if isGold ~= nil and type(isGold) ~= "boolean" then
		return
	end
	if count ~= nil and not Config.IsHatchCountAllowed(count) then
		notify(
			player,
			"Jumlah hatch saat ini 1-"
				.. Config.MaxHatchCountNow
				.. " telur. Pilihan 5/10/Max dibuka update berikutnya "
				.. "(equipment/skill/buff).",
			Color3.fromRGB(255, 200, 140)
		)
		return
	end
	if not nearEggStand(player, mapId, isGold == true) then
		notify(
			player,
			"Dekati telur naga di map lalu ketuk telurnya untuk memilih hatch.",
			Color3.fromRGB(255, 200, 140)
		)
		return
	end
	if not debounced(player, 0.5, "hatch") then
		hatchEgg(player, mapId, isGold == true, false, false, count or 1)
	end
end)

-- 0.0.39 mesin gold: (mapId?, rarityName?, count?) - kosong =
-- grup identik terbesar, 10 naga (100%). Rate limit 1,5 dtk.
goldMachineRemote.OnServerEvent:Connect(function(player, mapId, rarityName, count)
	if
		mapId ~= nil
		and (
			type(mapId) ~= "number"
			or mapId ~= mapId
			or mapId ~= math.floor(mapId)
			or mapId < 1
			or mapId > 6
		)
	then
		return
	end
	if rarityName ~= nil and type(rarityName) ~= "string" then
		return
	end
	if
		count ~= nil
		and (
			type(count) ~= "number"
			or count ~= count
			or count ~= math.floor(count)
			or count < 1
			or count > Config.GoldMachineDragonCost
		)
	then
		return
	end
	if not debounced(player, 1.5, "goldMachine") then
		useGoldMachine(player, mapId, rarityName, count)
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

-- 0.0.50 koleksi lengkap untuk menu Naga. Server mengirim semua
-- naga yang dimiliki (bukan hanya 12 terkuat) agar pemain bebas
-- memilih naga mana pun untuk bertarung, termasuk God miliknya.
dragonCollectionRemote.OnServerInvoke = function(player)
	local data = playerData[player]
	if not data then
		return {
			Dragons = {},
			EquippedCount = 0,
			EquipLimit = Config.MaxEquippedDragons,
			Manual = false,
		}
	end
	local equipped, entries = equippedEntries(data)
	local equippedSet = {}
	for _, entry in ipairs(equipped) do
		equippedSet[entry.Dragon.Id] = true
	end
	local dragons = {}
	for _, entry in ipairs(entries) do
		local dragon = entry.Dragon
		table.insert(dragons, {
			Id = dragon.Id,
			Name = dragon.Name,
			Rarity = dragon.Rarity,
			GodVariant = dragon.GodVariant,
			MapId = dragon.MapId or 1,
			Power = math.floor(entry.Power),
			Equipped = equippedSet[dragon.Id] == true,
			Gold = dragon.Gold == true,
		})
	end
	return {
		Dragons = dragons,
		EquippedCount = #equipped,
		EquipLimit = equipLimit(data),
		Manual = type(data.EquippedDragonIds) == "table",
	}
end

-- Ketuk naga di menu Naga = pasang/lepas. Aksi khusus "AUTO"
-- mengembalikan mode terkuat otomatis. Server memvalidasi
-- kepemilikan ID, batas slot, dan minimal satu naga terpasang;
-- pilihan tersimpan di data pemain.
dragonEquipRemote.OnServerEvent:Connect(function(player, dragonId)
	if type(dragonId) ~= "string" or #dragonId == 0 or #dragonId > 128 then
		return
	end
	if debounced(player, 0.35, "dragonEquip") then
		return
	end
	local data = playerData[player]
	if not data then
		return
	end
	if dragonId == "AUTO" then
		data.EquippedDragonIds = nil
		syncStats(player)
		rebuildFollowers(player)
		requestSave(player)
		notify(player, "Mode otomatis: naga terkuat terpasang.", Color3.fromRGB(170, 255, 210))
		return
	end
	local ownedDragon = nil
	for _, dragon in ipairs(data.Dragons) do
		if dragon.Id == dragonId then
			ownedDragon = dragon
			break
		end
	end
	if not ownedDragon then
		return
	end
	-- Materialisasi pilihan otomatis saat ini sebelum diubah, agar
	-- melepas/memasang satu naga tidak mengacak slot lainnya.
	if type(data.EquippedDragonIds) ~= "table" then
		local autoEquipped = equippedEntries(data)
		data.EquippedDragonIds = {}
		for _, entry in ipairs(autoEquipped) do
			table.insert(data.EquippedDragonIds, entry.Dragon.Id)
		end
	end
	local chosen = data.EquippedDragonIds
	local foundAt = nil
	for index, id in ipairs(chosen) do
		if id == dragonId then
			foundAt = index
			break
		end
	end
	if foundAt then
		if #chosen <= 1 then
			notify(
				player,
				"Minimal satu naga harus terpasang untuk bertarung.",
				Color3.fromRGB(255, 220, 150)
			)
			return
		end
		table.remove(chosen, foundAt)
		notify(
			player,
			ownedDragon.Name .. " dilepas dari slot bertarung.",
			Color3.fromRGB(210, 225, 255)
		)
	else
		if #chosen >= equipLimit(data) then
			notify(
				player,
				"Slot bertarung penuh (" .. equipLimit(data) .. "). Lepas satu naga dulu.",
				Color3.fromRGB(255, 220, 150)
			)
			return
		end
		table.insert(chosen, dragonId)
		notify(
			player,
			ownedDragon.Name .. " terpasang untuk bertarung.",
			Color3.fromRGB(170, 255, 210)
		)
	end
	syncStats(player)
	rebuildFollowers(player)
	requestSave(player)
end)

rideRemote.OnServerEvent:Connect(function(player, action, direction)
	if action == "Move" then
		local state = rideState[player]
		if state and typeof(direction) == "Vector3" then
			local flat = Vector3.new(direction.X, 0, direction.Z)
			if flat.Magnitude > 1 then
				flat = flat.Unit
			end
			state.InputDirection = flat
			state.InputAt = os.clock()
		end
		return
	end
	-- 0.0.54 hanya aksi Toggle eksplisit yang naik/turun;
	-- paket lain tidak boleh memicu auto-dismount.
	if action ~= nil and action ~= "Toggle" then
		return
	end
	if debounced(player, 0.9, "rideGodExclusive") then
		return
	end
	toggleRideGodExclusive(player)
end)

-- 0.0.27 menu debug KHUSUS pemilik: userId dicek di server, aksi
-- whitelist, debounce; pemain lain tidak bisa akses apa pun.
local DEBUG_ACTIONS = {
	AddGold = true,
	InstantHatch = true,
	ResetData = true,
	UnlockAll = true, -- 0.0.32 buka semua map/gerbang (pemilik)
	GrantOwnerTrialGods = true, -- 0.0.50 God N/L/E uji pemilik
	TeleportMap1 = true,
	TeleportMap2 = true,
	TeleportMap3 = true,
	TeleportMap4 = true,
	TeleportMap5 = true,
	TeleportMap6 = true,
}
ownerDebugRemote.OnServerEvent:Connect(function(player, action)
	if player.UserId ~= OWNER_USER_ID then
		-- 0.0.28: rate-limit log percobaan debug agar spam remote
		-- pemain lain tidak membanjiri log server.
		if not debounced(player, 10, "debugDenied") then
			logError("debug-ditolak", player.Name .. " (" .. player.UserId .. ")")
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
		notify(player, "[Debug] +50.000 Gold", Color3.fromRGB(255, 230, 140))
	elseif action == "InstantHatch" then
		local map = currentMap(player)
		hatchEgg(player, map and map.Id or 1, false, true, true)
		notify(player, "[Debug] Hatch instan selesai", Color3.fromRGB(255, 230, 140))
	elseif action == "GrantOwnerTrialGods" then
		grantOwnerTrialGods(player)
	elseif action == "UnlockAll" then
		for mapId = 2, 6 do
			data.Unlocked[mapId] = true
		end
		data.World2Unlocked = true
		syncStats(player)
		saveData(player)
		notify(player, "[Debug] Semua map/gerbang terbuka!", Color3.fromRGB(150, 255, 200))
	elseif action:sub(1, 11) == "TeleportMap" then
		local mapId = tonumber(action:sub(12)) or 1
		if mapId > 1 and not mapUnlocked(data, mapId) then
			notify(
				player,
				"[Debug] Map " .. mapId .. " belum terbuka - ketuk Buka Semua Map dulu.",
				Color3.fromRGB(255, 200, 120)
			)
			return
		end
		local dest = mapId == 1 and Workspace:FindFirstChild("SpawnLocation")
			or Workspace:FindFirstChild("World" .. mapId .. "Spawn")
		if dest then
			smoothGateTeleport(player, dest, "[Debug] Teleport Map " .. mapId)
		else
			notify(
				player,
				"[Debug] Spawn Map " .. mapId .. " tidak ditemukan.",
				Color3.fromRGB(255, 150, 150)
			)
		end
	elseif action == "ResetData" then
		if loadFailed[player] then
			notify(
				player,
				"[Debug] Reset ditolak: sesi tidak " .. "disimpan (data lama dilindungi).",
				Color3.fromRGB(255, 150, 150)
			)
			return
		end
		playerData[player] = starterData()
		syncStats(player)
		rebuildFollowers(player)
		saveData(player)
		notify(player, "[Debug] Data direset ke awal", Color3.fromRGB(255, 230, 140))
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
	{
		Name = "Common",
		Chance = 55.9,
		Scale = 1,
		Size = 0.92,
		Color = Color3.fromRGB(190, 200, 215),
		GoldMult = 1,
		GemChance = 0.01,
		GemsMin = 1,
		GemsMax = 1,
		Potion = 0,
	},
	{
		Name = "Uncommon",
		Chance = 27,
		Scale = 1.8,
		Size = 0.97,
		Color = Color3.fromRGB(95, 230, 120),
		GoldMult = 1.5,
		GemChance = 0.03,
		GemsMin = 1,
		GemsMax = 1,
		Potion = 0,
	},
	{
		Name = "Rare",
		Chance = 12,
		Scale = 3.2,
		Size = 1.02,
		Color = Color3.fromRGB(80, 180, 255),
		GoldMult = 3,
		GemChance = 0.15,
		GemsMin = 1,
		GemsMax = 1,
		Potion = 0,
	},
	{
		Name = "Epic",
		Chance = 4.5,
		Scale = 6,
		Size = 1.08,
		Color = Color3.fromRGB(190, 110, 255),
		GoldMult = 6,
		GemChance = 0.3,
		GemsMin = 2,
		GemsMax = 3,
		Potion = 0.06,
	},
	{
		Name = "Legendary",
		Chance = 0.5,
		Scale = 12,
		Size = 1.15,
		Color = Color3.fromRGB(255, 205, 60),
		GoldMult = 15,
		GemChance = 0.5,
		GemsMin = 5,
		GemsMax = 8,
		Potion = 0.2625,
	},
	{
		Name = "Mythical",
		Chance = 0.1,
		Scale = 25,
		Size = 1.25,
		Color = Color3.fromRGB(255, 90, 200),
		GoldMult = 40,
		GemChance = 0.6,
		GemsMin = 15,
		GemsMax = 15,
		Potion = 0.75,
	},
}
local function rollMinionRarity(elite)
	if elite then
		return math.random() < 0.2 and MINION_RARITIES[6] or MINION_RARITIES[5]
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
	-- 0.0.39 area farming 52% map: X -80..80, Z cz-70..cz+10.
	FARM_ZONES[mapId] = { X1 = -80, X2 = 80, Z1 = cz - 70, Z2 = cz + 10 }
end
-- 0.0.44 kunci keras koordinat farming: spawn/respawn/wander/
-- chase/lunge/mati tidak pernah keluar pagar map-nya.
local function clampToFarm(pos, zone, margin)
	margin = margin or 3
	return Vector3.new(
		math.clamp(pos.X, zone.X1 + margin, zone.X2 - margin),
		pos.Y,
		math.clamp(pos.Z, zone.Z1 + margin, zone.Z2 - margin)
	)
end
-- 0.0.42 spawn minion ACAK tersebar di area farming (pemilik:
-- jangan di situ-situ terus), tiap respawn + awal server.
local function randomMinionSpawn(object)
	local mapValue = object:FindFirstChild("MapId")
	local mapId = mapValue and mapValue:IsA("ValueBase") and mapValue.Value or 1
	local zone = FARM_ZONES[math.clamp(mapId, 1, 6)]
	local x = zone.X1 + 6 + math.random() * (zone.X2 - zone.X1 - 12)
	local z = zone.Z1 + 6 + math.random() * (zone.Z2 - zone.Z1 - 12)
	object.CFrame = CFrame.new(x, object.Position.Y, z)
	object:SetAttribute("HomeX", x)
	object:SetAttribute("HomeZ", z)
	syncBreakableModel(object, math.random() * math.pi * 2)
end
do
	local folder = Workspace:FindFirstChild("Minions")
	if folder then
		for _, object in ipairs(folder:GetChildren()) do
			if object:IsA("BasePart") then
				randomMinionSpawn(object)
			end
		end
	end
end

local function isInFarmZone(pos, mapId)
	local zone = mapId and FARM_ZONES[mapId]
	if zone then
		return pos.X >= zone.X1 and pos.X <= zone.X2 and pos.Z >= zone.Z1 and pos.Z <= zone.Z2
	end
	for _, z in ipairs(FARM_ZONES) do
		if pos.X >= z.X1 and pos.X <= z.X2 and pos.Z >= z.Z1 and pos.Z <= z.Z2 then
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

-- 0.0.39 visual minion per map/rarity dari template baru
-- (ServerStorage/MinionTemplates) bila tersedia; selain itu
-- visual tertanam lama tetap dipakai (disimpan sebagai
-- VisualFallback agar bisa kembali saat rarity tanpa template).
local function swapMinionVisual(object, mapId, rarityName, elite)
	local template = pickMinionTemplate(mapId, rarityName, elite)
	local current = object:FindFirstChild("Visual")
	local entry = breakableModels[object]
	if not template then
		if current and current:GetAttribute("IsTemplateVisual") then
			current:Destroy()
			local fallback = object:FindFirstChild("VisualFallback")
			if fallback then
				fallback.Name = "Visual"
				if fallback:IsA("BasePart") then
					fallback.Transparency = fallback:GetAttribute("OriginalTransparency") or 0
				end
				if entry then
					entry.Model = fallback
					entry.BaseSize = fallback:IsA("BasePart") and fallback.Size or nil
					entry.TemplateHeight = fallback:IsA("Model")
							and select(2, fallback:GetBoundingBox()).Y
						or nil
				end
			end
		end
		object:SetAttribute("VisualTemplateName", nil)
		return
	end
	if current and current:GetAttribute("TemplateName") == template.Name then
		return -- template yang sama sudah terpasang
	end
	if current and not current:GetAttribute("IsTemplateVisual") then
		current.Name = "VisualFallback"
		if current:IsA("BasePart") then
			current.Transparency = 1
		end
	elseif current then
		current:Destroy()
	end
	local clone = template:Clone()
	clone.Name = "Visual"
	clone:SetAttribute("IsTemplateVisual", true)
	clone:SetAttribute("TemplateName", template.Name)
	if clone:IsA("Model") then
		cleanModel(clone)
	elseif clone:IsA("BasePart") then
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanQuery = false
		clone.CanTouch = false
		clone.Massless = true
		clone:SetAttribute("OriginalTransparency", clone.Transparency)
	end
	clone.Parent = object
	if not entry then
		entry = { Height = elite and 4 or 2.75, BaseHeight = elite and 4 or 2.75, Spin = false }
		breakableModels[object] = entry
	end
	entry.Model = clone
	entry.BaseSize = clone:IsA("BasePart") and clone.Size or nil
	entry.TemplateHeight = clone:IsA("Model") and select(2, clone:GetBoundingBox()).Y or nil
	object:SetAttribute("VisualTemplateName", template.Name)
end

local function setupBreakable(object)
	if not object:IsA("BasePart") then
		return
	end
	local isMinion = object.Parent and object.Parent.Name == "Minions"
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
	-- 0.0.39: klik minion mana pun di area farming yang sama,
	-- termasuk dari pintu masuk (diagonal area 160x80 ~179 stud).
	-- Validasi area/map tetap di playerCanAttack (server).
	clickDetector.MaxActivationDistance = 220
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
		maxHealth = math.max(1, math.round(objectNumber(object, "MaxHealth", 90) * rarity.Scale))
		object:SetAttribute("CurrentMaxHealth", maxHealth)
		object:SetAttribute("CurrentHealth", maxHealth)
		object:SetAttribute("MinionRarity", rarity.Name)
		object:SetAttribute(
			"CurrentDamage",
			math.max(1, math.round(objectNumber(object, "Damage", 6) * (0.7 + rarity.Scale * 0.3)))
		)
		object:SetAttribute(
			"CurrentGold",
			math.max(1, math.round(objectNumber(object, "RewardGold", 45) * rarity.GoldMult))
		)
		-- 0.0.6: Gems di-roll saat minion mati, bukan ditentukan
		-- saat spawn, jadi tiap kill punya chance sendiri.
		-- 0.0.8: chance dikali pengali map yang menurun saat
		-- jumlah Gems naik, agar ekonomi stabil.
		local mapIndex = math.clamp(mapId, 1, 6)
		-- Slot elite rarity-nya dijamin Legendary/Mythical, bukan
		-- hasil keberuntungan spawn, jadi chance Gems-nya dikali
		-- 0,5 tambahan agar farming elite tidak membanjiri ekonomi
		-- (keputusan final 0.0.8 setelah konsultasi tim AI).
		object:SetAttribute(
			"GemChance",
			rarity.GemChance * (GEM_CHANCE_MAP_MULT[mapIndex] or 1) * (elite and 0.5 or 1)
		)
		-- 0.0.7: jumlah Gems diskalakan pengali map.
		local gemMult = GEM_MAP_MULT[mapIndex] or 1
		object:SetAttribute("GemsMin", rarity.GemsMin * gemMult)
		object:SetAttribute("GemsMax", rarity.GemsMax * gemMult)
		object:SetAttribute("PotionChance", rarity.Potion)
		object.Color = rarity.Color
		-- 0.0.39 ganti visual ke template map/rarity bila ada.
		swapMinionVisual(object, math.clamp(mapId, 1, 6), rarity.Name, elite)
		-- 0.0.26 minion beda jelas dari naga: tint rarity pada mesh
		-- (hanya visual lama; template baru sudah berwarna sendiri).
		local visualPart = object:FindFirstChild("Visual")
		if
			visualPart
			and visualPart:IsA("BasePart")
			and not visualPart:GetAttribute("IsTemplateVisual")
		then
			local mapTints = {
				Color3.fromRGB(190, 255, 200),
				Color3.fromRGB(190, 230, 255),
				Color3.fromRGB(255, 195, 160),
				Color3.fromRGB(175, 235, 255),
				Color3.fromRGB(255, 245, 200),
				Color3.fromRGB(220, 195, 255),
			}
			visualPart.Color = (mapTints[math.clamp(mapId, 1, 6)]:Lerp(rarity.Color, 0.45)):Lerp(
				Color3.new(1, 1, 1),
				0.35
			)
		end
		if rarityLabel then
			rarityLabel.Text = (elite and "Elite " or "Minion ") .. rarity.Name
			rarityLabel.TextColor3 = rarity.Color
		end
		if rarityRing then
			local d = (elite and 4.0 or 3.0) * rarity.Size
			rarityRing.Size = Vector3.new(0.35, d, d)
			rarityRing.Color = rarity.Color
			rarityRing.Transparency = rarity.Name == "Common" and 0.65 or 0.25
			rarityRing.CFrame = CFrame.new(
				object.Position.X,
				minionFloorY(object) + 0.07,
				object.Position.Z
			) * CFrame.Angles(0, 0, math.rad(90))
		end
		-- 0.0.17: skala visual MeshPart dari ukuran dasar builder.
		local entry = breakableModels[object]
		local visualHeight = (elite and 4 or 2.75) * rarity.Size
		if entry and entry.Model.Parent then
			entry.Height = visualHeight
			if entry.BaseSize and entry.Model:IsA("BasePart") then
				entry.Model.Size = entry.BaseSize * rarity.Size
			elseif
				entry.Model:IsA("Model")
				and entry.TemplateHeight
				and entry.TemplateHeight > 0
			then
				pcall(function()
					entry.Model:ScaleTo(visualHeight / entry.TemplateHeight)
				end)
			end
		end
		-- 0.0.35: ukuran visual berubah per rarity -> tanam ulang
		-- kaki di lantai (pertahankan yaw visual saat ini).
		if visualPart and visualPart:IsA("BasePart") then
			local _, yaw = visualPart.CFrame:ToEulerAnglesYXZ()
			syncBreakableModel(object, yaw)
		elseif visualPart and visualPart:IsA("Model") then
			syncBreakableModel(object, breakableModels[object] and breakableModels[object].Yaw or 0)
		end
		billboard.StudsOffset = Vector3.new(0, visualHeight - object.Size.Y / 2 + 0.55, 0)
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
	-- Warna elemen bersama dari GameConfig (server + AnimClient).
	local function breathAttack(player)
		local models = followerModels[player]
		local dragonModel = models and models[1]
		if not dragonModel or not dragonModel.Parent then
			return
		end
		local mapId = math.clamp(dragonModel:GetAttribute("MapId") or 1, 1, 6)
		local rank = dragonModel:GetAttribute("RarityRank") or 1
		local color = Config.ElementColorForMap(mapId)
		local pivot = dragonModel:GetPivot()
		local dsM = dragonModel:GetAttribute("DragonScale") or 1
		local mouth = pivot.Position
			+ pivot.LookVector * (2.6 * dsM)
			+ Vector3.new(0, 0.55 * dsM, 0)
		local target = object.Position + Vector3.new(0, object.Size.Y / 2, 0)
		local dist = (target - mouth).Magnitude
		if dist < 1 then
			return
		end
		particleBurst(target, color, math.min(10, 6 + rank), 9)
		if dist > 45 then
			return -- target jauh: partikel kena saja, tanpa kerucut raksasa
		end
		task.spawn(function()
			local cones = {}
			for layer = 1, 3 do
				local cone = Instance.new("Part")
				cone.Name = "DragonBreath"
				cone.Shape = Enum.PartType.Cylinder
				local radius = (0.55 + layer * 0.5) * (0.75 + rank * 0.12)
				cone.Size = Vector3.new(dist, radius, radius)
				cone.Color = color
				cone.Material = Enum.Material.Neon
				cone.Transparency = 0.45 + layer * 0.14
				cone.Anchored = true
				cone.CanCollide = false
				cone.CanQuery = false
				cone.CanTouch = false
				cone.CFrame = CFrame.lookAt((mouth + target) / 2, target)
					* CFrame.Angles(0, math.rad(90), 0)
				cone.Parent = Workspace
				table.insert(cones, cone)
			end
			for step = 1, 7 do
				for _, cone in ipairs(cones) do
					if cone.Parent then
						cone.Size += Vector3.new(0, 0.22, 0.22)
						cone.Transparency = math.min(1, cone.Transparency + 0.09)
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
		particleBurst(
			object.Position + Vector3.new(0, object.Size.Y / 2, 0),
			Color3.fromRGB(255, 225, 120),
			7,
			8
		)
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
			slash.CFrame = CFrame.new(object.Position + Vector3.new(0, 1.3, 0))
				* CFrame.Angles(0, math.random() * math.pi, math.rad(math.random(-35, 35)))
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
		spark.CFrame = CFrame.new(
			object.Position
				+ Vector3.new(
					math.random(-14, 14) / 10,
					object.Size.Y / 2 + 0.8,
					math.random(-8, 8) / 10
				)
		)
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
		local minionMapId = math.clamp(math.floor(objectNumber(object, "MapId", 1)), 1, 6)
		if not mapUnlocked(data, minionMapId) then
			return false
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return root ~= nil and isInFarmZone(root.Position, minionMapId)
	end

	local function applyHit(player)
		local data = playerData[player]
		if not data or object:GetAttribute("Alive") ~= true or not playerCanAttack(player) then
			return
		end
		local damage = totalPower(data)
		hitEffect(damage, player)
		local health = (object:GetAttribute("CurrentHealth") or maxHealth) - damage
		if health > 0 then
			object:SetAttribute("CurrentHealth", health)
			object:SetAttribute("HurtAt", os.clock()) -- 0.0.29 reaksi kena pukul
			-- 0.0.39 waktu server untuk recoil AnimClient.
			object:SetAttribute("HurtAtServer", Workspace:GetServerTimeNow())
			label.Text = "HP " .. health .. "/" .. maxHealth
			barFill.Size = UDim2.new(math.clamp(health / maxHealth, 0, 1), 0, 1, 0)
			return
		end

		object:SetAttribute("Alive", false)
		object:SetAttribute("AttackState", "Idle")
		object:SetAttribute("CurrentHealth", 0)
		object.Size = originalSize
		particleBurst(object.Position, Color3.fromRGB(255, 215, 80), 34, 12)
		particleBurst(object.Position, Color3.fromRGB(255, 255, 255), 14, 8)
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
			ring.CFrame = CFrame.new(object.Position) * CFrame.Angles(0, 0, math.rad(90))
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
			local root = character and character:FindFirstChild("HumanoidRootPart")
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
				local startPos = object.Position
					+ Vector3.new(math.random(-16, 16) / 10, 1.2, math.random(-16, 16) / 10)
				coin.CFrame = CFrame.new(startPos)
				coin.Parent = Workspace
				task.spawn(function()
					for step = 1, 11 do
						if not coin.Parent or not root.Parent then
							break
						end
						local target = root.Position + Vector3.new(0, 2.4, 0)
						local alpha = step / 11
						local pos = startPos:Lerp(target, alpha)
							+ Vector3.new(0, math.sin(alpha * math.pi) * 2.2, 0)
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
			notify(
				player,
				"Dapat Potion Luck! Pakai dari Toko Gems.",
				Color3.fromRGB(190, 255, 170)
			)
		end
		if object:GetAttribute("MinionRarity") == "Mythical" then
			for _, other in ipairs(Players:GetPlayers()) do
				notify(
					other,
					player.Name .. " mengalahkan Minion MYTHICAL!",
					Color3.fromRGB(255, 90, 200)
				)
			end
		end
		local goldReward = addGold(
			player,
			object:GetAttribute("CurrentGold") or objectNumber(object, "RewardGold", 10)
		)
		-- 0.0.6: roll chance drop Gems per kill. Tidak ada rarity
		-- yang pasti (maksimal Mythical 60%), Gems selalu bonus.
		local gemReward = 0
		local gemChance = object:GetAttribute("GemChance") or 0
		-- Skill Pemburu Gems menaikkan chance secara relatif,
		-- tetapi chance akhir tidak pernah melewati 60%
		-- (prinsip ekonomi pengguna).
		gemChance = math.min(0.6, gemChance * (1 + skillBonus(data, "PemburuGems")))
		if gemChance > 0 and math.random() < gemChance then
			local gemsMin = object:GetAttribute("GemsMin") or 1
			local gemsMax = object:GetAttribute("GemsMax") or gemsMin
			gemReward = math.random(gemsMin, gemsMax)
			data.Gems = math.min(MAX_CURRENCY, data.Gems + gemReward)
			syncStats(player)
		end
		notify(player, "+" .. goldReward .. " Gold!", Color3.fromRGB(255, 225, 120))
		if gemReward > 0 then
			notify(
				player,
				"Beruntung! +" .. gemReward .. " Gems ◆",
				Color3.fromRGB(120, 230, 255)
			)
		end

		barFill.Size = UDim2.new(0, 0, 1, 0)
		object.Transparency = 1
		object.CanCollide = false
		object.CanQuery = false
		for _, descendant in ipairs(object:GetDescendants()) do
			if descendant:IsA("BasePart") then
				descendant:SetAttribute("OriginalTransparency", descendant.Transparency)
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
						descendant.Transparency = descendant:GetAttribute("OriginalTransparency")
							or 0
					end
				end
				randomMinionSpawn(object)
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
				notify(
					player,
					"Masuk ke dalam pagar AREA " .. "FARMING dulu ya, lalu ketuk minion kecil!",
					Color3.fromRGB(255, 230, 140)
				)
			end
			return
		end
		local current = attackState[player]
		if current and current.Object == object then
			return -- sudah menyerang target ini
		end
		if current and current.Object.Parent then
			current.Object:SetAttribute("AttackState", "Idle")
		end
		object:SetAttribute("AttackState", "Targeted")
		object:SetAttribute("AttackAt", Workspace:GetServerTimeNow())
		for index, model in ipairs(followerModels[player] or {}) do
			if model.Parent then
				model:SetAttribute("AttackState", index % 2 == 1 and "Bite" or "Breath")
				model:SetAttribute("AttackAt", Workspace:GetServerTimeNow())
			end
		end
		-- Naga menyerang terus sampai target hancur/menghilang.
		-- 0.0.17: attackState satu-satunya penentu minion yang boleh
		-- menyerang balik; ganti target = minion lama langsung tenang.
		local state = { Object = object, Until = math.huge, StartedAt = os.clock() }
		attackState[player] = state
		task.spawn(function()
			task.wait(0.35)
			while
				attackState[player] == state
				and object:GetAttribute("Alive") == true
				and player.Parent
			do
				-- Berhenti bila pemain berjalan terlalu jauh dari target.
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				-- 0.0.39: jarak ke target tidak lagi membatalkan
				-- serangan (klik dari pintu masuk area sah); yang
				-- membatalkan hanya keluar area farming/map sama.
				if not root or not playerCanAttack(player) then
					break
				end
				applyHit(player)
				task.wait(0.55)
			end
			if attackState[player] == state then
				attackState[player] = nil
				if object.Parent then
					object:SetAttribute("AttackState", "Idle")
				end
				for _, model in ipairs(followerModels[player] or {}) do
					if model.Parent then
						model:SetAttribute("AttackState", "Idle")
					end
				end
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
local SHOP_PRICES = { Potion = 25, Slot = { 150, 300, 600 }, AutoHatch = 200, Trail = 100 }
local function handleShop(player, action)
	local data = playerData[player]
	if not data or type(action) ~= "string" then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local inPlaza = root and not isInFarmZone(root.Position)
	local function needPlaza()
		if not inPlaza then
			notify(
				player,
				"Toko Gems ada di plaza, di luar AREA FARMING.",
				Color3.fromRGB(255, 180, 120)
			)
			return false
		end
		return true
	end
	local changed = false
	local function pay(price)
		if data.Gems < price then
			notify(
				player,
				"Gems kurang! Butuh "
					.. price
					.. " Gems. Berburu minion: makin langka makin besar chance-nya; "
					.. "map lebih tinggi memberi Gems lebih banyak tapi chance-nya lebih kecil.",
				Color3.fromRGB(255, 140, 140)
			)
			return false
		end
		data.Gems -= price
		changed = true
		return true
	end
	if action == "BuyPotion" and needPlaza() and pay(SHOP_PRICES.Potion) then
		data.LuckPotions = (data.LuckPotions or 0) + 1
		notify(
			player,
			"Potion Luck dibeli! Stok: " .. data.LuckPotions,
			Color3.fromRGB(190, 255, 170)
		)
	elseif action == "UsePotion" then
		if (data.LuckPotions or 0) < 1 then
			notify(player, "Tidak punya Potion Luck.", Color3.fromRGB(255, 180, 120))
		else
			data.LuckPotions -= 1
			changed = true
			data.LuckUntil = math.max(os.time(), data.LuckUntil or 0) + 15 * 60
			notify(
				player,
				"Potion Luck aktif: Luck x2 selama 15 menit!",
				Color3.fromRGB(190, 255, 170)
			)
		end
	elseif action == "BuySlot" and needPlaza() then
		local owned = data.ExtraSlots or 0
		if owned >= 3 then
			notify(player, "Slot naga tambahan sudah maksimal (+3).", Color3.fromRGB(255, 180, 120))
		elseif pay(SHOP_PRICES.Slot[owned + 1]) then
			data.ExtraSlots = owned + 1
			notify(
				player,
				"Slot naga terpasang kini " .. (Config.MaxEquippedDragons + data.ExtraSlots) .. "!",
				Color3.fromRGB(160, 230, 255)
			)
			rebuildFollowers(player)
		end
	elseif action == "BuyAutoHatch" and needPlaza() then
		-- Sekali beli = milik selamanya; toggle on/off gratis.
		-- (Sebelumnya mematikan lalu menyalakan lagi membayar 200 lagi.)
		if data.AutoHatchOwned then
			data.AutoHatch = not data.AutoHatch
			changed = true
			notify(
				player,
				data.AutoHatch and "Hatch otomatis AKTIF di plaza!" or "Hatch otomatis DIMATIKAN.",
				Color3.fromRGB(160, 230, 255)
			)
		elseif pay(SHOP_PRICES.AutoHatch) then
			data.AutoHatchOwned = true
			data.AutoHatch = true
			notify(player, "Hatch otomatis AKTIF di plaza!", Color3.fromRGB(160, 230, 255))
		end
	elseif action == "BuyTrail" and needPlaza() then
		if data.Trail then
			notify(player, "Trail naga sudah dimiliki.", Color3.fromRGB(255, 180, 120))
		elseif pay(SHOP_PRICES.Trail) then
			data.Trail = true
			notify(player, "Trail pelangi naga aktif!", Color3.fromRGB(255, 170, 230))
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
	BuyPotion = true,
	UsePotion = true,
	BuySlot = true,
	BuyAutoHatch = true,
	BuyTrail = true,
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
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and not isInFarmZone(root.Position) then
					local map = currentMap(player)
					if
						map
						and mapUnlocked(data, map.Id)
						and data.Gold >= Config.HatchCostForMap(map)
					then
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
			if state.Object == minion and player.Parent and (state.StartedAt or 0) > bestAt then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and isInFarmZone(root.Position, mapId) then
					-- 0.0.39 tanpa batas jarak di dalam area:
					-- hanya minion yang ditarget yang melawan
					-- balik, dari mana pun di area yang sama.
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
		-- 0.0.39 lunge dua lengan di AnimClient dari state ini.
		local attackAt = Workspace:GetServerTimeNow()
		minion:SetAttribute("AttackState", "Lunge")
		minion:SetAttribute("AttackAt", attackAt)
		task.delay(0.55, function()
			if minion.Parent and minion:GetAttribute("AttackAt") == attackAt then
				minion:SetAttribute("AttackState", "Targeted")
			end
		end)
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
					if not minion.Parent or minion:GetAttribute("Alive") ~= true then
						break
					end
					local t = step / 3
					t = t * t * (3 - 2 * t)
					local pos = startPos + prev.Offset:Lerp(frame.Offset, t)
					pos = Vector3.new(
						math.clamp(pos.X, zone.X1 + 2, zone.X2 - 2),
						home.Y + prev.Y + (frame.Y - prev.Y) * t,
						math.clamp(pos.Z, zone.Z1 + 2, zone.Z2 - 2)
					)
					minion.CFrame = CFrame.new(pos) * CFrame.Angles(0, facing, 0)
					syncBreakableModel(
						minion,
						facing,
						prev.Pitch + (frame.Pitch - prev.Pitch) * t,
						prev.Roll + (frame.Roll - prev.Roll) * t
					)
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
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				for mapId in pairs(FARM_ZONES) do
					if isInFarmZone(root.Position, mapId) then
						activeMaps[mapId] = true
					end
				end
			end
		end
		for minion, home in pairs(homes) do
			local hx, hz = minion:GetAttribute("HomeX"), minion:GetAttribute("HomeZ")
			if hx and hz then
				home = Vector3.new(hx, home.Y, hz)
			end
			-- 0.0.44 audit+perbaiki tiap tick semua map (termasuk
			-- map tanpa pemain): rumah & posisi wajib di pagar.
			local repairZone = FARM_ZONES[math.clamp(objectNumber(minion, "MapId", 1), 1, 6)]
			home = clampToFarm(home, repairZone, 6)
			homes[minion] = home
			minion:SetAttribute("HomeX", home.X)
			minion:SetAttribute("HomeZ", home.Z)
			if
				not isInFarmZone(
					minion.Position,
					math.clamp(objectNumber(minion, "MapId", 1), 1, 6)
				)
			then
				minion.CFrame = CFrame.new(home)
				syncBreakableModel(minion, 0)
			end
			if
				minion.Parent
				and minion:GetAttribute("Alive") == true
				and activeMaps[objectNumber(minion, "MapId", 1)]
			then
				local elite = minion.Name:find("Elite") ~= nil
				local mapId = objectNumber(minion, "MapId", 1)
				local zone = FARM_ZONES[mapId]
				local pos = minion.Position
				-- Inti 0.0.17: target hanya dari attackState.
				local targetPlayer, targetRoot = targetingPlayer(minion, mapId)
				local goal, speed, facing
				if targetRoot then
					local flat = Vector3.new(targetRoot.Position.X, pos.Y, targetRoot.Position.Z)
					goal = (flat - pos).Magnitude > 4.2 and clampToFarm(flat, zone, 3) or pos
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
								math.clamp(home.X + math.cos(ang) * rad, zone.X1 + 3, zone.X2 - 3),
								home.Y,
								math.clamp(home.Z + math.sin(ang) * rad, zone.Z1 + 3, zone.Z2 - 3)
							),
							NextAt = os.clock() + 3 + math.random() * 3,
						}
						wander[minion] = w
					end
					goal = w.Goal
					speed = 1.3
					local look = goal - pos
					facing = look.Magnitude > 0.4 and math.atan2(-look.X, -look.Z) or 0
				end
				local animating = os.clock() < (animatingUntil[minion] or 0)
				if not animating then
					local toGoal = goal - pos
					toGoal = Vector3.new(toGoal.X, 0, toGoal.Z)
					if toGoal.Magnitude > 0.4 then
						local step = toGoal.Unit * math.min(toGoal.Magnitude, speed * dt)
						local nextPos = pos + step
						nextPos = Vector3.new(
							math.clamp(nextPos.X, zone.X1 + 3, zone.X2 - 3),
							nextPos.Y,
							math.clamp(nextPos.Z, zone.Z1 + 3, zone.Z2 - 3)
						)
						step = nextPos - pos
						-- 0.0.29 jalan bergoyang luwes + reaksi pukul.
						local wob = os.clock() * (targetRoot and 9 or 5) + home.X + home.Z
						local hop = math.abs(math.sin(wob)) * (targetRoot and 0.80 or 0.34) -- 0.0.30 hop besar
						local hurtAge = os.clock() - (minion:GetAttribute("HurtAt") or -9)
						local recoil = hurtAge < 0.35 and math.sin(hurtAge / 0.35 * math.pi) or 0
						minion.CFrame = CFrame.new(
							pos + step + Vector3.new(0, hop - (pos.Y - home.Y) + recoil * 0.35, 0)
						) * CFrame.Angles(0, facing, 0)
						syncBreakableModel(
							minion,
							facing,
							math.sin(wob * 2) * 0.18 - recoil * 0.65,
							math.sin(wob) * 0.42 + recoil * 0.45
						) -- 0.0.30 waddle besar
					else
						-- 0.0.29 idle bernapas + goyang pelan.
						local breath = math.sin(os.clock() * 3.2 + home.X) * 0.20 -- 0.0.30 idle jelas
						local hurtAge = os.clock() - (minion:GetAttribute("HurtAt") or -9)
						local recoil = hurtAge < 0.35 and math.sin(hurtAge / 0.35 * math.pi) or 0
						minion.CFrame = CFrame.new(pos.X, home.Y + breath + recoil * 0.35, pos.Z)
							* CFrame.Angles(0, facing, 0)
						syncBreakableModel(
							minion,
							facing,
							breath * 0.8 - recoil * 0.45,
							math.sin(os.clock() * 2.6 + home.Z) * 0.20 + recoil * 0.3
						)
					end
				end
				-- Serang balik HANYA pemain yang menarget minion ini.
				if
					targetPlayer
					and targetRoot
					and not animating
					and (targetRoot.Position - minion.Position).Magnitude < 6.5
					and os.clock() >= (cooldowns[minion] or 0)
				then
					cooldowns[minion] = os.clock() + 1.4
					local amount = minion:GetAttribute("CurrentDamage") or 6
					animateMinionAttack(minion, home, facing, targetRoot, zone)
					-- 0.0.19 hitbox lunge radius wajar 7,5 stud:
					-- pemain yang sudah menjauh tidak kena damage.
					if (targetRoot.Position - minion.Position).Magnitude > 7.5 then
						continue
					end
					particleBurst(
						minion.Position + Vector3.new(0, 1.4, 0),
						Color3.fromRGB(255, 130, 130),
						6,
						6
					)
					playSoundAt(minion.Position, "pop", 0.3)
					if not damageFollowerDragon(targetPlayer, amount) then
						local humanoid = targetPlayer.Character
							and targetPlayer.Character:FindFirstChildOfClass("Humanoid")
						if humanoid and humanoid.Health > 30 then
							humanoid:TakeDamage(math.min(5, amount * 0.4))
						end
						local push = (targetRoot.Position - minion.Position).Unit * 14
						targetRoot.AssemblyLinearVelocity = Vector3.new(push.X, 9, push.Z)
					end
				end
			elseif minion.Parent and (minion.Position - home).Magnitude > 0.05 then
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
	if
		descendant:IsA("BasePart")
		and descendant.Name:sub(-3) == "Egg"
		and descendant.Name ~= "HatchingEgg"
	then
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
				egg.CFrame = egg.CFrame * CFrame.Angles(0, math.rad(7), 0)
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
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			not root
			or not part:IsA("BasePart")
			or (root.Position - part.Position).Magnitude > prompt.MaxActivationDistance + 6
		then
			return
		end
		player:SetAttribute("InteractAt", Workspace:GetServerTimeNow())
		callback(player)
	end)
end

local function eggPrompt(partName, mapId)
	local map = Config.GetMap(mapId)
	addPrompt(
		partName,
		"Pilih Hatch",
		"Telur Map " .. mapId .. " - " .. Config.HatchCostForMap(map) .. " Gold",
		function(player)
			openEggHatchRemote:FireClient(player, mapId, false)
		end
	)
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
	addPrompt(
		partName,
		"Pilih Hatch GOLD",
		"Telur GOLD Map "
			.. mapId
			.. " - "
			.. Config.GoldEggCostForMap(map)
			.. " Gold (8x), naga emas power x1,5-1,7",
		function(player)
			openEggHatchRemote:FireClient(player, mapId, true)
		end
	)
end
goldEggPrompt("GoldEggStand1", 1)
goldEggPrompt("GoldEggStand2", 2)
for mapId = 3, 6 do
	goldEggPrompt("GoldEggStand" .. mapId, mapId)
end
for mapId = 1, 6 do
	goldEggPrompt("HomeGoldEggStand" .. mapId, mapId)
end
-- 0.0.39 prompt fisik mesin gold World 4 (bila part mesin ada di
-- place). Grup terbesar >=10: langsung 100%. Kurang dari 10:
-- ketuk pertama menampilkan peluang, ketuk kedua mengonfirmasi
-- (naga terkonsumsi berhasil/gagal).
do
	local machine = goldMachinePart()
	if machine and not machine:FindFirstChild("GoldMachinePrompt") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "GoldMachinePrompt"
		prompt.ActionText = "Mesin Naga Gold"
		prompt.ObjectText = "10 naga sama = 1 Gold (100%); kurang = peluang n/10"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.Parent = machine
		local armedAt = {}
		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if
				not root
				or (root.Position - machine.Position).Magnitude > 20
				or debounced(player, 1.5, "goldMachine")
			then
				return
			end
			local info = player:GetAttribute("GoldMachineInfo") or ""
			local count = tonumber(info:match("^%d+|[^|]+|(%d+)|")) or 0
			if count >= Config.GoldMachineDragonCost then
				armedAt[player] = nil
				useGoldMachine(player)
			elseif count >= 1 and armedAt[player] and os.clock() - armedAt[player] <= 6 then
				armedAt[player] = nil
				useGoldMachine(player, nil, nil, count)
			elseif count >= 1 then
				armedAt[player] = os.clock()
				notify(
					player,
					"Mesin Gold: pakai "
						.. count
						.. " naga identik = peluang "
						.. math.floor(Config.GoldMachineSuccessChance(count) * 100 + 0.5)
						.. "% jadi naga Gold. Naga terkonsumsi "
						.. "berhasil/gagal. Ketuk lagi untuk konfirmasi.",
					Color3.fromRGB(255, 230, 140)
				)
			else
				useGoldMachine(player) -- pesan tidak ada kandidat
			end
		end)
	end
end
addPrompt(
	"World2GatePad",
	"Buka / Masuk",
	"Map 2 "
		.. Config.GetMap(2).Name
		.. " - "
		.. Config.UnlockCostForMap(Config.GetMap(2))
		.. " Gold",
	function(player)
		if not debounced(player, 0.5, "gate") then
			useGate(player, 2)
		end
	end
)
for mapId = 3, 6 do
	local targetMap = mapId
	addPrompt(
		"World" .. (mapId - 1) .. "GatePad" .. mapId,
		"Buka / Masuk",
		"Map "
			.. mapId
			.. " "
			.. Config.GetMap(mapId).Name
			.. " - "
			.. Config.UnlockCostForMap(Config.GetMap(mapId))
			.. " Gold",
		function(player)
			if not debounced(player, 0.5, "gate") then
				useGate(player, targetMap)
			end
		end
	)
end
addPrompt("World2ReturnPad", "Kembali", "Map 1", function(player)
	teleportPlayer(player, Workspace:FindFirstChild("SpawnLocation"))
end)
for mapId = 3, 6 do
	local prev = mapId - 1
	addPrompt("World" .. mapId .. "ReturnPad", "Kembali", "Map " .. prev, function(player)
		teleportPlayer(
			player,
			Workspace:FindFirstChild(prev == 1 and "SpawnLocation" or ("World" .. prev .. "Spawn"))
		)
	end)
	addPrompt("World" .. mapId .. "HomePad", "Masuk", "World Home", function(player)
		teleportPlayer(player, Workspace:FindFirstChild("HomeSpawn"))
	end)
end
addPrompt("HomePad", "Masuk", "World Home", function(player)
	teleportPlayer(player, Workspace:FindFirstChild("HomeSpawn"))
	notify(
		player,
		"Selamat datang di World Home! Semua telur ada di sini.",
		Color3.fromRGB(255, 180, 220)
	)
end)
addPrompt("World2HomePad", "Masuk", "World Home", function(player)
	teleportPlayer(player, Workspace:FindFirstChild("HomeSpawn"))
end)
addPrompt("HomeReturnPad1", "Pergi", "Map 1", function(player)
	teleportPlayer(player, Workspace:FindFirstChild("SpawnLocation"))
end)
for mapId = 2, 6 do
	local targetMap = mapId
	addPrompt("HomeReturnPad" .. mapId, "Pergi", "Map " .. mapId, function(player)
		local data = playerData[player]
		if data and mapUnlocked(data, targetMap) then
			teleportPlayer(player, Workspace:FindFirstChild("World" .. targetMap .. "Spawn"))
		else
			notify(
				player,
				"Map "
					.. targetMap
					.. " belum terbuka. Buka gerbangnya di Map "
					.. (targetMap - 1)
					.. " dengan "
					.. Config.UnlockCostForMap(Config.GetMap(targetMap))
					.. " Gold.",
				Color3.fromRGB(255, 150, 150)
			)
		end
	end)
end
-- Rebirth adalah menu fisik di tiap map dan World Home. Dua ketuk:
-- ketuk pertama menampilkan konsekuensi, ketuk kedua (<=5 detik)
-- menjalankan. Satu ketuk tidak sengaja tidak boleh mengosongkan Gold.
for _, padName in ipairs({
	"RebirthPad",
	"World2RebirthPad",
	"World3RebirthPad",
	"World4RebirthPad",
	"World5RebirthPad",
	"World6RebirthPad",
	"HomeRebirthPad",
}) do
	addPrompt(
		padName,
		"Rebirth",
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
			if rebirthArmedAt[player] and now - rebirthArmedAt[player] <= 5 then
				rebirthArmedAt[player] = nil
				doRebirth(player)
				return
			end
			rebirthArmedAt[player] = now
			local cost = Config.RebirthCostForCount(data.Rebirths)
			local points = Config.RebirthPointsForCount(data.Rebirths + 1)
			notify(
				player,
				"Rebirth? Butuh "
					.. cost
					.. " Gold, SEMUA Gold jadi 0, dapat +"
					.. points
					.. " Rebirth Point, naga tetap aman. "
					.. "Ketuk pad lagi dalam 5 detik untuk konfirmasi.",
				Color3.fromRGB(255, 220, 150)
			)
		end
	)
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
	-- 0.0.51: pemilik otomatis menerima God Normal/Limited/
	-- Exclusive masing-masing satu saat join (idempoten).
	if player.UserId == OWNER_USER_ID then
		grantOwnerTrialGods(player, true)
	end
	if loadStatus == "nostore" then
		-- 0.0.28: tanpa DataStore = sesi tidak disimpan, bukan
		-- "loading" selamanya di HUD.
		loadFailed[player] = true
	end
	if loadStatus == "locked" then
		-- Tunda agar handler Notify client sudah terhubung.
		task.delay(3, function()
			if player.Parent then
				notify(
					player,
					"Datamu sedang aktif di server lain, "
						.. "sesi ini tidak disimpan agar progresmu aman. "
						.. "Keluar lalu masuk lagi ya.",
					Color3.fromRGB(255, 150, 150)
				)
			end
		end)
	elseif loadFailed[player] then
		task.delay(3, function()
			if player.Parent then
				notify(
					player,
					"Data gagal dimuat, sesi ini tidak "
						.. "disimpan agar progres lamamu aman. "
						.. "Keluar lalu masuk lagi ya.",
					Color3.fromRGB(255, 150, 150)
				)
			end
		end)
	end
	if loadStatus == "ok" and sessionLock[player] then
		startLockRefreshLoop(player, sessionLock[player])
	end
	syncStats(player)
	rebuildFollowers(player)
	player.CharacterAdded:Connect(function()
		clearRide(player, false)
		task.wait(0.2)
		applyWalkSpeed(player)
	end)
	applyWalkSpeed(player)
	notify(
		player,
		"Misi 1: masuk AREA FARMING, lawan minion, "
			.. "kumpulkan 300 Gold, "
			.. "lalu tetaskan telur pertamamu di stand pink!",
		Config.StarterDragon.Color
	)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	clearRide(player, false)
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
	goldMachineBusy[player] = nil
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
