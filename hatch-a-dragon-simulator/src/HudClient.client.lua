-- Hatch A Dragon Simulator - HudClient (LocalScript, StarterGui)
-- 0.0.10: mata uang + power + versi satu baris kecil di atas kanan,
-- panel Skill Tree Rebirth Point,
-- panel misi mungil, reveal hatch pop. Layar HP lega.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local gui = playerGui:WaitForChild("HatchHud")
local topBar = gui:WaitForChild("TopBar")
local goldLabel = topBar:WaitForChild("GoldLabel")
local gemsLabel = topBar:WaitForChild("GemsLabel")
local rebirthsLabel = topBar:WaitForChild("RebirthsLabel")
local powerLabel = topBar:WaitForChild("PowerLabel")
local notifyLabel = gui:WaitForChild("NotifyLabel")
local missionLabel = gui:WaitForChild("MissionLabel")
local reveal = gui:WaitForChild("HatchReveal")
local revealName = reveal:WaitForChild("RevealName")
local revealRarity = reveal:WaitForChild("RevealRarity")
local revealPower = reveal:WaitForChild("RevealPower")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local notifyRemote = ReplicatedStorage:WaitForChild("Notify")

-- 0.0.53 suara UI orisinal sintesis sendiri (aset milik
-- pengguna, sama dengan server): pop klik, coin reward,
-- hatch, break. Pitch divariasikan per kejadian.
local SOUND_IDS = {
	pop = "rbxassetid://124457035147034",
	coin = "rbxassetid://117283408446470",
	hatch = "rbxassetid://91610728924550",
	breakSound = "rbxassetid://118735439506224",
}
local soundPool = {}
local lastSoundAt = {}
local function playUiSound(name, pitch, volume)
	local now = os.clock()
	if lastSoundAt[name] and now - lastSoundAt[name] < 0.09 then
		return
	end
	lastSoundAt[name] = now
	local sound = soundPool[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "UiSound_" .. name
		sound.SoundId = SOUND_IDS[name]
		sound.Parent = gui
		soundPool[name] = sound
	end
	sound.PlaybackSpeed = pitch or 1
	sound.Volume = volume or 0.35
	sound.TimePosition = 0
	sound:Play()
end

local leaderstats = player:WaitForChild("leaderstats")
local gold = leaderstats:WaitForChild("Gold")
local gems = leaderstats:WaitForChild("Gems")
local rebirths = leaderstats:WaitForChild("Rebirths")

local function formatNumber(value)
	-- %.0f agar angka besar tidak jadi notasi ilmiah (1e+15) yang
	-- merusak pengelompokan ribuan; negatif ditangani terpisah.
	local number = tonumber(value) or 0
	if number ~= number or number == math.huge then
		number = 0
	end
	local sign = number < 0 and "-" or ""
	-- 0.0.25 angka ringkas K/M/B agar bar atas tidak penuh.
	local absNumber = math.abs(number)
	if absNumber >= 1e9 then
		return sign .. string.format("%.2fB", absNumber / 1e9)
	elseif absNumber >= 1e6 then
		return sign .. string.format("%.2fM", absNumber / 1e6)
	elseif absNumber >= 1e5 then
		return sign .. string.format("%.1fK", absNumber / 1e3)
	end
	local text = string.format("%.0f", math.abs(math.floor(number)))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return sign .. (formatted:gsub("^%.", ""))
end

-- Debounce klik transaksi di client: ketuk ganda tidak mengirim
-- pembelian/hatch/upgrade dua kali (server tetap validasi + debounce).
local lastClickAt = {}
local function guardClick(button, seconds, callback)
	button.MouseButton1Click:Connect(function()
		local now = os.clock()
		if lastClickAt[button] and now - lastClickAt[button] < seconds then
			return
		end
		lastClickAt[button] = now
		callback()
	end)
end

-- Label bawaan builder (build_place.py) disesuaikan runtime:
-- teks panjang harus wrap, bukan terpotong/mengecil tak terbaca.
notifyLabel.TextWrapped = true
notifyLabel.ZIndex = 20
-- 0.0.49 popup solid: latar gelap penuh, teks putih stroke gelap.
notifyLabel.BackgroundColor3 = Color3.fromRGB(30, 34, 70)
notifyLabel.BackgroundTransparency = 0
notifyLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
notifyLabel.TextStrokeColor3 = Color3.fromRGB(15, 15, 35)
notifyLabel.TextStrokeTransparency = 0
missionLabel.TextWrapped = true
-- 0.0.51: popup informasi naga hasil hatch SOLID terbaca.
-- Pemilik: masih transparan tidak terlihat. Paksa latar frame dan
-- label gelap penuh (transparansi 0), teks putih stroke gelap,
-- ZIndex di atas panel lain.
reveal.BackgroundColor3 = Color3.fromRGB(24, 28, 62)
reveal.BackgroundTransparency = 0
reveal.ZIndex = 45
for _, label in ipairs({ revealName, revealRarity, revealPower }) do
	label.BackgroundColor3 = Color3.fromRGB(38, 44, 88)
	label.BackgroundTransparency = 0
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeColor3 = Color3.fromRGB(15, 15, 35)
	label.TextStrokeTransparency = 0
	label.ZIndex = 46
	local labelStroke = label:FindFirstChildOfClass("UIStroke")
	if labelStroke then
		labelStroke.Color = Color3.fromRGB(255, 215, 80)
		labelStroke.Thickness = 2
	end
end
local versionLabel = topBar:FindFirstChild("VersionLabel")
if versionLabel then
	versionLabel.Text = "v0.0.51"
end

-- 0.0.19 indikator session lock: hijau = data terkunci aman di
-- sesi ini, merah = sesi tidak disimpan (lock sesi lain/gagal).
local lockLabel = Instance.new("TextLabel")
lockLabel.Name = "SessionLockLabel"
lockLabel.AnchorPoint = Vector2.new(1, 0)
lockLabel.Position = UDim2.new(1, -8, 0, 27)
lockLabel.Size = UDim2.new(0, 150, 0, 18)
lockLabel.BackgroundTransparency = 0.35
lockLabel.BackgroundColor3 = Color3.fromRGB(38, 42, 74)
lockLabel.Font = Enum.Font.FredokaOne
lockLabel.TextSize = 12
lockLabel.Text = "🔒 Data aman"
lockLabel.TextColor3 = Color3.fromRGB(140, 255, 170)
lockLabel.ZIndex = 6
lockLabel.Parent = gui
local lockCorner = Instance.new("UICorner")
lockCorner.CornerRadius = UDim.new(0, 8)
lockCorner.Parent = lockLabel
local function refreshLock()
	local state = player:GetAttribute("SessionLockState")
	if state == "locked" then
		lockLabel.Text = "🔒 Data aman"
		lockLabel.TextColor3 = Color3.fromRGB(140, 255, 170)
	elseif state == "unsaved" then
		lockLabel.Text = "⚠ Sesi tidak disimpan"
		lockLabel.TextColor3 = Color3.fromRGB(255, 150, 150)
	else
		lockLabel.Text = "… Memuat data"
		lockLabel.TextColor3 = Color3.fromRGB(255, 230, 160)
	end
end
player:GetAttributeChangedSignal("SessionLockState"):Connect(refreshLock)
refreshLock()

-- 0.0.20: label teks tombol kanan sebagai TextLabel terpisah di
-- bawah tombol (ikon emoji di atasnya tampil sebagai gumpalan dan
-- teks di dalam tombol terpotong di HP pemilik).
-- 0.0.31 poles tombol kanan manual (Toko/Skill): gradien + membal.
local function polishSideButton(button)
	local color = button.BackgroundColor3
	-- 0.0.40: TANPA UIGradient di TextButton (gradien mewarnai
	-- teks sewarna tombol -> label tak terlihat di screenshot).
	local baseSize, basePos = button.Size, button.Position
	button.MouseButton1Down:Connect(function()
		TweenService
			:Create(button, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = UDim2.new(0, baseSize.X.Offset - 6, 0, baseSize.Y.Offset - 4),
				Position = UDim2.new(1, basePos.X.Offset + 3, 0.5, basePos.Y.Offset + 2),
			})
			:Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(
			button,
			TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = baseSize, Position = basePos }
		):Play()
	end)
end

local function addButtonCaption(button, text)
	-- 0.0.35: label DI DALAM tombol, putih tebal stroke gelap
	-- penuh, ukuran 18. Dulu fitToScreen menyusutkan tombol jadi
	-- kotak 44-58px dengan teks 11-14px putih tanpa stroke di
	-- atas warna terang -> tulisan tidak terlihat di HP.
	-- 0.0.45: label TextLabel terpisah di atas tombol. Teks bawaan
	-- TextButton + UIStroke putih tebal 4px membuat huruf menyatu
	-- jadi gumpalan putih tak terbaca di HP (screenshot pemilik).
	button.Text = ""
	button.AutoButtonColor = true
	local caption = button:FindFirstChild("Caption")
	if not caption then
		caption = Instance.new("TextLabel")
		caption.Name = "Caption"
		caption.Size = UDim2.new(1, 0, 1, 0)
		caption.BackgroundTransparency = 1
		caption.Active = false
		caption.Parent = button
	end
	caption.Text = text
	caption.Font = Enum.Font.FredokaOne
	caption.TextSize = 20
	caption.TextColor3 = Color3.fromRGB(255, 255, 255)
	caption.TextStrokeColor3 = Color3.fromRGB(25, 25, 45)
	caption.TextStrokeTransparency = 0.25
	caption.TextWrapped = false
	-- 0.0.47: caption WAJIB di atas badan tombol. Toko/Skill
	-- memanggil fungsi ini SEBELUM tombol diberi ZIndex 10,
	-- sehingga caption lama ZIndex 3 tertutup tombol ZIndex 10
	-- dan tombol tampil kosong oranye/biru (screenshot pemilik
	-- 2026-12-16), sedangkan Naga/Telur/Rebirth urutannya benar.
	caption.ZIndex = math.max(button.ZIndex + 2, 20)
	return button
