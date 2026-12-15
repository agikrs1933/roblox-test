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
missionLabel.TextWrapped = true
reveal.ZIndex = 20
local versionLabel = topBar:FindFirstChild("VersionLabel")
if versionLabel then
	versionLabel.Text = "v0.0.34"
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
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color),
		ColorSequenceKeypoint.new(1, Color3.new(math.max(0, color.R - 0.28), math.max(0, color.G - 0.28), math.max(0, color.B - 0.28))),
	})
	gradient.Rotation = 90
	gradient.Parent = button
	local baseSize, basePos = button.Size, button.Position
	button.MouseButton1Down:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(0, 118, 0, 42), Position = UDim2.new(1, -131, 0.5, basePos.Y.Offset + 2) }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = baseSize, Position = basePos }):Play()
	end)
end

local function addButtonCaption(button, text)
	button.Text = text -- 0.0.33 pill target: label di dalam tombol
	if true then return button end
	local caption = Instance.new("TextLabel")
	caption.Name = "Caption"
	caption.AnchorPoint = Vector2.new(0.5, 0)
	caption.Position = UDim2.new(0.5, 0, 1, 1)
	caption.Size = UDim2.new(1, 10, 0, 17)
	caption.BackgroundColor3 = Color3.fromRGB(30, 34, 64)
	caption.BackgroundTransparency = 0.18
	caption.Font = Enum.Font.FredokaOne
	caption.TextSize = 14 -- 0.0.25 min 14px (Antigravity)
	caption.TextColor3 = Color3.fromRGB(255, 255, 255)
	caption.TextStrokeTransparency = 0.25
	caption.Text = text
	caption.ZIndex = 11
	caption.Parent = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = caption
	return caption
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
	local info = "🐲" .. equipped .. "/" .. Config.MaxEquippedDragons
		.. " (total " .. count .. ") Gold x"
		.. string.format("%.2f", multiplier):gsub("0+$", ""):gsub("%.$", "")
		.. " ♻" .. (player:GetAttribute("RebirthPoints") or 0) .. "pt"
	local firstEggCost = Config.HatchCostForMap(Config.GetMap(1))
	local map2Cost = Config.UnlockCostForMap(Config.GetMap(2))
	if count <= 1 and gold.Value < firstEggCost then
		missionLabel.Text = "★ Lawan minion: "
			.. formatNumber(gold.Value) .. "/"
			.. formatNumber(firstEggCost) .. " Gold\n" .. info
	elseif count <= 1 then
		missionLabel.Text = "★ Tetaskan telur di stand pink!\n" .. info
	elseif gold.Value < map2Cost then
		missionLabel.Text = "★ Buka Map 2: "
			.. formatNumber(gold.Value) .. "/"
			.. formatNumber(map2Cost) .. "\n" .. info
	elseif rebirths.Value < 1 then
		missionLabel.Text = "★ Rebirth: "
			.. formatNumber(Config.RebirthCostForCount(rebirths.Value))
			.. " Gold\n" .. info
	else
		missionLabel.Text = "★ Kejar Secret & Map 6!\n" .. info
	end
end

gold.Changed:Connect(refresh)
gems.Changed:Connect(refresh)
rebirths.Changed:Connect(refresh)
player:GetAttributeChangedSignal("DragonPower"):Connect(refresh)
player:GetAttributeChangedSignal("DragonCount"):Connect(refresh)
player:GetAttributeChangedSignal("EquippedDragonCount"):Connect(refresh)
player:GetAttributeChangedSignal("GoldMultiplier"):Connect(refresh)
player:GetAttributeChangedSignal("RebirthPoints"):Connect(refresh)
refresh()

local notifyToken = 0
local revealToken = 0

local function showReveal(dragonName, rarityName, power, color)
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
	reveal.Visible = true
	-- Animasi pop: membesar dari kecil dengan pantulan.
	reveal.Size = UDim2.new(0, 200, 0, 76)
	local tween = TweenService:Create(reveal,
		TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.new(0, 380, 0, 144) })
	tween:Play()
	task.delay(3.2, function()
		if revealToken == token then
			reveal.Visible = false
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

notifyRemote.OnClientEvent:Connect(function(message, color, kind,
	dragonName, rarityName, power)
	if kind == "hatch" then
		showReveal(dragonName, rarityName, power, color)
		return
	end
	showNotify(message, color)
end)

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
shopButton.Size = UDim2.new(0, 128, 0, 46)
shopButton.Position = UDim2.new(1, -136, 0.5, -46)
shopButton.BackgroundColor3 = Color3.fromRGB(250, 150, 45)
shopButton.TextColor3 = Color3.fromRGB(255, 255, 255)
shopButton.Font = Enum.Font.FredokaOne
shopButton.TextSize = 15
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
shopStroke.Thickness = 4
shopStroke.Parent = shopButton
polishSideButton(shopButton)

local shopPanel = Instance.new("Frame")
shopPanel.Name = "ShopPanel"
shopPanel.Size = UDim2.new(0, 238, 0, 282)
shopPanel.Position = UDim2.new(1, -384, 1, -332)
shopPanel.BackgroundColor3 = Color3.fromRGB(38, 42, 74)
shopPanel.BackgroundTransparency = 0.08
shopPanel.Visible = false
shopPanel.ZIndex = 5
shopPanel.Parent = gui
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 14)
panelCorner.Parent = shopPanel

