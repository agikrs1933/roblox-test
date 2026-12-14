-- Starfall Garden: gambar rasi dengan langkah, panggil makhluk cahaya.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local notifyRemote = ReplicatedStorage:WaitForChild("Notify")
local store
pcall(function() store = DataStoreService:GetDataStore("StarfallGarden_v1") end)

local CREATURES = {
	{ Name = "Luma", Color = Color3.fromRGB(255, 230, 150), Power = 6 },
	{ Name = "Nocti", Color = Color3.fromRGB(170, 140, 255), Power = 12 },
	{ Name = "Aurora", Color = Color3.fromRGB(120, 255, 210), Power = 24 },
	{ Name = "Comet", Color = Color3.fromRGB(120, 200, 255), Power = 48 },
	{ Name = "Soluna", Color = Color3.fromRGB(255, 170, 220), Power = 96 },
}
local data, followers, sequence, progress = {}, {}, {}, {}

local function notify(player, text, color)
	notifyRemote:FireClient(player, text, color or Color3.new(1, 1, 1))
end
local function sync(player)
	local d = data[player]; if not d then return end
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Shards.Value = d.Shards
		stats.Creatures.Value = #d.Creatures
		stats.Trees.Value = d.Trees
	end
	player:SetAttribute("Power", d.Power)
end
local function save(player)
	local d = data[player]
	if store and d then
		pcall(function() store:SetAsync("p" .. player.UserId, d) end)
	end
end

local function creatureModel(c)
	local model = Instance.new("Model"); model.Name = c.Name
	local function part(name, shape, size, pos, color, mat)
		local p = Instance.new("Part")
		p.Name = name; p.Shape = shape; p.Size = size; p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false
		p.CanTouch = false; p.Position = pos; p.Parent = model
		return p
	end
	part("Body", Enum.PartType.Ball, Vector3.new(1.7, 1.6, 1.6),
		Vector3.new(), c.Color, Enum.Material.Neon)
	part("Belly", Enum.PartType.Ball, Vector3.new(1, 1, 0.5),
		Vector3.new(0, -0.3, -0.62), Color3.fromRGB(255, 250, 235))
	for _, side in ipairs({ -1, 1 }) do
		part("Eye", Enum.PartType.Ball, Vector3.new(0.34, 0.44, 0.2),
			Vector3.new(0.34 * side, 0.18, -0.72),
			Color3.fromRGB(30, 30, 55))
		part("Wing", Enum.PartType.Wedge, Vector3.new(1.5, 1, 0.12),
			Vector3.new(1.25 * side, 0.35, 0.3), c.Color,
			Enum.Material.Neon)
		part("Ear", Enum.PartType.Wedge, Vector3.new(0.3, 0.8, 0.3),
			Vector3.new(0.5 * side, 0.95, 0), c.Color)
	end
	part("Star", Enum.PartType.Ball, Vector3.new(0.45, 0.45, 0.45),
		Vector3.new(0, 1.35, 0), Color3.fromRGB(255, 240, 170),
		Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = c.Color; light.Range = 9; light.Brightness = 1.2
	light.Parent = model.Body
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.new(2, 0, 0.55, 0)
	tag.StudsOffset = Vector3.new(0, 1.9, 0); tag.AlwaysOnTop = true
	tag.Parent = model.Body
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0); label.BackgroundTransparency = 1
	label.Text = c.Name; label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3; label.Font = Enum.Font.FredokaOne
	label.TextScaled = true; label.Parent = tag
	return model
end

local function rebuildFollowers(player)
	local d = data[player]; if not d then return end
	local root = Workspace:FindFirstChild("Creatures")
	local old = root:FindFirstChild(tostring(player.UserId))
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = tostring(player.UserId); folder.Parent = root
	followers[player] = {}
	local sorted = table.clone(d.Creatures)
	table.sort(sorted, function(a, b) return a.Power > b.Power end)
	d.Power = 5
	for i, c in ipairs(sorted) do
		if i > 5 then break end
		d.Power += c.Power
		local m = creatureModel(c); m.Parent = folder
		table.insert(followers[player], m)
	end
	sync(player)