end

local function refresh()
	goldLabel.Text = "   " .. formatNumber(gold.Value)
	gemsLabel.Text = "   " .. formatNumber(gems.Value)
	rebirthsLabel.Text = "   " .. formatNumber(rebirths.Value)
	local power = player:GetAttribute("DragonPower") or 0
	local count = player:GetAttribute("DragonCount") or 0
	local equipped = player:GetAttribute("EquippedDragonCount") or 0
	local multiplier = player:GetAttribute("GoldMultiplier") or 1
	powerLabel.Text = "⚔" .. formatNumber(power)

	-- Panel misi: tujuan berikutnya selalu jelas.
	local info = "🐲"
		.. equipped
		.. "/"
		.. (player:GetAttribute("EquipLimit") or Config.MaxEquippedDragons)
		.. " (total "
		.. count
		.. ") Gold x"
		.. string.format("%.2f", multiplier):gsub("0+$", ""):gsub("%.$", "")
		.. " ♻"
		.. (player:GetAttribute("RebirthPoints") or 0)
		.. "pt"
	local firstEggCost = Config.HatchCostForMap(Config.GetMap(1))
	local map2Cost = Config.UnlockCostForMap(Config.GetMap(2))
	if count <= 1 and gold.Value < firstEggCost then
		missionLabel.Text = "★ Lawan minion: "
			.. formatNumber(gold.Value)
			.. "/"
			.. formatNumber(firstEggCost)
			.. " Gold\n"
			.. info
	elseif count <= 1 then
		missionLabel.Text = "★ Tetaskan telur di stand pink!\n" .. info
	elseif gold.Value < map2Cost then
		missionLabel.Text = "★ Buka Map 2: "
			.. formatNumber(gold.Value)
			.. "/"
			.. formatNumber(map2Cost)
			.. "\n"
			.. info
	elseif rebirths.Value < 1 then
		missionLabel.Text = "★ Rebirth: "
			.. formatNumber(Config.RebirthCostForCount(rebirths.Value))
			.. " Gold\n"
			.. info
	else
		missionLabel.Text = "★ Kejar Secret & Map 6!\n" .. info
	end
end

-- 0.0.53 VFX currency: label +N melayang ke bar atas + bunyi
-- coin + pill membal saat Gold/Gems bertambah (reward).
local prevCurrency = { Gold = gold.Value, Gems = gems.Value }
local function currencyFly(kind, delta)
	if delta <= 0 then
		return
	end
	playUiSound("coin", kind == "Gems" and 1.35 or 1.05, 0.30)
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.new(0.5, kind == "Gems" and 60 or -60, 0.62, 0)
	label.Size = UDim2.new(0, 170, 0, 34)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 24
	label.Text = "+" .. formatNumber(delta) .. (kind == "Gems" and " ◆" or " Gold")
	label.TextColor3 = kind == "Gems" and Color3.fromRGB(120, 230, 255)
		or Color3.fromRGB(255, 225, 120)
	label.TextStrokeColor3 = Color3.fromRGB(40, 30, 10)
	label.TextStrokeTransparency = 0.25
	label.ZIndex = 43
	label.Parent = gui
	TweenService
		:Create(label, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(1, kind == "Gems" and -130 or -230, 0, 16),
			TextTransparency = 0.15,
		})
		:Play()
	task.delay(1.0, function()
		label:Destroy()
	end)
	local pill = kind == "Gems" and gemsLabel or goldLabel
	local scale = pill:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = pill
	end
	scale.Scale = 1.22
	TweenService:Create(
		scale,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end
gold.Changed:Connect(function(value)
	currencyFly("Gold", value - prevCurrency.Gold)
	prevCurrency.Gold = value
	refresh()
end)
gems.Changed:Connect(function(value)
	currencyFly("Gems", value - prevCurrency.Gems)
	prevCurrency.Gems = value
	refresh()
end)
rebirths.Changed:Connect(refresh)
player:GetAttributeChangedSignal("DragonPower"):Connect(refresh)
player:GetAttributeChangedSignal("DragonCount"):Connect(refresh)
player:GetAttributeChangedSignal("EquippedDragonCount"):Connect(refresh)
player:GetAttributeChangedSignal("GoldMultiplier"):Connect(refresh)
player:GetAttributeChangedSignal("RebirthPoints"):Connect(refresh)
refresh()

local notifyToken = 0
local revealToken = 0
-- 0.0.39 reveal hatch 1-3 telur diantrekan satu-satu.
local revealQueue = {}
local revealBusy = false

local function displayReveal(dragonName, rarityName, power, color)
	revealToken += 1
	local token = revealToken
	revealName.Text = tostring(dragonName)
	revealRarity.Text = "★ " .. tostring(rarityName) .. " ★"
	revealPower.Text = "Power +" .. formatNumber(tonumber(power) or 0)
	if typeof(color) == "Color3" then
		revealRarity.TextColor3 = color
		local stroke = reveal:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = color
		end
	end
	reveal.BackgroundTransparency = 0 -- 0.0.51 solid
	reveal.Visible = true
	-- 0.0.52 hatching light + gesture kemenangan pemain.
	player:SetAttribute("HatchCelebrateAt", os.clock())
	playUiSound("hatch", 1, 0.5)
	local flash = Instance.new("Frame")
	flash.AnchorPoint = Vector2.new(0.5, 0.5)
	flash.Position = UDim2.new(0.5, 0, 0.42, 0)
	flash.Size = UDim2.new(0, 60, 0, 60)
	flash.BackgroundColor3 = typeof(color) == "Color3" and color or Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 0.25
	flash.BorderSizePixel = 0
	flash.ZIndex = 44
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = flash
	flash.Parent = gui
	TweenService
		:Create(flash, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(0, 560, 0, 560),
			BackgroundTransparency = 1,
		})
		:Play()
	task.delay(0.75, function()
		flash:Destroy()
	end)
	-- Animasi pop: membesar dari kecil dengan pantulan.
	reveal.Size = UDim2.new(0, 200, 0, 76)
	local tween = TweenService:Create(
		reveal,
		TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.new(0, 380, 0, 144) }
	)
	tween:Play()
	task.delay(2.6, function()
		if revealToken == token then
			reveal.Visible = false
		end
	end)
end

local function showReveal(dragonName, rarityName, power, color)
	table.insert(revealQueue, { dragonName, rarityName, power, color })
	if revealBusy then
		return
	end
	revealBusy = true
	task.spawn(function()
		while #revealQueue > 0 do
			local item = table.remove(revealQueue, 1)
			displayReveal(item[1], item[2], item[3], item[4])
			task.wait(2.7)
		end
		revealBusy = false
	end)
end