local shopTitle = Instance.new("TextLabel")
shopTitle.Size = UDim2.new(1, 0, 0, 34)
shopTitle.BackgroundTransparency = 1
shopTitle.Font = Enum.Font.FredokaOne
shopTitle.TextSize = 18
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
	button.Size = UDim2.new(1, -12, 0, 44)
	button.Position = UDim2.new(0, 6, 0, (index - 1) * 50)
	button.BackgroundColor3 = Color3.fromRGB(90, 100, 190)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 13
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
stockLabel.TextSize = 13
stockLabel.TextColor3 = Color3.fromRGB(210, 225, 255)
stockLabel.TextWrapped = true
stockLabel.Parent = shopPanel
local function refreshStock()
	local owned = player:GetAttribute("AutoHatchOwned") == true
	local autoOn = player:GetAttribute("AutoHatch") == true
	stockLabel.Text = "Potion: " .. (player:GetAttribute("LuckPotions") or 0)
		.. " | Slot +" .. (player:GetAttribute("ExtraSlots") or 0)
		.. " | Auto: " .. (autoOn and "ON" or "OFF")
	if shopButtons.BuyAutoHatch then
		shopButtons.BuyAutoHatch.Text = owned
			and ("Hatch Otomatis: " .. (autoOn and "ON" or "OFF")
				.. " (ketuk toggle, gratis)")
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
skillButton.Size = UDim2.new(0, 128, 0, 46)
skillButton.Position = UDim2.new(1, -136, 0.5, 6)
skillButton.BackgroundColor3 = Color3.fromRGB(55, 150, 250)
skillButton.TextColor3 = Color3.fromRGB(255, 255, 255)
skillButton.Font = Enum.Font.FredokaOne
skillButton.TextSize = 15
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
skillStroke.Thickness = 4
skillStroke.Parent = skillButton
polishSideButton(skillButton)

local skillPanel = Instance.new("Frame")
skillPanel.Name = "SkillPanel"
skillPanel.Size = UDim2.new(0, 254, 0, 352)
skillPanel.Position = UDim2.new(1, -400, 1, -402)
skillPanel.BackgroundColor3 = Color3.fromRGB(30, 44, 66)
skillPanel.BackgroundTransparency = 0.08
skillPanel.Visible = false
skillPanel.ZIndex = 5
skillPanel.Parent = gui
local skillPanelCorner = Instance.new("UICorner")
skillPanelCorner.CornerRadius = UDim.new(0, 14)
skillPanelCorner.Parent = skillPanel

local skillTitle = Instance.new("TextLabel")
skillTitle.Size = UDim2.new(1, 0, 0, 30)
skillTitle.BackgroundTransparency = 1
skillTitle.Font = Enum.Font.FredokaOne
skillTitle.TextSize = 17
skillTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
skillTitle.Text = "SKILL TREE"
skillTitle.Parent = skillPanel

local pointsLabel = Instance.new("TextLabel")
pointsLabel.Size = UDim2.new(1, -16, 0, 22)
pointsLabel.Position = UDim2.new(0, 8, 0, 28)
pointsLabel.BackgroundTransparency = 1
pointsLabel.Font = Enum.Font.GothamBold
pointsLabel.TextSize = 13
pointsLabel.TextColor3 = Color3.fromRGB(150, 255, 220)
pointsLabel.TextWrapped = true
pointsLabel.Parent = skillPanel
local skillScroll = panelScroll(skillPanel, 52, 48)