end

local function newSequence(player)
	sequence[player] = {}
	progress[player] = 0
	for i = 1, 5 do
		sequence[player][i] = math.random(1, 5)
	end
	for i = 1, 5 do
		local pad = Workspace:FindFirstChild("StarPad" .. i)
		if pad then pad.Color = Color3.fromRGB(90, 90, 160) end
	end
	local first = Workspace:FindFirstChild(
		"StarPad" .. sequence[player][1])
	if first then first.Color = Color3.fromRGB(255, 230, 120) end
end

local function summon(player)
	local d = data[player]
	local cost = 50 + #d.Creatures * 40
	if d.Shards < cost then
		notify(player, "Rasi selesai! Butuh " .. cost ..
			" Pecahan untuk memanggil makhluk. Punya: " .. d.Shards,
			Color3.fromRGB(255, 200, 150))
		newSequence(player); return
	end
	d.Shards -= cost
	local roll = math.random()
	local idx = roll < 0.5 and 1 or roll < 0.78 and 2 or roll < 0.92 and 3
		or roll < 0.985 and 4 or 5
	local c = CREATURES[idx]
	table.insert(d.Creatures, { Name = c.Name, Power = c.Power,
		Color = { c.Color.R, c.Color.G, c.Color.B } })
	-- simpan warna sebagai Color3 untuk model sesi ini
	d.Creatures[#d.Creatures].Color = c.Color
	rebuildFollowers(player); save(player)
	notify(player, "Makhluk cahaya " .. c.Name .. " lahir dari rasi bintangmu! Power +" .. c.Power,
		c.Color)
	newSequence(player)
end

for i = 1, 5 do
	local pad = Workspace:WaitForChild("StarPad" .. i)
	pad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player or not sequence[player] then return end
		if player:GetAttribute("PadCooldown") then return end
		player:SetAttribute("PadCooldown", true)
		task.delay(0.45, function()
			player:SetAttribute("PadCooldown", nil) end)
		if i == sequence[player][progress[player] + 1] then
			progress[player] += 1
			pad.Color = Color3.fromRGB(140, 255, 190)
			if progress[player] >= 5 then
				summon(player)
			else
				local nxt = Workspace:FindFirstChild(
					"StarPad" .. sequence[player][progress[player] + 1])
				if nxt then nxt.Color = Color3.fromRGB(255, 230, 120) end
				notify(player, "Rasi " .. progress[player] ..
					"/5 — ikuti pad kuning berikutnya!",
					Color3.fromRGB(200, 230, 255))
			end
		else
			notify(player, "Urutan rasi salah, mulai lagi dari pad kuning.",
				Color3.fromRGB(255, 170, 170))
			newSequence(player)
		end
	end)
end

-- Kristal meteor: ketuk sekali, makhluk menyerang sampai hancur.
local attacking = {}
local function setupCrystal(crystal)
	local maxHp = (crystal:FindFirstChild("MaxHealth") and crystal.MaxHealth.Value) or 30
	local hp = maxHp
	local function hit(player)
		if attacking[player] == crystal then return end
		attacking[player] = crystal
		task.spawn(function()
			while attacking[player] == crystal and hp > 0
				and crystal.Parent and player.Parent do
				local d = data[player]; if not d then break end
				hp -= d.Power
				crystal.Transparency = math.clamp(1 - hp / maxHp, 0, 0.8)
				if hp <= 0 then
					d.Shards += crystal.RewardShards.Value
					sync(player); save(player)
					notify(player, "+" ..
						(crystal.RewardShards.Value) ..
						" Pecahan Bintang!", Color3.fromRGB(200, 180, 255))
					crystal.Transparency = 1
					crystal.CanQuery = false
					task.wait(crystal.RespawnSeconds.Value)
					hp = maxHp; crystal.Transparency = 0
					crystal.CanQuery = true
				end
				task.wait(0.55)
			end
			if attacking[player] == crystal then attacking[player] = nil end
		end)
	end
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 40; click.Parent = crystal
	click.MouseClick:Connect(hit)