-- 0.0.39 animasi telur retak di klien: 1-3 telur bergoyang,
-- garis retak muncul bertahap, kilatan, lalu menghilang sebelum
-- reveal naga tampil. Murni visual lokal, hemat (frame UI).
local crackFrame = Instance.new("Frame")
crackFrame.Name = "HatchCrackAnim"
crackFrame.AnchorPoint = Vector2.new(0.5, 0.5)
crackFrame.Position = UDim2.new(0.5, 0, 0.42, 0)
crackFrame.Size = UDim2.new(0, 330, 0, 170)
crackFrame.BackgroundTransparency = 1
crackFrame.Visible = false
crackFrame.ZIndex = 19
crackFrame.Parent = gui
local crackToken = 0
local function playHatchCrack(count, isGold)
	crackToken += 1
	local token = crackToken
	for _, child in ipairs(crackFrame:GetChildren()) do
		child:Destroy()
	end
	local eggs = {}
	local total = math.clamp(math.floor(tonumber(count) or 1), 1, 3)
	for index = 1, total do
		local egg = Instance.new("Frame")
		egg.Name = "CrackingEgg" .. index
		egg.AnchorPoint = Vector2.new(0.5, 0.5)
		egg.Position = UDim2.new(0.5, (index - (total + 1) / 2) * 104, 0.5, 0)
		egg.Size = UDim2.new(0, 76, 0, 104)
		egg.BackgroundColor3 = isGold and Config.GoldColor or Color3.fromRGB(255, 183, 213)
		egg.BorderSizePixel = 0
		egg.ZIndex = 19
		egg.Parent = crackFrame
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = egg
		local stroke = Instance.new("UIStroke")
		stroke.Color = isGold and Config.GoldWingColor or Color3.fromRGB(255, 255, 255)
		stroke.Thickness = 3
		stroke.Parent = egg
		for spotIndex, spotPos in ipairs({
			{ 0.32, 0.3 },
			{ 0.68, 0.52 },
			{ 0.42, 0.74 },
		}) do
			local spot = Instance.new("Frame")
			spot.AnchorPoint = Vector2.new(0.5, 0.5)
			spot.Position = UDim2.new(spotPos[1], 0, spotPos[2], 0)
			spot.Size = UDim2.new(0, 16, 0, 12)
			spot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			spot.BackgroundTransparency = 0.25
			spot.BorderSizePixel = 0
			spot.ZIndex = 20
			spot.Parent = egg
			local spotCorner = Instance.new("UICorner")
			spotCorner.CornerRadius = UDim.new(0.5, 0)
			spotCorner.Parent = spot
		end
		if isGold then
			local crown = Instance.new("TextLabel")
			crown.AnchorPoint = Vector2.new(0.5, 1)
			crown.Position = UDim2.new(0.5, 0, 0, 6)
			crown.Size = UDim2.new(0, 44, 0, 26)
			crown.BackgroundTransparency = 1
			crown.Font = Enum.Font.FredokaOne
			crown.TextSize = 24
			crown.Text = "♛"
			crown.TextColor3 = Config.GoldWingColor
			crown.ZIndex = 21
			crown.Parent = egg
		end
		local cracks = {}
		for crackIndex = 1, 3 do
			local line = Instance.new("Frame")
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Position = UDim2.new(0.5, 0, 0.28 + crackIndex * 0.18, 0)
			line.Size = UDim2.new(0, 58, 0, 4)
			line.Rotation = crackIndex % 2 == 0 and 24 or -24
			line.BackgroundColor3 = Color3.fromRGB(70, 50, 80)
			line.BorderSizePixel = 0
			line.Visible = false
			line.ZIndex = 21
			line.Parent = egg
			table.insert(cracks, line)
		end
		table.insert(eggs, { Egg = egg, Cracks = cracks })
	end
	crackFrame.Visible = true
	playUiSound("breakSound", 0.8, 0.35)
	-- 0.0.53 energi berkumpul: cincin cahaya menyusut ke telur.
	local ring = Instance.new("Frame")
	ring.Name = "HatchEnergyRing"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.new(0.5, 0, 0.5, 0)
	ring.Size = UDim2.new(0, 330, 0, 330)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 18
	ring.Parent = crackFrame
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = isGold and Config.GoldWingColor or Color3.fromRGB(255, 190, 230)
	ringStroke.Thickness = 5
	ringStroke.Transparency = 0.15
	ringStroke.Parent = ring
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(1, 0)
	ringCorner.Parent = ring
	TweenService:Create(
		ring,
		TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Size = UDim2.new(0, 120, 0, 120) }
	):Play()
	task.spawn(function()
		for step = 1, 12 do
			if crackToken ~= token then
				return
			end
			for index, entry in ipairs(eggs) do
				entry.Egg.Rotation = math.sin(step * 1.7 + index) * step * 1.6
				entry.Egg.Position = UDim2.new(
					0.5,
					(index - (total + 1) / 2) * 104,
					0.5,
					-math.abs(math.sin(step + index)) * step * 0.7
				)
				if step >= 6 then
					local shown = math.min(3, step - 5)
					for crackIndex = 1, shown do
						entry.Cracks[crackIndex].Visible = true
					end
				end
			end
			task.wait(0.08)
		end
		-- Kilatan retak penuh, cangkang terbelah dua, lalu hilang.
		playUiSound("breakSound", 1.15, 0.45)
		for _, entry in ipairs(eggs) do
			for _, dir in ipairs({ -1, 1 }) do
				local shell = Instance.new("Frame")
				shell.AnchorPoint = Vector2.new(0.5, 0.5)
				shell.Position = entry.Egg.Position
				shell.Size = UDim2.new(0, 38, 0, 92)
				shell.BackgroundColor3 = entry.Egg.BackgroundColor3
				shell.BorderSizePixel = 0
				shell.Rotation = dir * 18
				shell.ZIndex = 22
				shell.Parent = crackFrame
				local shellCorner = Instance.new("UICorner")
				shellCorner.CornerRadius = UDim.new(0.5, 0)
				shellCorner.Parent = shell
				TweenService:Create(
					shell,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{
						Position = entry.Egg.Position + UDim2.new(0, dir * 86, 0, 46),
						Rotation = dir * 95,
						BackgroundTransparency = 1,
					}
				):Play()
			end
			entry.Egg.BackgroundColor3 = Color3.fromRGB(255, 250, 220)
			TweenService:Create(
				entry.Egg,
				TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Size = UDim2.new(0, 104, 0, 132), BackgroundTransparency = 1 }
			):Play()
		end
		task.wait(0.3)
		if crackToken == token then
			crackFrame.Visible = false
		end
	end)
end

local function showNotify(message, color)
	notifyToken += 1
	local token = notifyToken
	notifyLabel.Text = tostring(message)
	if typeof(color) == "Color3" then
		notifyLabel.TextColor3 = color
	else
		notifyLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	end
	notifyLabel.Visible = true
	task.delay(4, function()
		if notifyToken == token then
			notifyLabel.Visible = false
		end
	end)
end

notifyRemote.OnClientEvent:Connect(
	function(message, color, kind, dragonName, rarityName, power, extra)
		if kind == "hatchAnim" then
			playHatchCrack(dragonName, extra == true)
			return
		end
		if kind == "portal" then
			-- 0.0.53 VFX portal/teleport: cincin mengembang + whoosh.
			playUiSound("pop", 0.55, 0.5)
			local ring = Instance.new("Frame")
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.new(0.5, 0, 0.5, 0)
			ring.Size = UDim2.new(0, 80, 0, 80)
			ring.BackgroundTransparency = 1
			ring.ZIndex = 42
			ring.Parent = gui
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(150, 220, 255)
			stroke.Thickness = 7
			stroke.Parent = ring
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = ring
			TweenService:Create(
				ring,
				TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = UDim2.new(0, 620, 0, 620) }
			):Play()
			TweenService:Create(stroke, TweenInfo.new(0.65), { Transparency = 1 }):Play()
			task.delay(0.7, function()
				ring:Destroy()
			end)
			if message and message ~= "" then
				showNotify(message, color)
			end
			return
		end
		if kind == "hatch" then
			showReveal(dragonName, rarityName, power, extra == true and Config.GoldColor or color)
			return
		end
		showNotify(message, color)
	end
)

-- ScrollingFrame panel: isi panel bisa digeser di layar pendek,
-- tombol tetap >=44px, tidak dipaksa mengecil/terpotong.
local function panelScroll(panel, topOffset, bottomReserve)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "PanelScroll"
	scroll.Size = UDim2.new(1, -8, 1, -(topOffset + bottomReserve))
	scroll.Position = UDim2.new(0, 4, 0, topOffset)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.Parent = panel
	return scroll
end

-- ===== Toko Gems 0.0.4: tombol kecil + panel, server yang validasi =====
local shopRemote = ReplicatedStorage:WaitForChild("GemShop")
local shopButton = Instance.new("TextButton")
shopButton.Name = "ShopButton"
shopButton.Size = UDim2.new(0, 104, 0, 46)
shopButton.Position = UDim2.new(1, -112, 0.5, -46)
shopButton.BackgroundColor3 = Color3.fromRGB(250, 150, 45)
shopButton.TextColor3 = Color3.fromRGB(255, 255, 255)
shopButton.Font = Enum.Font.FredokaOne
shopButton.TextSize = 18
shopButton.Text = "Toko"
addButtonCaption(shopButton, "Toko")
shopButton.TextWrapped = true
shopButton.ZIndex = 10
shopButton.Parent = gui
local shopCorner = Instance.new("UICorner")
shopCorner.CornerRadius = UDim.new(0, 23)
shopCorner.Parent = shopButton
local shopStroke = Instance.new("UIStroke")
shopStroke.Color = Color3.fromRGB(255, 255, 255)
shopStroke.Thickness = 3
shopStroke.Thickness = 2.5
shopStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
shopStroke.Parent = shopButton
polishSideButton(shopButton)

local shopPanel = Instance.new("Frame")
shopPanel.Name = "ShopPanel"
shopPanel.Size = UDim2.new(0, 238, 0, 282)
shopPanel.Position = UDim2.new(1, -384, 1, -332)
shopPanel.BackgroundColor3 = Color3.fromRGB(30, 34, 70)
shopPanel.BackgroundTransparency = 0 -- 0.0.49 solid
shopPanel.Visible = false
shopPanel.ZIndex = 15
shopPanel.Parent = gui
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 14)
panelCorner.Parent = shopPanel

local shopTitle = Instance.new("TextLabel")
shopTitle.Size = UDim2.new(1, 0, 0, 34)
shopTitle.BackgroundTransparency = 1
shopTitle.Font = Enum.Font.FredokaOne
shopTitle.TextSize = 20
shopTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
shopTitle.Text = "TOKO GEMS (plaza)"
shopTitle.Parent = shopPanel
local shopScroll = panelScroll(shopPanel, 52, 32)
local shopButtons = {}