local skillRows = {}
for index, skill in ipairs(Config.SkillTree) do
	local button = Instance.new("TextButton")
	button.Name = "Skill_" .. skill.Id
	button.Size = UDim2.new(1, -12, 0, 52)
	button.Position = UDim2.new(0, 6, 0, (index - 1) * 57)
	button.BackgroundColor3 = Color3.fromRGB(62, 110, 170)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 12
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
totalsLabel.Size = UDim2.new(1, -16, 0, 42)
totalsLabel.Position = UDim2.new(0, 8, 1, -46)
totalsLabel.BackgroundTransparency = 1
totalsLabel.Font = Enum.Font.GothamBold
totalsLabel.TextSize = 11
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
		button.Text = skill.Icon .. " " .. skill.Name
			.. "  Lv " .. level .. "/" .. skill.MaxLevel
			.. "  (+" .. math.floor(bonus * 100 + 0.5) .. "%)\n"
			.. skill.Desc
			.. (cost and ("  |  Naik +" .. nextPercent
				.. "% · Biaya " .. cost .. " pt") or "  |  MAKS")
		button.BackgroundColor3 = cost
			and (points >= cost and Color3.fromRGB(46, 150, 110)
				or Color3.fromRGB(62, 110, 170))
			or Color3.fromRGB(120, 100, 40)
		table.insert(totals, skill.Name .. " +"
			.. math.floor(bonus * 100 + 0.5) .. "%")
	end
	totalsLabel.Text = "Total: " .. table.concat(totals, " · ")
end
player:GetAttributeChangedSignal("RebirthPoints"):Connect(refreshSkills)
for _, skill in ipairs(Config.SkillTree) do
	player:GetAttributeChangedSignal("Skill_" .. skill.Id)
		:Connect(refreshSkills)
end
refreshSkills()


-- ===== UI 0.0.14: tombol besar berikon sisi kanan (mockup orisinal
-- 0.0.13 diterapkan penuh): Naga, Telur, Toko, Skill, Rebirth. =====
local hatchRemote = ReplicatedStorage:WaitForChild("HatchEgg")
local rebirthRemote = ReplicatedStorage:WaitForChild("RequestRebirth")

local function sideButton(name, text, color, yOffset)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(0, 128, 0, 46)
	button.Position = UDim2.new(1, -136, 0.5, yOffset)
	button.BackgroundColor3 = color
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 20
	button.TextWrapped = true
	button.Text = text
	button.ZIndex = 10
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 23)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 4
	stroke.Parent = button
	-- 0.0.31 gradien tebal + efek membal saat disentuh.
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color),
		ColorSequenceKeypoint.new(1, Color3.new(math.max(0, color.R - 0.28), math.max(0, color.G - 0.28), math.max(0, color.B - 0.28))),
	})
	gradient.Rotation = 90
	gradient.Parent = button
	local baseSize, basePos = button.Size, button.Position
	button.MouseButton1Down:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(0, 118, 0, 42), Position = UDim2.new(1, -131, 0.5, basePos.Y.Offset + 2) }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = baseSize, Position = basePos }):Play()
	end)
	return button
end

local function sidePanel(name, height)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.Size = UDim2.new(0, 254, 0, height)
	panel.Position = UDim2.new(1, -400, 0.5, -height / 2)
	panel.BackgroundColor3 = Color3.fromRGB(32, 40, 72)
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	panel.ZIndex = 5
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
	title.TextSize = 17
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Text = text
	title.Parent = panel
	return title
end

local dragonButton = sideButton("DragonButton", "Naga",
	Color3.fromRGB(165, 85, 245), -150)
addButtonCaption(dragonButton, "Naga")
local eggButton = sideButton("EggButton", "Telur",
	Color3.fromRGB(35, 185, 235), -98)
addButtonCaption(eggButton, "Telur")
local rebirthButton = sideButton("RebirthButton", "Rebirth",
	Color3.fromRGB(245, 85, 120), 58)
addButtonCaption(rebirthButton, "Rebirth")

local dragonPanel = sidePanel("DragonPanel", 360)
panelTitle(dragonPanel, "KOLEKSI NAGA")
local dragonScroll = panelScroll(dragonPanel, 52, 6)
local dragonListLabel = Instance.new("TextLabel")
dragonListLabel.Size = UDim2.new(1, -12, 0, 0)
dragonListLabel.Position = UDim2.new(0, 6, 0, 0)
dragonListLabel.AutomaticSize = Enum.AutomaticSize.Y
dragonListLabel.BackgroundTransparency = 1
dragonListLabel.Font = Enum.Font.GothamBold
dragonListLabel.TextSize = 13
dragonListLabel.TextColor3 = Color3.fromRGB(225, 240, 255)
dragonListLabel.TextXAlignment = Enum.TextXAlignment.Left
dragonListLabel.TextYAlignment = Enum.TextYAlignment.Top
dragonListLabel.TextWrapped = true
dragonListLabel.Parent = dragonScroll