end
for _, c in ipairs(Workspace:WaitForChild("Crystals"):GetChildren()) do
	setupCrystal(c)
end

-- Pohon Bintang: tanam 150 Pecahan, panen pasif tiap 30 detik.
local plantPad = Workspace:WaitForChild("PlantPad")
local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Tanam Pohon Bintang"
prompt.ObjectText = "150 Pecahan — panen +20/30 detik"
prompt.MaxActivationDistance = 14; prompt.Parent = plantPad
prompt.Triggered:Connect(function(player)
	local d = data[player]; if not d then return end
	if d.Shards < 150 then
		notify(player, "Butuh 150 Pecahan untuk Pohon Bintang.",
			Color3.fromRGB(255, 200, 150)); return
	end
	d.Shards -= 150; d.Trees += 1; sync(player); save(player)
	notify(player, "Pohon Bintang tumbuh! Total pohon: " .. d.Trees,
		Color3.fromRGB(160, 255, 200))
end)
task.spawn(function()
	while true do
		task.wait(30)
		for player, d in pairs(data) do
			if d.Trees > 0 then
				d.Shards += d.Trees * 20; sync(player)
			end
		end
	end
end)

Players.PlayerAdded:Connect(function(player)
	local stats = Instance.new("Folder"); stats.Name = "leaderstats"
	for _, name in ipairs({ "Shards", "Creatures", "Trees" }) do
		local v = Instance.new("IntValue"); v.Name = name; v.Parent = stats
	end
	stats.Parent = player
	local d = { Shards = 0, Creatures = {}, Trees = 0, Power = 5 }
	if store then
		local ok, saved = pcall(function()
			return store:GetAsync("p" .. player.UserId) end)
		if ok and type(saved) == "table" then
			d.Shards = saved.Shards or 0
			d.Trees = saved.Trees or 0
			for _, c in ipairs(saved.Creatures or {}) do
				local base
				for _, b in ipairs(CREATURES) do
					if b.Name == c.Name then base = b end
				end
				if base then
					table.insert(d.Creatures,
						{ Name = base.Name, Power = base.Power,
							Color = base.Color })
				end
			end
		end
	end
	-- DataStore tidak menyimpan Color3: strip sebelum save ditangani save()
	data[player] = d
	rebuildFollowers(player)
	newSequence(player)
	notify(player, "Selamat datang di Starfall Garden! Ketuk kristal, lalu injak pad kuning untuk menggambar rasi.",
		Color3.fromRGB(255, 235, 180))
end)
Players.PlayerRemoving:Connect(function(player)
	-- strip Color3 agar bisa disimpan
	local d = data[player]
	if d then
		local clean = { Shards = d.Shards, Trees = d.Trees, Creatures = {} }
		for _, c in ipairs(d.Creatures) do
			table.insert(clean.Creatures,
				{ Name = c.Name, Power = c.Power })
		end
		if store then
			pcall(function()
				store:SetAsync("p" .. player.UserId, clean) end)
		end
	end
	data[player] = nil; followers[player] = nil
end)

local OFFSETS = { Vector3.new(-2.4, 2.2, 3), Vector3.new(2.4, 2.2, 3),
	Vector3.new(-2.4, 2.8, 5.6), Vector3.new(2.4, 2.8, 5.6),
	Vector3.new(0, 3.4, 4.4) }
RunService.Heartbeat:Connect(function()
	local bob = math.sin(os.clock() * 3) * 0.25
	for player, models in pairs(followers) do
		local root = player.Character
			and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			for i, m in ipairs(models) do
				local target = root.CFrame * CFrame.new(OFFSETS[i])
				local pos = target.Position + Vector3.new(0, bob, 0)
				m:PivotTo(CFrame.lookAt(pos,
					pos + root.CFrame.LookVector))
			end
		end
	end
end)