local shopItems = {
	{ "BuyPotion", "Potion Luck — 25 Gems" },
	{ "UsePotion", "Pakai Potion (Luck x2, 15 mnt)" },
	{ "BuySlot", "Slot Naga +1 — 150/300/600" },
	{ "BuyAutoHatch", "Hatch Otomatis — 200 Gems" },
	{ "BuyTrail", "Trail Pelangi — 100 Gems" },
}
for index, item in ipairs(shopItems) do
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, -12, 0, 54)
	button.Position = UDim2.new(0, 6, 0, (index - 1) * 60)
	button.BackgroundColor3 = Color3.fromRGB(64, 76, 170)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextWrapped = true
	button.Text = item[2]
	button.Parent = shopScroll
	shopButtons[item[1]] = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	guardClick(button, 0.6, function()
		shopRemote:FireServer(item[1])
	end)
end
local stockLabel = Instance.new("TextLabel")
stockLabel.Size = UDim2.new(1, -20, 0, 26)
stockLabel.Position = UDim2.new(0, 10, 1, -30)
stockLabel.BackgroundTransparency = 1
stockLabel.Font = Enum.Font.GothamBold
stockLabel.TextSize = 16
stockLabel.TextColor3 = Color3.fromRGB(210, 225, 255)
stockLabel.TextWrapped = true
stockLabel.Parent = shopPanel
local function refreshStock()
	local owned = player:GetAttribute("AutoHatchOwned") == true
	local autoOn = player:GetAttribute("AutoHatch") == true
	stockLabel.Text = "Potion: "
		.. (player:GetAttribute("LuckPotions") or 0)
		.. " | Slot +"
		.. (player:GetAttribute("ExtraSlots") or 0)
		.. " | Auto: "
		.. (autoOn and "ON" or "OFF")
	if shopButtons.BuyAutoHatch then
		shopButtons.BuyAutoHatch.Text = owned
				and ("Hatch Otomatis: " .. (autoOn and "ON" or "OFF") .. " (ketuk toggle, gratis)")
			or "Hatch Otomatis — 200 Gems"
	end
end
player:GetAttributeChangedSignal("LuckPotions"):Connect(refreshStock)
player:GetAttributeChangedSignal("ExtraSlots"):Connect(refreshStock)
player:GetAttributeChangedSignal("AutoHatch"):Connect(refreshStock)
player:GetAttributeChangedSignal("AutoHatchOwned"):Connect(refreshStock)
refreshStock()

-- ===== Skill Tree 0.0.10: Rebirth Point, bonus berbatas =====
local skillRemote = ReplicatedStorage:WaitForChild("SkillTree")
local skillButton = Instance.new("TextButton")
skillButton.Name = "SkillButton"
skillButton.Size = UDim2.new(0, 104, 0, 46)
skillButton.Position = UDim2.new(1, -112, 0.5, 6)
skillButton.BackgroundColor3 = Color3.fromRGB(55, 150, 250)
skillButton.TextColor3 = Color3.fromRGB(255, 255, 255)
skillButton.Font = Enum.Font.FredokaOne
skillButton.TextSize = 18
skillButton.Text = "Skill"
addButtonCaption(skillButton, "Skill")
skillButton.TextWrapped = true
skillButton.ZIndex = 10
skillButton.Parent = gui
local skillCorner = Instance.new("UICorner")
skillCorner.CornerRadius = UDim.new(0, 23)
skillCorner.Parent = skillButton
local skillStroke = Instance.new("UIStroke")
skillStroke.Color = Color3.fromRGB(255, 255, 255)
skillStroke.Thickness = 3
skillStroke.Thickness = 2.5
skillStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
skillStroke.Parent = skillButton
polishSideButton(skillButton)

local skillPanel = Instance.new("Frame")
skillPanel.Name = "SkillPanel"
skillPanel.Size = UDim2.new(0, 254, 0, 352)
skillPanel.Position = UDim2.new(1, -400, 1, -402)
skillPanel.BackgroundColor3 = Color3.fromRGB(30, 34, 70)
skillPanel.BackgroundTransparency = 0 -- 0.0.49 solid
skillPanel.Visible = false
skillPanel.ZIndex = 15
skillPanel.Parent = gui
local skillPanelCorner = Instance.new("UICorner")
skillPanelCorner.CornerRadius = UDim.new(0, 14)
skillPanelCorner.Parent = skillPanel

local skillTitle = Instance.new("TextLabel")
skillTitle.Size = UDim2.new(1, 0, 0, 30)
skillTitle.BackgroundTransparency = 1
skillTitle.Font = Enum.Font.FredokaOne
skillTitle.TextSize = 20
skillTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
skillTitle.Text = "SKILL TREE"
skillTitle.Parent = skillPanel

local pointsLabel = Instance.new("TextLabel")
pointsLabel.Size = UDim2.new(1, -16, 0, 22)
pointsLabel.Position = UDim2.new(0, 8, 0, 28)
pointsLabel.BackgroundTransparency = 1
pointsLabel.Font = Enum.Font.GothamBold
pointsLabel.TextSize = 16
pointsLabel.TextColor3 = Color3.fromRGB(150, 255, 220)
pointsLabel.TextWrapped = true
pointsLabel.Parent = skillPanel
local skillScroll = panelScroll(skillPanel, 56, 62)

local skillRows = {}
for index, skill in ipairs(Config.SkillTree) do
	local button = Instance.new("TextButton")
	button.Name = "Skill_" .. skill.Id
	button.Size = UDim2.new(1, -12, 0, 66)
	button.Position = UDim2.new(0, 6, 0, (index - 1) * 71)
	button.BackgroundColor3 = Color3.fromRGB(44, 92, 158)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextWrapped = true
	button.Parent = skillScroll
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	guardClick(button, 0.5, function()
		skillRemote:FireServer(skill.Id)
	end)
	skillRows[skill.Id] = button
end

local totalsLabel = Instance.new("TextLabel")
totalsLabel.Size = UDim2.new(1, -16, 0, 54)
totalsLabel.Position = UDim2.new(0, 8, 1, -58)
totalsLabel.BackgroundTransparency = 1
totalsLabel.Font = Enum.Font.GothamBold
totalsLabel.TextSize = 16
totalsLabel.TextWrapped = true
totalsLabel.TextColor3 = Color3.fromRGB(210, 225, 255)
totalsLabel.Parent = skillPanel

local function refreshSkills()
	local points = player:GetAttribute("RebirthPoints") or 0
	pointsLabel.Text = "Rebirth Point: " .. points
	local totals = {}
	for _, skill in ipairs(Config.SkillTree) do
		local level = player:GetAttribute("Skill_" .. skill.Id) or 0
		local bonus = Config.SkillBonus(skill.Id, level)
		local cost = Config.SkillUpgradeCost(skill.Id, level)
		local nextPercent = Config.SkillNextLevelPercent(skill.Id, level)
		local button = skillRows[skill.Id]
		button.Text = skill.Icon
			.. " "
			.. skill.Name
			.. "  Lv "
			.. level
			.. "/"
			.. skill.MaxLevel
			.. "  (+"
			.. math.floor(bonus * 100 + 0.5)
			.. "%)\n"
			.. skill.Desc
			.. (
				cost and ("  |  Naik +" .. nextPercent .. "% · Biaya " .. cost .. " pt")
				or "  |  MAKS"
			)
		button.BackgroundColor3 = cost
				and (points >= cost and Color3.fromRGB(30, 132, 92) or Color3.fromRGB(44, 92, 158))
			or Color3.fromRGB(150, 112, 28)
		table.insert(totals, skill.Name .. " +" .. math.floor(bonus * 100 + 0.5) .. "%")
	end
	totalsLabel.Text = "Total: " .. table.concat(totals, " · ")
end
player:GetAttributeChangedSignal("RebirthPoints"):Connect(refreshSkills)
for _, skill in ipairs(Config.SkillTree) do
	player:GetAttributeChangedSignal("Skill_" .. skill.Id):Connect(refreshSkills)
end
refreshSkills()

-- ===== UI 0.0.14: tombol besar berikon sisi kanan (mockup orisinal
-- 0.0.13 diterapkan penuh): Naga, Telur, Toko, Skill, Rebirth. =====
local hatchRemote = ReplicatedStorage:WaitForChild("HatchEgg")
local rebirthRemote = ReplicatedStorage:WaitForChild("RequestRebirth")

local function sideButton(name, text, color, yOffset)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(0, 104, 0, 46)
	button.Position = UDim2.new(1, -112, 0.5, yOffset)
	button.BackgroundColor3 = color
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 18
	button.TextStrokeColor3 = Color3.fromRGB(25, 25, 45)
	button.TextStrokeTransparency = 0
	button.TextWrapped = false
	button.Text = text
	button.ZIndex = 10
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 23)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 2.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	-- 0.0.31 gradien tebal + efek membal saat disentuh.
	-- 0.0.40: TANPA UIGradient di TextButton (gradien mewarnai
	-- teks sewarna tombol -> label tak terlihat di screenshot).
	local baseSize, basePos = button.Size, button.Position
	button.MouseButton1Down:Connect(function()
		TweenService
			:Create(button, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = UDim2.new(0, baseSize.X.Offset - 6, 0, baseSize.Y.Offset - 4),
				Position = UDim2.new(1, basePos.X.Offset + 3, 0.5, basePos.Y.Offset + 2),
			})
			:Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(
			button,
			TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = baseSize, Position = basePos }
		):Play()
	end)
	return button