local function refreshDragons()
	local list = player:GetAttribute("DragonList") or ""
	local total = player:GetAttribute("DragonCount") or 0
	local equipped = player:GetAttribute("EquippedDragonCount") or 0
	local lines = { "★ terpasang " .. equipped .. " · 12 terkuat dari "
		.. total .. " naga" }
	local shown = 0
	for entry in string.gmatch(list, "[^;]+") do
		local name, rarity, power, isEquipped = string.match(entry,
			"([^|]+)|([^|]+)|([^|]+)|?([01]?)")
		if name then
			shown += 1
			table.insert(lines, (isEquipped == "1" and "★ " or "　")
				.. name .. " [" .. rarity .. "] ⚔"
				.. formatNumber(tonumber(power) or 0))
		end
	end
	if shown == 0 then
		lines = { "Belum ada naga. Tetaskan telur pertamamu!" }
	elseif total > shown then
		table.insert(lines, "…dan " .. (total - shown)
			.. " naga lain di koleksi")
	end
	dragonListLabel.Text = table.concat(lines, "\n")
end
player:GetAttributeChangedSignal("DragonList"):Connect(refreshDragons)
player:GetAttributeChangedSignal("DragonCount"):Connect(refreshDragons)
player:GetAttributeChangedSignal("EquippedDragonCount")
	:Connect(refreshDragons)
refreshDragons()

local eggPanel = sidePanel("EggPanel", 360)
panelTitle(eggPanel, "TELUR PER MAP")
local eggScroll = panelScroll(eggPanel, 52, 6)
local eggButtons = {}
for index, map in ipairs(Config.Maps) do
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, -12, 0, 44)
	button.Position = UDim2.new(0, 6, 0, (index - 1) * 50)
	button.BackgroundColor3 = Color3.fromRGB(200, 110, 170)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 13
	button.TextWrapped = true
	button.Parent = eggScroll
	eggButtons[map.Id] = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	guardClick(button, 0.6, function()
		hatchRemote:FireServer(map.Id)
	end)
end

local function refreshEggs()
	local unlocked = {}
	for id in string.gmatch(
		player:GetAttribute("UnlockedMaps") or "1", "[^,]+") do
		unlocked[tonumber(id) or 0] = true
	end
	for _, map in ipairs(Config.Maps) do
		local button = eggButtons[map.Id]
		local cost = Config.HatchCostForMap(map)
		if unlocked[map.Id] then
			button.BackgroundColor3 = gold.Value >= cost
				and Color3.fromRGB(200, 110, 170)
				or Color3.fromRGB(140, 95, 130)
			button.Text = "🥚 Map " .. map.Id .. " " .. map.Name
				.. "\n" .. formatNumber(cost) .. " Gold"
		else
			button.BackgroundColor3 = Color3.fromRGB(85, 90, 120)
			button.Text = "🔒 Map " .. map.Id .. " " .. map.Name
				.. "\nBuka map dulu · telur "
				.. formatNumber(cost) .. " Gold"
		end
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
end)
eggButton.MouseButton1Click:Connect(function()
	togglePanel(eggPanel)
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
		rebirthButton.Text = "⚠"
		-- Konfirmasi harus jelas: biaya, Gold jadi 0, point, naga aman.
		local cost = Config.RebirthCostForCount(rebirths.Value)
		local points = Config.RebirthPointsForCount(rebirths.Value + 1)
		showNotify("Rebirth? Butuh " .. formatNumber(cost)
			.. " Gold, SEMUA Gold jadi 0, dapat +" .. points
			.. " Rebirth Point, naga tetap aman. "
			.. "Ketuk Rebirth lagi untuk konfirmasi.",
			Color3.fromRGB(255, 220, 150))
		task.delay(4, function()
			-- Token: timer lama tidak boleh membatalkan arm baru.
			if rebirthToken == token then
				rebirthArmed = false
				rebirthButton.Text = "♻"
			end
		end)
		return
	end
	rebirthArmed = false
	rebirthToken += 1
	rebirthButton.Text = "♻"
	rebirthRemote:FireServer()
end)

-- Tombol tutup 44x44 tiap panel (panel tidak lagi menutupi kolom
-- tombol kanan, lihat fitToScreen di bawah).
for _, panel in ipairs(allPanels) do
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
	close.TextSize = 18
	close.Text = "✕"
	close.ZIndex = 6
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
local sideButtonsInOrder = { dragonButton, eggButton, shopButton,
	skillButton, rebirthButton }