end

local function sidePanel(name, height)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.Size = UDim2.new(0, 254, 0, height)
	panel.Position = UDim2.new(1, -400, 0.5, -height / 2)
	panel.BackgroundColor3 = Color3.fromRGB(30, 34, 70)
	panel.BackgroundTransparency = 0 -- 0.0.49 solid
	panel.Visible = false
	panel.ZIndex = 15 -- 0.0.35: panel di atas kolom tombol kanan
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = panel
	return panel
end

local function panelTitle(panel, text)
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 32)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 20
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Text = text
	title.Parent = panel
	return title
end

local dragonButton = sideButton("DragonButton", "Naga", Color3.fromRGB(165, 85, 245), -150)
addButtonCaption(dragonButton, "Naga")
-- 0.0.51: menu Telur kanan DIHAPUS (pemilik). Hatch dipilih
-- dengan mengetuk telur naga fisik di map; panel telur di bawah
-- hanya muncul dari klik telur itu (remote OpenEggHatch).
local rebirthButton = sideButton("RebirthButton", "Rebirth", Color3.fromRGB(245, 85, 120), 58)
addButtonCaption(rebirthButton, "Rebirth")

local dragonPanel = sidePanel("DragonPanel", 360)
panelTitle(dragonPanel, "NAGA BERTARUNG")
local dragonHeader = Instance.new("TextLabel")
dragonHeader.Name = "DragonEquipHeader"
dragonHeader.Size = UDim2.new(1, -16, 0, 36)
dragonHeader.Position = UDim2.new(0, 8, 0, 32)
dragonHeader.BackgroundTransparency = 1
dragonHeader.Font = Enum.Font.GothamBold
dragonHeader.TextSize = 16
dragonHeader.TextColor3 = Color3.fromRGB(255, 255, 255)
dragonHeader.TextStrokeColor3 = Color3.fromRGB(15, 15, 35)
dragonHeader.TextStrokeTransparency = 0
dragonHeader.TextWrapped = true
dragonHeader.Text = "Ketuk naga untuk pasang/lepas"
dragonHeader.ZIndex = 35
dragonHeader.Parent = dragonPanel
local dragonScroll = panelScroll(dragonPanel, 72, 6)
local dragonCollectionRemote = ReplicatedStorage:WaitForChild("DragonCollection")
local dragonEquipRemote = ReplicatedStorage:WaitForChild("DragonEquipToggle")
local refreshDragonsBusy = false

local function dragonRowButton(text, y, color, onClick)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, -12, 0, 54)
	button.Position = UDim2.new(0, 6, 0, y)
	button.BackgroundColor3 = color
	button.BackgroundTransparency = 0
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextStrokeColor3 = Color3.fromRGB(15, 15, 35)
	button.TextStrokeTransparency = 0
	button.TextWrapped = true
	button.Text = text
	button.ZIndex = 35
	button.Parent = dragonScroll
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	guardClick(button, 0.4, onClick)
	return button
end

local function refreshDragons()
	if refreshDragonsBusy then
		return
	end
	refreshDragonsBusy = true
	task.spawn(function()
		local ok, result = pcall(function()
			return dragonCollectionRemote:InvokeServer()
		end)
		refreshDragonsBusy = false
		if not ok or type(result) ~= "table" or type(result.Dragons) ~= "table" then
			dragonHeader.Text = "Koleksi belum termuat, tutup lalu buka lagi."
			return
		end
		for _, child in ipairs(dragonScroll:GetChildren()) do
			child:Destroy()
		end
		local equipped = tonumber(result.EquippedCount) or 0
		local limit = tonumber(result.EquipLimit) or Config.MaxEquippedDragons
		dragonHeader.Text = "Terpasang "
			.. equipped
			.. "/"
			.. limit
			.. " · "
			.. (result.Manual and "pilihanmu" or "otomatis terkuat")
			.. "\nKetuk naga untuk pasang/lepas"
		dragonRowButton(
			result.Manual and "↻ Pakai Terkuat Otomatis" or "★ Terkuat Otomatis (aktif)",
			0,
			result.Manual and Color3.fromRGB(64, 76, 170) or Color3.fromRGB(30, 132, 92),
			function()
				dragonEquipRemote:FireServer("AUTO")
				task.delay(0.45, refreshDragons)
			end
		)
		for index, dragon in ipairs(result.Dragons) do
			local rarityText = tostring(dragon.Rarity)
			if dragon.Rarity == "God" and dragon.GodVariant then
				rarityText = "God " .. tostring(dragon.GodVariant)
			end
			local color = dragon.Equipped and Color3.fromRGB(30, 132, 92)
				or (
					dragon.Rarity == "God" and Color3.fromRGB(150, 105, 25)
					or Color3.fromRGB(52, 62, 130)
				)
			dragonRowButton(
				(dragon.Equipped and "★ TERPASANG · " or "☆ Pasang · ")
					.. tostring(dragon.Name)
					.. (dragon.Gold and " ★GOLD" or "")
					.. "\n["
					.. rarityText
					.. " · Map "
					.. tostring(dragon.MapId)
					.. "] ⚔"
					.. formatNumber(tonumber(dragon.Power) or 0),
				index * 60,
				color,
				function()
					dragonEquipRemote:FireServer(dragon.Id)
					task.delay(0.45, refreshDragons)
				end
			)
		end
	end)
end
player:GetAttributeChangedSignal("DragonCount"):Connect(function()
	if dragonPanel.Visible then
		refreshDragons()
	end
end)
player:GetAttributeChangedSignal("EquippedDragonCount"):Connect(function()
	if dragonPanel.Visible then
		refreshDragons()
	end
end)

local eggPanel = sidePanel("EggPanel", 400)
local eggTitle = panelTitle(eggPanel, "TELUR MAP 1")
-- 0.0.51: panel ini HANYA dibuka dengan mengetuk telur naga di
-- map. Pilihan sesuai instruksi pemilik: hatch 1/2/3 sekarang,
-- 5/10/Max terkunci update berikutnya, telur GOLD 8x harga normal
-- berisi naga emas power x1,5-1,7.
local selectedEggMap = 1
local eggSubtitle = Instance.new("TextLabel")
eggSubtitle.Name = "EggSubtitle"
eggSubtitle.Size = UDim2.new(1, -16, 0, 44)
eggSubtitle.Position = UDim2.new(0, 8, 0, 32)
eggSubtitle.BackgroundTransparency = 1
eggSubtitle.Font = Enum.Font.GothamBold
eggSubtitle.TextSize = 16
eggSubtitle.TextColor3 = Color3.fromRGB(255, 255, 255)
eggSubtitle.TextStrokeColor3 = Color3.fromRGB(15, 15, 35)
eggSubtitle.TextStrokeTransparency = 0
eggSubtitle.TextWrapped = true
eggSubtitle.ZIndex = 35
eggSubtitle.Parent = eggPanel
local selectedHatchCount = 1
local refreshEggs -- forward declaration
local countButtons = {}
local countRow = Instance.new("Frame")
countRow.Name = "HatchCountRow"
countRow.Size = UDim2.new(1, -12, 0, 44)
countRow.Position = UDim2.new(0, 6, 0, 80)
countRow.BackgroundTransparency = 1
countRow.Parent = eggPanel
for index, option in ipairs(Config.HatchCountOptions) do
	local button = Instance.new("TextButton")
	button.Name = "HatchCount" .. tostring(option.Count)
	button.Size = UDim2.new(1 / #Config.HatchCountOptions, -4, 1, 0)
	button.Position = UDim2.new((index - 1) / #Config.HatchCountOptions, 2, 0, 0)
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 16
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextStrokeColor3 = Color3.fromRGB(25, 25, 45)
	button.TextStrokeTransparency = 0
	button.Text = option.Unlocked and ("x" .. option.Count) or ("🔒" .. option.Count)
	button.Parent = countRow
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	countButtons[index] = button
	guardClick(button, 0.25, function()
		if option.Unlocked then
			selectedHatchCount = option.Count
			refreshEggs()
		else
			showNotify(
				"Hatch x"
					.. option.Count
					.. " terkunci. Dibuka update berikutnya via "
					.. "equipment/skill/buff. Saat ini maks x"
					.. Config.MaxHatchCountNow
					.. ".",
				Color3.fromRGB(255, 220, 150)
			)
		end
	end)
end

local eggScroll = panelScroll(eggPanel, 132, 58)
local function eggChoiceButton(name, y, height, onClick)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(1, -12, 0, height)
	button.Position = UDim2.new(0, 6, 0, y)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextStrokeColor3 = Color3.fromRGB(15, 15, 35)
	button.TextStrokeTransparency = 0
	button.TextWrapped = true
	button.ZIndex = 35
	button.Parent = eggScroll
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	guardClick(button, 0.6, onClick)
	return button
end
local normalHatchButton = eggChoiceButton("HatchNormalButton", 0, 64, function()
	hatchRemote:FireServer(selectedEggMap, false, selectedHatchCount)
end)
local goldHatchButton = eggChoiceButton("HatchGoldButton", 70, 64, function()
	hatchRemote:FireServer(selectedEggMap, true, selectedHatchCount)
end)
local lockedHatchButton = eggChoiceButton("HatchLockedButton", 140, 54, function()
	showNotify(
		"Hatch x5/x10/Max terkunci. Dibuka update berikutnya via "
			.. "equipment/skill/buff. Saat ini 1-"
			.. Config.MaxHatchCountNow
			.. " telur.",
		Color3.fromRGB(255, 220, 150)
	)
end)
lockedHatchButton.BackgroundColor3 = Color3.fromRGB(92, 100, 140)
lockedHatchButton.Text = "🔒 Hatch x5 / x10 / Max\nDibuka update berikutnya"

-- Mesin naga gold World 4 tetap bisa diakses dari panel telur
-- (selain prompt fisik di mesinnya); server memvalidasi lokasi.
local goldMachineRemote = ReplicatedStorage:FindFirstChild("GoldMachine")
if not goldMachineRemote then
	task.spawn(function()
		goldMachineRemote = ReplicatedStorage:WaitForChild("GoldMachine", 30)
	end)
end
local machineButton = Instance.new("TextButton")
machineButton.Name = "GoldMachineButton"
machineButton.Size = UDim2.new(1, -12, 0, 50)
machineButton.Position = UDim2.new(0, 6, 1, -54)
machineButton.BackgroundColor3 = Color3.fromRGB(190, 140, 30)
machineButton.TextColor3 = Color3.fromRGB(255, 255, 255)
machineButton.Font = Enum.Font.GothamBold
machineButton.TextSize = 15
machineButton.TextWrapped = true
machineButton.Parent = eggPanel
local machineCorner = Instance.new("UICorner")
machineCorner.CornerRadius = UDim.new(0, 10)
machineCorner.Parent = machineButton
local machineArmedAt = 0
local function machineGroup()
	local info = player:GetAttribute("GoldMachineInfo") or ""
	local mapId, rarity, count, name = info:match("^(%d+)|([^|]+)|(%d+)|(.*)$")
	return tonumber(mapId), rarity, tonumber(count) or 0, name
end
local function refreshMachine()
	local mapId, rarity, count = machineGroup()
	if count >= Config.GoldMachineDragonCost then
		machineButton.Text = "♛ Mesin Gold (World 4): 10 "
			.. rarity
			.. " Map "
			.. mapId
			.. " → 1 GOLD (100%)"
	elseif count >= 1 then
		machineButton.Text = "♛ Mesin Gold (World 4): "
			.. count
			.. " "
			.. rarity
			.. " Map "
			.. mapId
			.. " → peluang "
			.. math.floor(Config.GoldMachineSuccessChance(count) * 100 + 0.5)
			.. "% (10 = 100%)"
	else
		machineButton.Text = "♛ Mesin Gold (World 4): 10 naga sama → 1 GOLD"
	end
end
guardClick(machineButton, 0.6, function()
	if not goldMachineRemote then
		showNotify("Mesin Gold belum siap, coba lagi sebentar.", Color3.fromRGB(255, 220, 150))
		return
	end
	local _, _, count = machineGroup()
	if count >= Config.GoldMachineDragonCost then
		machineArmedAt = 0
		goldMachineRemote:FireServer()
	elseif count >= 1 and os.clock() - machineArmedAt <= 6 and machineArmedAt > 0 then
		machineArmedAt = 0
		goldMachineRemote:FireServer(nil, nil, count)
	elseif count >= 1 then
		machineArmedAt = os.clock()
		showNotify(
			"Mesin Gold: pakai "
				.. count
				.. " naga identik = peluang "
				.. math.floor(Config.GoldMachineSuccessChance(count) * 100 + 0.5)
				.. "% jadi naga Gold. Naga terkonsumsi berhasil/gagal. "
				.. "Ketuk tombol Mesin Gold lagi untuk konfirmasi. "
				.. "Mesin ada di World 4.",
			Color3.fromRGB(255, 230, 140)
		)
	else
		goldMachineRemote:FireServer()
	end
end)
player:GetAttributeChangedSignal("GoldMachineInfo"):Connect(refreshMachine)
refreshMachine()

refreshEggs = function()
	for index, option in ipairs(Config.HatchCountOptions) do
		local button = countButtons[index]
		if not option.Unlocked then
			button.BackgroundColor3 = Color3.fromRGB(92, 100, 140)
		elseif option.Count == selectedHatchCount then
			button.BackgroundColor3 = Color3.fromRGB(35, 185, 235)
		else
			button.BackgroundColor3 = Color3.fromRGB(64, 76, 170)
		end
	end
	local map = Config.GetMap(selectedEggMap)
	local unlocked = {}
	for id in string.gmatch(player:GetAttribute("UnlockedMaps") or "1", "[^,]+") do
		unlocked[tonumber(id) or 0] = true
	end
	local cost = Config.HatchCostForMap(map) * selectedHatchCount
	local goldCost = Config.GoldEggCostForMap(map) * selectedHatchCount
	eggTitle.Text = "TELUR MAP " .. map.Id
	eggSubtitle.Text = map.Name
		.. " · pilih jumlah 1-"
		.. Config.MaxHatchCountNow
		.. " (5/10/Max terkunci)"
	if unlocked[map.Id] then
		normalHatchButton.BackgroundColor3 = gold.Value >= cost and Color3.fromRGB(205, 70, 160)
			or Color3.fromRGB(160, 92, 148)
		normalHatchButton.Text = "🥚 Hatch x"
			.. selectedHatchCount
			.. "\n"
			.. formatNumber(cost)
			.. " Gold"
		goldHatchButton.BackgroundColor3 = gold.Value >= goldCost and Color3.fromRGB(198, 138, 18)
			or Color3.fromRGB(160, 124, 66)
		goldHatchButton.Text = "♛ Hatch GOLD x"
			.. selectedHatchCount
			.. " (8x)\n"
			.. formatNumber(goldCost)
			.. " Gold · naga emas x1,5-1,7"
	else
		normalHatchButton.BackgroundColor3 = Color3.fromRGB(92, 100, 140)
		normalHatchButton.Text = "🔒 Telur Map "
			.. map.Id
			.. "\nBuka map dulu · "
			.. formatNumber(cost)
			.. " Gold"
		goldHatchButton.BackgroundColor3 = Color3.fromRGB(92, 100, 140)
		goldHatchButton.Text = "🔒 Telur GOLD Map "
			.. map.Id
			.. "\nBuka map dulu · "
			.. formatNumber(goldCost)
			.. " Gold"
	end
end
player:GetAttributeChangedSignal("UnlockedMaps"):Connect(refreshEggs)
gold.Changed:Connect(refreshEggs)
refreshEggs()
local allPanels = { shopPanel, skillPanel, dragonPanel, eggPanel }
local function togglePanel(panel)
	local show = not panel.Visible
	for _, other in ipairs(allPanels) do
		other.Visible = false
	end
	panel.Visible = show
end
dragonButton.MouseButton1Click:Connect(function()
	togglePanel(dragonPanel)
	if dragonPanel.Visible then
		refreshDragons()
	end
end)
-- 0.0.51: ketuk telur naga di map -> server membuka panel pilihan
-- hatch telur itu. Tidak ada lagi tombol Telur di kanan.
local openEggHatchRemote = ReplicatedStorage:WaitForChild("OpenEggHatch")
openEggHatchRemote.OnClientEvent:Connect(function(mapId, isGold)
	if type(mapId) ~= "number" or mapId < 1 or mapId > 6 then
		return
	end
	selectedEggMap = math.floor(mapId)
	refreshEggs()
	for _, other in ipairs(allPanels) do
		other.Visible = false
	end
	eggPanel.Visible = true
end)
-- Tombol lama kini memakai toggle yang sama agar panel tidak tumpuk.
shopButton.MouseButton1Click:Connect(function()
	togglePanel(shopPanel)
end)
skillButton.MouseButton1Click:Connect(function()
	togglePanel(skillPanel)
end)

local rebirthArmed = false
local rebirthToken = 0
rebirthButton.MouseButton1Click:Connect(function()
	if not rebirthArmed then
		rebirthArmed = true
		rebirthToken += 1
		local token = rebirthToken
		rebirthButton.Text = "Yakin?"
		-- Konfirmasi harus jelas: biaya, Gold jadi 0, point, naga aman.
		local cost = Config.RebirthCostForCount(rebirths.Value)
		local points = Config.RebirthPointsForCount(rebirths.Value + 1)
		showNotify(
			"Rebirth? Butuh "
				.. formatNumber(cost)
				.. " Gold, SEMUA Gold jadi 0, dapat +"
				.. points
				.. " Rebirth Point, naga tetap aman. "
				.. "Ketuk Rebirth lagi untuk konfirmasi.",
			Color3.fromRGB(255, 220, 150)
		)
		task.delay(4, function()
			-- Token: timer lama tidak boleh membatalkan arm baru.
			if rebirthToken == token then
				rebirthArmed = false
				rebirthButton.Text = "Rebirth"
			end
		end)
		return
	end
	rebirthArmed = false
	rebirthToken += 1
	rebirthButton.Text = "Rebirth"
	rebirthRemote:FireServer()
end)

-- Tombol tutup 44x44 tiap panel (panel tidak lagi menutupi kolom
-- tombol kanan, lihat fitToScreen di bawah).
for _, panel in ipairs(allPanels) do
	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = Color3.fromRGB(255, 255, 255)
	panelStroke.Thickness = 3
	panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	panelStroke.Parent = panel
	for _, child in ipairs(panel:GetChildren()) do
		if child:IsA("TextLabel") and child.Position.Y.Offset == 0 then
			child.Size = UDim2.new(1, -52, 0, child.Size.Y.Offset)
		end
	end
	local close = Instance.new("TextButton")
	close.Name = "CloseButton"
	close.Size = UDim2.new(0, 44, 0, 44)
	close.Position = UDim2.new(1, -48, 0, 4)
	close.BackgroundColor3 = Color3.fromRGB(200, 70, 90)
	close.TextColor3 = Color3.fromRGB(255, 255, 255)
	close.Font = Enum.Font.FredokaOne
	close.TextSize = 20
	close.Text = "✕"
	close.TextStrokeColor3 = Color3.fromRGB(25, 25, 45)
	close.TextStrokeTransparency = 0
	close.ZIndex = 20
	close.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = close
	close.MouseButton1Click:Connect(function()
		panel.Visible = false
	end)
end

-- Layout responsif HP: kolom tombol kanan dan panel menyesuaikan
-- viewport. Sebelumnya 5 tombol 62px (total 342px) terpotong/
-- menimpa TopBar di layar pendek, dan panel (x kanan -262) menutupi
-- kolom tombol sehingga panel tidak bisa ditutup dari tombolnya.
-- 0.0.40 keterbacaan panel: semua teks di panel putih kontras
-- stroke gelap penuh, minimal 16px (panel blank hitam di HP).
for _, panel in ipairs(allPanels) do
	-- 0.0.49: popup menu kanan SOLID. Pemilik: label tombol sudah
	-- terbaca, tetapi popup saat diklik masih transparan dan tidak
	-- terbaca. Panel dipaksa latar gelap penuh (transparansi 0),
	-- semua isi ZIndex di atas badan panel, tombol isi solid,
	-- teks putih stroke gelap penuh. Berlaku Naga/Telur/Toko/
	-- Skill; Rebirth memakai notifyLabel solid di atas.
	panel.BackgroundColor3 = Color3.fromRGB(30, 34, 70)
	panel.BackgroundTransparency = 0
	panel.ZIndex = 30
	for _, d in ipairs(panel:GetDescendants()) do
		if d:IsA("GuiObject") then
			d.ZIndex = 35
		end
		if d:IsA("ScrollingFrame") then
			d.BackgroundColor3 = Color3.fromRGB(38, 44, 88)
			d.BackgroundTransparency = 0
			d.ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255)
			d.ZIndex = 32
		end
		if d:IsA("TextButton") then
			d.BackgroundTransparency = 0
		end
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			d.TextColor3 = Color3.fromRGB(255, 255, 255)
			d.TextStrokeColor3 = Color3.fromRGB(15, 15, 35)
			d.TextStrokeTransparency = 0
			if d.TextSize < 16 then
				d.TextSize = 16
			end
		end
		if d.Name == "CloseButton" then
			d.ZIndex = 40
		end
	end
end
local sideButtonsInOrder = { dragonButton, shopButton, skillButton, rebirthButton }
local panelHeights = {
	[shopPanel] = 330,
	[skillPanel] = 400,
	[dragonPanel] = 360,
	[eggPanel] = 400,
}
local function fitScale(instance)
	local scale = instance:FindFirstChild("FitScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "FitScale"
		scale.Parent = instance
	end
	return scale
end
local function fitToScreen()
	local viewport = gui.AbsoluteSize
	if viewport.X < 50 or viewport.Y < 50 then
		return
	end
	-- 0.0.35: tombol kanan tetap pill lebar 104x46 (92 di layar
	-- sempit) dengan teks 18 di dalam; dulu menyusut jadi kotak
	-- 44-58px teks 11-14px sehingga label tak terbaca.
	local buttonW = viewport.X < 420 and 92 or 104
	local buttonH = viewport.Y < 340 and 40 or 46
	local step = buttonH + 8
	local totalHeight = step * #sideButtonsInOrder - 8
	for index, button in ipairs(sideButtonsInOrder) do
		button.Size = UDim2.new(0, buttonW, 0, buttonH)
		button.Position = UDim2.new(1, -(buttonW + 8), 0.5, -totalHeight / 2 + (index - 1) * step)
		button.TextSize = 18
		button.TextStrokeColor3 = Color3.fromRGB(25, 25, 45)
		button.TextStrokeTransparency = 0
	end
	-- 0.0.35: panel di kiri kolom tombol (tidak tertutup tombol),
	-- ZIndex 15 di atas tombol, lebar dibatasi agar tetap di layar.
	local panelWidth = math.clamp(viewport.X - buttonW - 30, 210, 300)
	for _, panel in ipairs(allPanels) do
		local height = math.min(panelHeights[panel] or 360, math.max(200, viewport.Y - 48))
		panel.AnchorPoint = Vector2.new(1, 0.5)
		panel.Size = UDim2.new(0, panelWidth, 0, height)
		panel.Position = UDim2.new(1, -(buttonW + 16), 0.5, 0)
		panel.ZIndex = 30 -- 0.0.49 di atas tombol, isi 32-40
	end
	-- Bar atas + misi tidak saling menimpa di layar sempit.
	fitScale(topBar).Scale = math.clamp((viewport.X - 212) / 346, 0.55, 1)
	fitScale(missionLabel).Scale = viewport.X < 430 and 0.82 or 1
	notifyLabel.AnchorPoint = Vector2.new(0.5, 0)
	notifyLabel.Position = UDim2.new(0.5, 0, 0, 52)
	notifyLabel.Size = UDim2.new(0, math.min(430, viewport.X - 16), 0, 40)
	reveal.AnchorPoint = Vector2.new(0.5, 0.5)
	reveal.Position = UDim2.new(0.5, 0, 0.32, 0)
	fitScale(reveal).Scale = math.min(1, (viewport.X - 24) / 380, (viewport.Y - 90) / 144)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitToScreen)
fitToScreen()

-- ===== 0.0.27: log error klien, tujuan 60 detik, menu debug =====
local LogService = game:GetService("LogService")
local clientErrorRemote = ReplicatedStorage:WaitForChild("ClientErrorLog")
local lastErrorSentAt = 0
LogService.MessageOut:Connect(function(message, messageType)
	if messageType ~= Enum.MessageType.MessageError then
		return
	end
	local now = os.clock()
	if now - lastErrorSentAt < 5 then
		return
	end
	lastErrorSentAt = now
	clientErrorRemote:FireServer(tostring(message):sub(1, 300))
end)

-- Tujuan 60 detik pertama: petunjuk langkah kecil di bawah tengah,
-- hilang setelah telur pertama menetas (naga > 1).
local guideLabel = Instance.new("TextLabel")
guideLabel.Name = "FirstMinuteGuide"
guideLabel.AnchorPoint = Vector2.new(0.5, 1)
guideLabel.Position = UDim2.new(0.5, 0, 1, -14)
guideLabel.Size = UDim2.new(0, 330, 0, 44)
guideLabel.BackgroundColor3 = Color3.fromRGB(30, 34, 64)
guideLabel.BackgroundTransparency = 0.22
guideLabel.Font = Enum.Font.FredokaOne
guideLabel.TextSize = 16
guideLabel.TextWrapped = true
guideLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
guideLabel.ZIndex = 8
guideLabel.Parent = gui
local guideCorner = Instance.new("UICorner")
guideCorner.CornerRadius = UDim.new(0, 12)
guideCorner.Parent = guideLabel
local function refreshGuide()
	local count = player:GetAttribute("DragonCount") or 1
	local cost = Config.HatchCostForMap(Config.GetMap(1))
	if count > 1 then
		guideLabel.Visible = false
	elseif gold.Value < cost then
		guideLabel.Visible = true
		guideLabel.Text = "Masuk AREA FARMING, ketuk minion kecil "
			.. "(Common) — nagamu menyerang sendiri ("
			.. formatNumber(gold.Value)
			.. "/"
			.. formatNumber(cost)
			.. " Gold). Hindari Elite dulu!"
	else
		guideLabel.Visible = true
		guideLabel.Text = "Gold cukup! Ketuk telur pink di map "
			.. "untuk memilih hatch telur pertamamu"
	end
end
gold.Changed:Connect(refreshGuide)
player:GetAttributeChangedSignal("DragonCount"):Connect(refreshGuide)
refreshGuide()
-- 0.0.28: lebar guide responsif agar tidak melebihi layar sempit.
local function fitGuide()
	local viewport = gui.AbsoluteSize
	if viewport.X >= 50 then
		guideLabel.Size = UDim2.new(0, math.clamp(viewport.X - 180, 240, 420), 0, 44)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitGuide)