local panelHeights = {
	[shopPanel] = 330, [skillPanel] = 400,
	[dragonPanel] = 360, [eggPanel] = 360,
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
	local buttonSize = math.clamp(
		math.floor((viewport.Y - 120) / 5) - 22, 44, 58)
	local step = buttonSize + 22
	local totalHeight = step * 5 - 22
	for index, button in ipairs(sideButtonsInOrder) do
		button.Size = UDim2.new(0, buttonSize, 0, buttonSize)
		button.Position = UDim2.new(1, -(buttonSize + 8), 0.5,
			-totalHeight / 2 + (index - 1) * step)
		if button ~= rebirthButton or not rebirthArmed then
			button.TextSize = buttonSize >= 56 and 14 or 11
		end
	end
	-- Layar lebar: panel dibatasi 300px dan tetap di kiri kolom
	-- tombol, jadi panel Toko tidak pernah menutupi tombol Rebirth.
	local panelWidth = math.clamp(
		viewport.X - buttonSize - 36, 190,
		viewport.X >= 900 and 300 or 262)
	for _, panel in ipairs(allPanels) do
		local height = math.min(panelHeights[panel] or 360,
			math.max(180, viewport.Y - 48))
		panel.Size = UDim2.new(0, panelWidth, 0, height)
		local top = math.max(36, (viewport.Y - height) / 2)
		panel.Position = UDim2.new(1,
			-(panelWidth + buttonSize + 16), 0, top)
	end
	-- Bar atas + misi tidak saling menimpa di layar sempit.
	fitScale(topBar).Scale = math.clamp(
		(viewport.X - 212) / 346, 0.55, 1)
	fitScale(missionLabel).Scale = viewport.X < 430 and 0.82 or 1
	notifyLabel.AnchorPoint = Vector2.new(0.5, 0)
	notifyLabel.Position = UDim2.new(0.5, 0, 0, 52)
	notifyLabel.Size = UDim2.new(0,
		math.min(430, viewport.X - 16), 0, 40)
	reveal.AnchorPoint = Vector2.new(0.5, 0.5)
	reveal.Position = UDim2.new(0.5, 0, 0.32, 0)
	fitScale(reveal).Scale = math.min(1,
		(viewport.X - 24) / 380, (viewport.Y - 90) / 144)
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
guideLabel.TextSize = 15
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
			.. formatNumber(gold.Value) .. "/" .. formatNumber(cost)
			.. " Gold). Hindari Elite dulu!"
	else
		guideLabel.Visible = true
		guideLabel.Text = "Gold cukup! Ketuk menu Telur atau stand "
			.. "pink untuk menetaskan telur pertamamu"
	end
end
gold.Changed:Connect(refreshGuide)
player:GetAttributeChangedSignal("DragonCount"):Connect(refreshGuide)
refreshGuide()
-- 0.0.28: lebar guide responsif agar tidak melebihi layar sempit.
local function fitGuide()
	local viewport = gui.AbsoluteSize
	if viewport.X >= 50 then
		guideLabel.Size = UDim2.new(0,
			math.clamp(viewport.X - 180, 240, 420), 0, 44)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitGuide)
fitGuide()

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
debugPanel.Size = UDim2.new(0, 224, 0, 356) -- 0.0.32 +unlock/teleport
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
addDebugAction("Buka Semua Map", 126, "UnlockAll")
-- 0.0.32 teleport per map: uji semua map 1 sesi tanpa rejoin.
for mapId = 1, 6 do
	local col = (mapId - 1) % 3
	local row = math.floor((mapId - 1) / 3)
	addDebugAction("Map " .. mapId, 176 + row * 46,
		"TeleportMap" .. mapId, -68 + col * 68, 62)
end
addDebugAction("Reset Data Saya", 272, "ResetData")
local debugHint = Instance.new("TextLabel")
debugHint.Position = UDim2.new(0, 8, 0, 318)
debugHint.Size = UDim2.new(1, -16, 0, 32)
debugHint.BackgroundTransparency = 1
debugHint.Font = Enum.Font.GothamBold
debugHint.TextSize = 11
debugHint.TextWrapped = true
debugHint.TextColor3 = Color3.fromRGB(200, 210, 255)
debugHint.Text = "Buka Semua Map dulu, lalu ketuk Map 1-6."
debugHint.ZIndex = 10
debugHint.Parent = debugPanel

debugButton.MouseButton1Click:Connect(function()
	debugPanel.Visible = not debugPanel.Visible
end)
local function refreshDebugVisibility()
	local isOwner = player:GetAttribute("IsOwner") == true
	debugButton.Visible = isOwner
	if not isOwner then
		debugPanel.Visible = false
	end
end
player:GetAttributeChangedSignal("IsOwner")
	:Connect(refreshDebugVisibility)
refreshDebugVisibility()