fitGuide()

-- 0.0.50 tombol Tunggangi/Turun God Exclusive. Hanya tampil bila
-- God Exclusive terpasang; server memvalidasi kepemilikan, slot,
-- dan keadaan tunggangan. Duduk langsung di punggung, tanpa pelana.
local rideRemote = ReplicatedStorage:WaitForChild("RideGodExclusive")
local rideButton = Instance.new("TextButton")
rideButton.Name = "RideGodExclusiveButton"
rideButton.AnchorPoint = Vector2.new(0.5, 1)
rideButton.Position = UDim2.new(0.5, 0, 1, -112)
rideButton.Size = UDim2.new(0, 172, 0, 48)
rideButton.BackgroundColor3 = Color3.fromRGB(128, 64, 242)
rideButton.BackgroundTransparency = 0
rideButton.Font = Enum.Font.FredokaOne
rideButton.TextSize = 18
rideButton.TextColor3 = Color3.fromRGB(255, 255, 255)
rideButton.TextStrokeColor3 = Color3.fromRGB(25, 25, 45)
rideButton.TextStrokeTransparency = 0
rideButton.Text = "Tunggangi"
rideButton.ZIndex = 24
rideButton.Visible = false
rideButton.Parent = gui
local rideCorner = Instance.new("UICorner")
rideCorner.CornerRadius = UDim.new(0, 24)
rideCorner.Parent = rideButton
local rideStroke = Instance.new("UIStroke")
rideStroke.Color = Color3.fromRGB(255, 232, 150)
rideStroke.Thickness = 2.5
rideStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
rideStroke.Parent = rideButton
guardClick(rideButton, 0.9, function()
	rideRemote:FireServer("Toggle") -- 0.0.54 eksplisit naik/turun
end)
local function refreshRideButton()
	local riding = player:GetAttribute("RidingGodExclusive") == true
	rideButton.Visible = riding or player:GetAttribute("HasEquippedGodExclusive") == true
	rideButton.Text = riding and "Turun" or "Tunggangi"
	rideButton.BackgroundColor3 = riding and Color3.fromRGB(200, 70, 90)
		or Color3.fromRGB(128, 64, 242)
end
task.spawn(function()
	while true do
		task.wait(0.1)
		if player:GetAttribute("RidingGodExclusive") == true then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				rideRemote:FireServer("Move", humanoid.MoveDirection)
			end
		end
	end
end)
player:GetAttributeChangedSignal("RidingGodExclusive"):Connect(refreshRideButton)
player:GetAttributeChangedSignal("HasEquippedGodExclusive"):Connect(refreshRideButton)
refreshRideButton()

-- Menu debug KHUSUS pemilik: tombol kecil kiri bawah, hanya tampil
-- bila server menandai IsOwner; server memvalidasi ulang tiap aksi.
local ownerDebugRemote = ReplicatedStorage:WaitForChild("OwnerDebug")
local debugButton = Instance.new("TextButton")
debugButton.Name = "OwnerDebugButton"
debugButton.AnchorPoint = Vector2.new(0, 1)
debugButton.Position = UDim2.new(0, 10, 1, -56)
debugButton.Size = UDim2.new(0, 76, 0, 38)
debugButton.BackgroundColor3 = Color3.fromRGB(90, 60, 160)
debugButton.Font = Enum.Font.FredokaOne
debugButton.TextSize = 14
debugButton.TextColor3 = Color3.fromRGB(255, 255, 255)
debugButton.Text = "Debug"
debugButton.ZIndex = 9
debugButton.Visible = false
debugButton.Parent = gui
local debugCorner = Instance.new("UICorner")
debugCorner.CornerRadius = UDim.new(0, 12)
debugCorner.Parent = debugButton

local debugPanel = Instance.new("Frame")
debugPanel.Name = "OwnerDebugPanel"
debugPanel.AnchorPoint = Vector2.new(0, 1)
debugPanel.Position = UDim2.new(0, 10, 1, -102)
debugPanel.Size = UDim2.new(0, 224, 0, 402) -- 0.0.50 +God uji
debugPanel.BackgroundColor3 = Color3.fromRGB(30, 34, 64)
debugPanel.BackgroundTransparency = 0.08
debugPanel.ZIndex = 9
debugPanel.Visible = false
debugPanel.Parent = gui
local debugPanelCorner = Instance.new("UICorner")
debugPanelCorner.CornerRadius = UDim.new(0, 14)
debugPanelCorner.Parent = debugPanel

local debugTitle = Instance.new("TextLabel")
debugTitle.Size = UDim2.new(1, 0, 0, 28)
debugTitle.BackgroundTransparency = 1
debugTitle.Font = Enum.Font.FredokaOne
debugTitle.TextSize = 14
debugTitle.TextColor3 = Color3.fromRGB(255, 230, 140)
debugTitle.Text = "Debug Pemilik"
debugTitle.ZIndex = 10
debugTitle.Parent = debugPanel

local resetArmed = false
local function addDebugAction(text, y, action, xOff, wOff)
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = UDim2.new(0.5, xOff or 0, 0, y)
	button.Size = UDim2.new(0, wOff or 204, 0, 40)
	button.BackgroundColor3 = Color3.fromRGB(70, 90, 200)
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 14
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Text = text
	button.ZIndex = 10
	button.Parent = debugPanel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	guardClick(button, 1, function()
		if action == "ResetData" and not resetArmed then
			resetArmed = true
			button.Text = "Yakin? Ketuk lagi"
			task.delay(4, function()
				resetArmed = false
				button.Text = text
			end)
			return
		end
		resetArmed = false
		button.Text = text
		ownerDebugRemote:FireServer(action)
	end)
end
addDebugAction("+50.000 Gold", 34, "AddGold")
addDebugAction("Hatch Instan (gratis)", 80, "InstantHatch")
addDebugAction("Ambil God N/L/E (uji)", 126, "GrantOwnerTrialGods")
addDebugAction("Buka Semua Map", 172, "UnlockAll")
-- 0.0.32 teleport per map: uji semua map 1 sesi tanpa rejoin.
for mapId = 1, 6 do
	local col = (mapId - 1) % 3
	local row = math.floor((mapId - 1) / 3)
	addDebugAction("Map " .. mapId, 222 + row * 46, "TeleportMap" .. mapId, -68 + col * 68, 62)
end
addDebugAction("Reset Data Saya", 318, "ResetData")
local debugHint = Instance.new("TextLabel")
debugHint.Position = UDim2.new(0, 8, 0, 364)
debugHint.Size = UDim2.new(1, -16, 0, 32)
debugHint.BackgroundTransparency = 1
debugHint.Font = Enum.Font.GothamBold
debugHint.TextSize = 11
debugHint.TextWrapped = true
debugHint.TextColor3 = Color3.fromRGB(200, 210, 255)
debugHint.Text = "God uji Map 6; atur di menu Naga. Buka Semua Map untuk teleport."
debugHint.ZIndex = 10
debugHint.Parent = debugPanel

debugButton.MouseButton1Click:Connect(function()
	debugPanel.Visible = not debugPanel.Visible
end)
local function refreshDebugVisibility()
	local function fitDebugPanel()
		local viewport = gui.AbsoluteSize
		if viewport.Y < 50 then
			return
		end
		local scale = debugPanel:FindFirstChild("FitScale")
		if not scale then
			scale = Instance.new("UIScale")
			scale.Name = "FitScale"
			scale.Parent = debugPanel
		end
		scale.Scale = math.clamp((viewport.Y - 108) / 402, 0.62, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitDebugPanel)
	fitDebugPanel()
	local isOwner = player:GetAttribute("IsOwner") == true
	debugButton.Visible = isOwner
	if not isOwner then
		debugPanel.Visible = false
	end
end
player:GetAttributeChangedSignal("IsOwner"):Connect(refreshDebugVisibility)
refreshDebugVisibility()

-- 0.0.52 feedback tekan tombol + 0.0.53 gestur interaksi,
-- bunyi klik orisinal, dan transisi panel membal halus.
for _, obj in ipairs(gui:GetDescendants()) do
	if obj:IsA("Frame") and obj.Name:find("Panel", 1, true) then
		local panelScale = obj:FindFirstChildOfClass("UIScale")
		if not panelScale then
			panelScale = Instance.new("UIScale")
			panelScale.Parent = obj
		end
		obj:GetPropertyChangedSignal("Visible"):Connect(function()
			if obj.Visible then
				panelScale.Scale = 0.94
				TweenService:Create(
					panelScale,
					TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				):Play()
			end
		end)
	end
	if obj:IsA("TextButton") or obj:IsA("ImageButton") then
		local scale = obj:FindFirstChildOfClass("UIScale")
		if not scale then
			scale = Instance.new("UIScale")
			scale.Parent = obj
		end
		obj.MouseButton1Down:Connect(function()
			player:SetAttribute("GestureLocalAt", os.clock())
			playUiSound("pop", 1.25, 0.18)
			TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 0.94 }):Play()
		end)
		obj.MouseButton1Up:Connect(function()
			TweenService:Create(
				scale,
				TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end)
	end
end
