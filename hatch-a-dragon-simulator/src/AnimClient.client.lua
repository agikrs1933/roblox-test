-- 0.0.39 + animasi serangan: gigit meluncur rahang, sembur napas
-- elemen warna per map, kibasan sayap berkala (state dari server:
-- AttackState/AttackAt waktu server); minion lunge dua lengan +
-- recoil kena pukul. Bagian template baru Body/LeftWing/
-- RightWing/Tail (satu bagian)/LowerJaw memakai engsel generik
-- dari attribute pivot bila ada.
-- 0.0.35 Animasi klien TERBANG SUNGGUHAN: kepakan sayap besar
-- pada engsel bahu sinkron naik-turun badan, melayang (bob),
-- banking saat belok, pitch saat naik/turun/meluncur, ekor
-- bergelombang, meluncur (glide) saat menyerang cepat.
-- Server memegang posisi/gameplay; klien hanya menambah gerakan
-- visual lokal di atas pivot server tiap RenderStepped.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))

local player = Players.LocalPlayer
local dragonsRoot = Workspace:WaitForChild("PlayerDragons", 30)
local minionsFolder = Workspace:WaitForChild("Minions", 30)

-- Parameter final 0.0.35 (dilaporkan ke pemilik):
-- kepakan 2 Hz amplitudo 1,35 rad (77 deg), serang 3 Hz 1,5 rad;
-- glide kecepatan >15: amplitudo x0,18 + dihedral 0,55 rad;
-- bob badan 0,35 stud sefase kepakan (+0,40 dari server);
-- banking maks 0,7 rad dari laju belok; pitch maks ~0,4 rad.
local dragonState = {} -- [Model] = {Pos, Heading, Bank, Amp, Phase}
-- 0.0.52 personality per rarity: freq/amp kepakan, sway kepala,
-- napas (squash), aura partikel eksklusif rarity tinggi.
local PERSONALITY = {
	Basic = { Freq = 0.92, Amp = 0.9, Sway = 0.14, Breath = 0.10 },
	Uncommon = { Freq = 1.05, Amp = 1.0, Sway = 0.16, Breath = 0.12 },
	Rare = { Freq = 1.12, Amp = 1.08, Sway = 0.20, Breath = 0.14 },
	Epic = {
		Freq = 0.98,
		Amp = 1.12,
		Sway = 0.12,
		Breath = 0.16,
		Aura = Color3.fromRGB(190, 120, 255),
		Rate = 5,
	},
	Legendary = {
		Freq = 0.9,
		Amp = 1.2,
		Sway = 0.10,
		Breath = 0.18,
		Aura = Color3.fromRGB(255, 205, 80),
		Rate = 8,
	},
	Mythical = {
		Freq = 0.84,
		Amp = 1.28,
		Sway = 0.16,
		Breath = 0.20,
		Aura = Color3.fromRGB(255, 120, 220),
		Rate = 12,
	},
	Secret = {
		Freq = 0.8,
		Amp = 1.35,
		Sway = 0.22,
		Breath = 0.22,
		Aura = Color3.fromRGB(120, 240, 255),
		Rate = 16,
	},
	God = {
		Freq = 0.76,
		Amp = 1.4,
		Sway = 0.08,
		Breath = 0.24,
		Aura = Color3.fromRGB(255, 240, 170),
		Rate = 20,
	},
}
local function personalityOf(model)
	return PERSONALITY[model:GetAttribute("RarityName")] or PERSONALITY.Basic
end

-- Engsel generik (sama dengan server): pivot attribute
-- PivotOffset/HingeOffset + CenterOffset bila template
-- menyediakannya; selain itu putar mengelilingi posisi dasar
-- bagian (BaseRelCFrame dari server / tangkapan pertama klien).
local function hingePart(pivot, piece, rotation)
	local pivotOffset = piece:GetAttribute("PivotOffset") or piece:GetAttribute("HingeOffset")
	local centerOffset = piece:GetAttribute("CenterOffset")
	if typeof(pivotOffset) == "Vector3" and typeof(centerOffset) == "Vector3" then
		piece.CFrame = pivot * CFrame.new(pivotOffset) * rotation * CFrame.new(centerOffset)
		return
	end
	local base = piece:GetAttribute("BaseRelCFrame")
	if typeof(base) ~= "CFrame" then
		base = pivot:Inverse() * piece.CFrame
		piece:SetAttribute("BaseRelCFrame", base)
	end
	piece.CFrame = pivot * CFrame.new(base.Position) * rotation * CFrame.new(-base.Position) * base
end

local function wrapAngle(a)
	while a > math.pi do
		a -= math.pi * 2
	end
	while a < -math.pi do
		a += math.pi * 2
	end
	return a
end

local function animateDragon(model, index, now, dt)
	if not model.Parent then
		local old = dragonState[model]
		if old and old.BreathCone then
			old.BreathCone:Destroy()
		end
		dragonState[model] = nil
		return
	end
	local ds = model:GetAttribute("DragonScale") or 0.3
	local isNewTemplate = model:GetAttribute("NewTemplate") == true
	-- 0.0.39 state serangan dari server (waktu server sinkron).
	local attackState = model:GetAttribute("AttackState") or "Idle"
	local attackAge = Workspace:GetServerTimeNow() - (model:GetAttribute("AttackAt") or 0)
	local biteLunge, jawOpen, breathPulse, gust = 0, nil, 0, 0
	if attackState == "Bite" then
		-- Siklus gigit: ancang rahang membuka, snap meluncur
		-- maju + rahang menutup, lalu mundur.
		local cycle = (attackAge * 1.15 + index * 0.37) % 1
		if cycle < 0.45 then
			jawOpen = cycle / 0.45
			biteLunge = -0.35 * jawOpen
		elseif cycle < 0.58 then
			local t = (cycle - 0.45) / 0.13
			jawOpen = 1 - t
			biteLunge = -0.35 + t * 2.1
		else
			local t = (cycle - 0.58) / 0.42
			jawOpen = 0.1
			biteLunge = 1.75 * (1 - t)
		end
	elseif attackState == "Breath" then
		breathPulse = math.max(0, math.sin(attackAge * 7.2 + index * 1.7))
		jawOpen = 0.55 + breathPulse * 0.45
	end
	if attackState ~= "Idle" and (attackAge + index * 0.9) % 2.8 < 0.55 then
		-- Kibasan sayap besar berkala saat menyerang.
		local gustT = ((attackAge + index * 0.9) % 2.8) / 0.55
		gust = math.sin(gustT * math.pi)
	end
	local st = dragonState[model]
	if not st then
		st = {
			Pos = nil,
			Heading = nil,
			Bank = 0,
			Amp = 1,
			Phase = index * 1.4,
			ServerPivot = nil,
			VisualPos = nil,
			Vel = Vector3.zero,
			Acc = 0,
		}
		dragonState[model] = st
	end
	-- Pivot terbaca bisa hasil PivotTo klien frame lalu (replikasi
	-- server belum datang): pakai pivot server tersimpan agar
	-- bob/rotasi tidak menumpuk dari frame ke frame.
	local readPivot = model:GetPivot()
	local serverPivot = readPivot
	st.Acc += dt
	if
		st.VisualPos
		and st.ServerPivot
		and (readPivot.Position - st.VisualPos).Magnitude < 0.001
	then
		serverPivot = st.ServerPivot
	else
		if st.Pos and st.Acc > 0 then
			st.Vel = (readPivot.Position - st.Pos) / st.Acc
		end
		st.Pos = readPivot.Position
		st.ServerPivot = readPivot
		st.Acc = 0
	end
	local vel = st.Vel
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	-- Banking: laju perubahan arah gerak -> miring ke belokan.
	local bankTarget = 0
	if speed > 2.5 then
		local heading = math.atan2(-vel.X, -vel.Z)
		if st.Heading then
			local yawRate = wrapAngle(heading - st.Heading) / math.max(dt, 1 / 240)
			bankTarget = math.clamp(-yawRate * 0.6, -0.7, 0.7)
		end
		st.Heading = heading
	end
	st.Bank += (bankTarget - st.Bank) * math.min(1, dt * 7)
	-- Meluncur menyerang: cepat = sayap terbentang glide;
	-- sedang = kepakan lebih cepat/kuat; diam = kepakan hover.
	local glide = speed > 15
	local pers = personalityOf(model)
	local freq = (glide and 12.57 or (speed > 8 and 18.85 or 12.57)) * pers.Freq
	local ampTarget = (glide and 0.18 or (speed > 8 and 1.5 or 1.35)) * pers.Amp
	st.Amp += (ampTarget - st.Amp) * math.min(1, dt * 5)
	st.Phase += freq * dt
	local phase = st.Phase
	local flap = math.sin(phase) * st.Amp * (1 + gust * 0.45)
		+ (glide and 0.55 or 0) -- dihedral saat glide
		+ gust * 0.35 -- kibasan: sayap menyapu ke bawah
	-- Badan naik-turun sefase kepakan + pitch naik/turun/meluncur.
	local bob = math.sin(phase) * 0.35 * math.min(1, st.Amp)
	local pitch = math.clamp(vel.Y * 0.04, -0.35, 0.35)
		+ math.sin(phase - 0.9) * 0.12 * math.min(1, st.Amp)
		- (glide and 0.22 or 0) -- menunduk meluncur menyerang
	local sway = math.sin(now * 2.2 + index * 2.0) * pers.Sway
	local pivot = CFrame.new(
		serverPivot.Position + Vector3.new(0, bob, 0) + serverPivot.LookVector * biteLunge
	) * (serverPivot - serverPivot.Position) * CFrame.Angles(
		pitch - gust * 0.18,
		sway,
		st.Bank + gust * 0.22
	)
	model:PivotTo(pivot)
	st.VisualPos = pivot.Position
	-- Kepakan pada ENGSEL BAHU: rotasi di titik bahu
	-- (x 0,75*ds), pusat sayap digeser keluar setengah panjang
	-- sayap setelah rotasi, jadi pangkal sayap tetap menempel
	-- badan dan ujungnya menyapu busur besar.
	for _, side in ipairs({ -1, 1 }) do
		local wing = model:FindFirstChild(side < 0 and "LeftWing" or "RightWing")
		if wing and isNewTemplate then
			hingePart(pivot, wing, CFrame.Angles(0, 0, flap * side))
		elseif wing then
			-- engsel bahu mesh (0,45*side,-0,04,0,56)*ds,
			-- pusat sayap offset (1,02*side,0,62,0,17)*ds
			wing.CFrame = pivot
				* CFrame.new(0.45 * side * ds, -0.04 * ds, 0.56 * ds)
				* CFrame.Angles(0, 0, flap * side)
				* CFrame.new(1.02 * side * ds, 0.62 * ds, 0.17 * ds)
		end
	end
	-- 0.0.39 ekor satu bagian template baru: gelombang yaw+pitch.
	local tail = model:FindFirstChild("Tail")
	if tail and isNewTemplate then
		hingePart(
			pivot,
			tail,
			CFrame.Angles(
				math.sin(now * 7.5 - 1.1 + index * 1.4) * 0.22,
				math.sin(now * 7.5 + index * 1.4) * 0.38,
				0
			)
		)
	end
	-- Ekor bergelombang berdelay per segmen, mengikuti badan.
	for i = 1, 3 do
		local seg = model:FindFirstChild("TailSeg" .. i)
		if seg and isNewTemplate then
			hingePart(
				pivot,
				seg,
				CFrame.Angles(
					math.sin(now * 7.5 - i * 1.1 + index * 1.4) * 0.18 * i,
					math.sin(now * 7.5 - i * 1.1 + index * 1.4) * 0.30 * i,
					0
				)
			)
		elseif seg then
			local wave = math.sin(now * 7.5 - i * 1.1 + index * 1.4) * 0.35 * i
			local tb = ({ { 0.31, -1.28, 0.76 }, { 0.90, -1.50, 0.65 }, { 1.21, -1.13, 0.12 } })[i]
			seg.CFrame = pivot
				* CFrame.new(
					(tb[1] + wave) * ds,
					(tb[2] + math.sin(now * 15.7 + index * 1.4 - i * 0.5) * 0.14) * ds,
					tb[3] * ds
				)
		end
	end
	-- Rahang membuka saat meluncur menyerang.
	local jaw = model:FindFirstChild("LowerJaw")
	if jaw then
		local open = jawOpen or (glide and 1 or (speed > 8 and 0.5 or 0.12))
		if isNewTemplate then
			hingePart(pivot, jaw, CFrame.Angles(-open * 0.55, 0, 0))
		else
			jaw.CFrame = pivot
				* CFrame.new(0, -0.16 * ds, -0.27 * ds)
				* CFrame.Angles(-open * 0.55, 0, 0)
				* CFrame.new(0, -0.14 * ds, -0.46 * ds)
		end
	end
	-- 0.0.39 semburan napas elemen klien: kerucut neon warna map
	-- asal naga dari mulut ke arah hadap (target), berdenyut.
	if attackState == "Breath" then
		local cone = st.BreathCone
		if not cone or not cone.Parent then
			cone = Instance.new("Part")
			cone.Name = "ClientDragonBreath"
			cone.Shape = Enum.PartType.Cylinder
			cone.Material = Enum.Material.Neon
			cone.Anchored = true
			cone.CanCollide = false
			cone.CanQuery = false
			cone.CanTouch = false
			cone.Parent = Workspace
			st.BreathCone = cone
		end
		local length = 7 + breathPulse * 2.5
		local radius = (1.1 + breathPulse * 0.9) * math.max(0.6, ds * 2.2)
		cone.Color = Config.ElementColorForMap(model:GetAttribute("MapId") or 1)
		cone.Transparency = 0.55 - breathPulse * 0.25
		cone.Size = Vector3.new(length, radius, radius)
		cone.CFrame = pivot
			* CFrame.new(0, 0.25 * ds, -(1.4 * ds + length / 2))
			* CFrame.Angles(0, math.rad(90), 0)
	elseif st.BreathCone then
		st.BreathCone.Transparency = 1
	end
	-- 0.0.52 aura rarity (Epic ke atas) sekali pasang di badan.
	if pers.Aura and model.PrimaryPart and not model.PrimaryPart:FindFirstChild("RarityAura") then
		local aura = Instance.new("ParticleEmitter")
		aura.Name = "RarityAura"
		aura.Rate = pers.Rate
		aura.Lifetime = NumberRange.new(0.7, 1.3)
		aura.Speed = NumberRange.new(0.8, 1.8)
		aura.SpreadAngle = Vector2.new(40, 40)
		aura.Color = ColorSequence.new(pers.Aura)
		aura.LightEmission = 1
		aura.Parent = model.PrimaryPart
	end
	-- Squash-stretch badan mengikuti kepakan.
	local body = model.PrimaryPart
	if body then
		local base = body:GetAttribute("BaseSize")
		if not base then
			base = body.Size
			body:SetAttribute("BaseSize", base)
		end
		local squash = 1 + math.sin(phase) * pers.Breath * math.min(1, st.Amp)
		body.Size =
			Vector3.new(base.X * (2 - squash) ^ 0.5, base.Y * squash, base.Z * (2 - squash) ^ 0.5)
	end
end

local minionBase = {}
local function animateMinion(object, index, now)
	local visual = object:FindFirstChild("Visual")
	if not visual or object:GetAttribute("Alive") ~= true then
		return
	end
	-- 0.0.35: kaki di permukaan lantai farming (Map 1 ubin
	-- 0,56; map lain 0,18).
	local mapValue = object:FindFirstChild("MapId")
	local mapId = mapValue and mapValue:IsA("ValueBase") and mapValue.Value or 1
	local floorY = mapId == 1 and 0.56 or 0.18
	-- 0.0.39 visual bisa BasePart lama atau Model template baru
	-- (dengan LeftArm/RightArm). Cache dasar per visual; ganti
	-- template = cache dibangun ulang.
	local cache = minionBase[object]
	local cacheKey = tostring(object:GetAttribute("VisualTemplateName"))
		.. "|"
		.. tostring(object:GetAttribute("MinionRarity"))
	if not cache or cache.Visual ~= visual or cache.Key ~= cacheKey then
		local baseCFrame = visual:IsA("Model") and visual:GetPivot() or visual.CFrame
		local height = visual:IsA("Model") and select(2, visual:GetBoundingBox()).Y or visual.Size.Y
		cache =
			{ Visual = visual, Base = baseCFrame, Key = cacheKey, Height = height, ArmBase = {} }
		for _, armName in ipairs({ "LeftArm", "RightArm" }) do
			local arm = visual:FindFirstChild(armName, true)
			if arm and arm:IsA("BasePart") then
				cache.ArmBase[armName] = baseCFrame:Inverse() * arm.CFrame
			end
		end
		minionBase[object] = cache
	end
	local serverNow = Workspace:GetServerTimeNow()
	-- Lunge serangan (state server) + recoil kena pukul.
	local lunge, recoil = 0, 0
	if object:GetAttribute("AttackState") == "Lunge" then
		local age = serverNow - (object:GetAttribute("AttackAt") or 0)
		if age >= 0 and age < 0.55 then
			lunge = math.sin(age / 0.55 * math.pi)
		end
	end
	local hurtAge = serverNow - (object:GetAttribute("HurtAtServer") or -9)
	if hurtAge >= 0 and hurtAge < 0.35 then
		recoil = math.sin(hurtAge / 0.35 * math.pi)
	end
	local hop = math.abs(math.sin(now * 6.0 + index * 1.7)) * 0.35
	local roll = math.sin(now * 6.0 + index * 1.7) * 0.18
	local look = object.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
	local offset = look * (lunge * 1.5 - recoil * 0.8)
	local visualCFrame = CFrame.new(
		object.Position.X + offset.X,
		floorY + cache.Height / 2 + 0.02 + hop + lunge * 0.45 + recoil * 0.3,
		object.Position.Z + offset.Z
	) * (cache.Base - cache.Base.Position) * CFrame.Angles(
		-lunge * 0.55 + recoil * 0.5,
		0,
		roll + recoil * 0.35
	)
	if visual:IsA("Model") then
		visual:PivotTo(visualCFrame)
	else
		visual.CFrame = visualCFrame
	end
	-- Dua lengan menyapu ke depan saat lunge, terlempar saat
	-- recoil; engsel generik dari attribute pivot bila ada.
	local armSwing = -lunge * 1.9 + recoil * 0.9
	if armSwing ~= 0 then
		for _, armName in ipairs({ "LeftArm", "RightArm" }) do
			local arm = visual:FindFirstChild(armName, true)
			local armBase = cache.ArmBase[armName]
			if arm and arm:IsA("BasePart") and armBase then
				local pivotOffset = arm:GetAttribute("PivotOffset")
					or arm:GetAttribute("HingeOffset")
				local centerOffset = arm:GetAttribute("CenterOffset")
				if typeof(pivotOffset) == "Vector3" and typeof(centerOffset) == "Vector3" then
					arm.CFrame = visualCFrame
						* CFrame.new(pivotOffset)
						* CFrame.Angles(armSwing, 0, 0)
						* CFrame.new(centerOffset)
				else
					arm.CFrame = visualCFrame
						* CFrame.new(armBase.Position)
						* CFrame.Angles(armSwing, 0, 0)
						* CFrame.new(-armBase.Position)
						* armBase
				end
			end
		end
	end
	-- Bayangan bulat + cincin rarity tetap di lantai, ikut XZ.
	for _, name in ipairs({ "MinionShadow", "RarityRing" }) do
		local disc = object:FindFirstChild(name)
		if disc and disc:IsA("BasePart") then
			disc.CFrame = CFrame.new(
				object.Position.X,
				floorY + (name == "MinionShadow" and 0.04 or 0.07),
				object.Position.Z
			) * CFrame.Angles(0, 0, math.rad(90))
		end
	end
end

-- 0.0.52 lingkungan hidup + lighting per world (klien, culling jarak).
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ZONES = {
	{
		Name = "Home",
		Clock = 14.2,
		Ambient = Color3.fromRGB(170, 155, 200),
		Outdoor = Color3.fromRGB(205, 190, 235),
		Fog = Color3.fromRGB(232, 222, 255),
		Sat = 0.36,
	},
	{
		Name = "Meadow",
		Clock = 13.4,
		Ambient = Color3.fromRGB(150, 160, 180),
		Outdoor = Color3.fromRGB(175, 185, 205),
		Fog = Color3.fromRGB(205, 225, 255),
		Sat = 0.34,
	},
	{
		Name = "Frost",
		Clock = 11.2,
		Ambient = Color3.fromRGB(140, 175, 215),
		Outdoor = Color3.fromRGB(185, 220, 250),
		Fog = Color3.fromRGB(215, 242, 255),
		Sat = 0.22,
	},
	{
		Name = "Inferno",
		Clock = 16.8,
		Ambient = Color3.fromRGB(190, 130, 110),
		Outdoor = Color3.fromRGB(235, 170, 130),
		Fog = Color3.fromRGB(255, 205, 170),
		Sat = 0.42,
	},
	{
		Name = "Tides",
		Clock = 12.6,
		Ambient = Color3.fromRGB(120, 175, 195),
		Outdoor = Color3.fromRGB(160, 220, 235),
		Fog = Color3.fromRGB(195, 240, 250),
		Sat = 0.38,
	},
	{
		Name = "Sky",
		Clock = 10.4,
		Ambient = Color3.fromRGB(185, 180, 160),
		Outdoor = Color3.fromRGB(240, 230, 200),
		Fog = Color3.fromRGB(255, 246, 220),
		Sat = 0.30,
	},
	{
		Name = "Stellar",
		Clock = 19.6,
		Ambient = Color3.fromRGB(110, 95, 170),
		Outdoor = Color3.fromRGB(150, 130, 215),
		Fog = Color3.fromRGB(185, 165, 240),
		Sat = 0.48,
	},
}
local currentZone = nil
local function zoneFor(pos)
	if pos.X > 150 then
		return ZONES[1]
	end
	local idx = math.clamp(math.floor((-pos.Z + 100) / 200) + 2, 2, 7)
	return ZONES[idx]
end
local function applyZone(zone)
	if currentZone == zone then
		return
	end
	currentZone = zone
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(Lighting, info, {
		ClockTime = zone.Clock,
		Ambient = zone.Ambient,
		OutdoorAmbient = zone.Outdoor,
	}):Play()
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		TweenService:Create(atmo, info, { Color = zone.Fog, Decay = zone.Fog }):Play()
	end
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then
		TweenService:Create(cc, info, { Saturation = zone.Sat }):Play()
	end
end
local envBase = {}
local function animateEnvironment(now, camPos)
	for _, obj in ipairs(Workspace:GetChildren()) do
		if obj:IsA("BasePart") and camPos and (obj.Position - camPos).Magnitude < 130 then
			if obj.Name:sub(1, 11) == "OverhaulOrb" then
				local base = envBase[obj]
				if not base then
					base = obj.CFrame
					envBase[obj] = base
				end
				obj.CFrame = base
					* CFrame.new(0, math.sin(now * 1.6 + base.Position.X) * 0.8, 0)
					* CFrame.Angles(0, now * 0.7, 0)
			elseif obj.Name:find("EggMesh", 1, true) then
				local base = envBase[obj]
				if not base then
					base = obj.CFrame
					envBase[obj] = base
				end
				obj.CFrame = base
					* CFrame.new(0, math.sin(now * 2 + base.Position.X * 0.3) * 0.16, 0)
					* CFrame.Angles(0, math.sin(now * 0.8 + base.Position.Z) * 0.08, 0)
			elseif obj.Name:sub(1, 15) == "OverhaulCrystal" then
				obj.Transparency = 0.10 + math.sin(now * 2.4 + obj.Position.X) * 0.07
			end
		elseif obj:IsA("Model") and obj.Name:sub(1, 8) == "GuideNPC" then
			local pivot = obj:GetPivot()
			if camPos and (pivot.Position - camPos).Magnitude < 90 then
				local base = envBase[obj]
				if not base then
					base = { Pivot = pivot, Parts = {} }
					for _, part in ipairs(obj:GetChildren()) do
						if part:IsA("BasePart") then
							base.Parts[part.Name] = pivot:Inverse() * part.CFrame
						end
					end
					envBase[obj] = base
				end
				local breathe = math.sin(now * 2.1) * 0.06
				local near = player.Character
					and player.Character.PrimaryPart
					and (player.Character.PrimaryPart.Position - pivot.Position).Magnitude < 16
				for _, part in ipairs(obj:GetChildren()) do
					local rel = base.Parts[part.Name]
					if rel then
						local extra = CFrame.new(0, breathe, 0)
						if part.Name == "Head" or part.Name == "Hat" or part.Name == "HatTop" then
							extra = extra * CFrame.Angles(0, math.sin(now * 0.7) * 0.35, 0)
						elseif part.Name == "RightArm" and near then
							extra = CFrame.Angles(0, 0, -2.4 + math.sin(now * 7) * 0.45)
						elseif part.Name == "LeftArm" then
							extra = extra * CFrame.Angles(math.sin(now * 2.1) * 0.12, 0, 0.1)
						end
						part.CFrame = base.Pivot * extra * rel
					end
				end
			end
		end
	end
end
-- Gesture kemenangan pemain setelah hatch (attribute dari HudClient).
local function animateCelebration(now)
	local at = player:GetAttribute("HatchCelebrateAt") or 0
	local age = now - at
	if age < 0 or age > 1.4 then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	local raise = math.sin(math.min(1, age / 1.4) * math.pi)
	for _, jointName in ipairs({ "RightShoulder", "LeftShoulder" }) do
		local joint = char:FindFirstChild(jointName, true)
		if joint and joint:IsA("Motor6D") then
			joint.Transform =
				CFrame.Angles(0, 0, (jointName == "RightShoulder" and -1 or 1) * raise * 2.6)
		end
	end
end

local zoneTimer = 0
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	dt = math.clamp(dt or 1 / 60, 1 / 240, 1 / 20)
	if dragonsRoot then
		local folder = dragonsRoot:FindFirstChild(tostring(player.UserId))
		if folder then
			for index, model in ipairs(folder:GetChildren()) do
				if model:IsA("Model") then
					animateDragon(model, index, now, dt)
				end
			end
		end
	end
	local camera = Workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position
	animateEnvironment(now, camPos)
	animateCelebration(now)
	zoneTimer += dt
	if zoneTimer > 0.5 then
		zoneTimer = 0
		local root = player.Character and player.Character.PrimaryPart
		if root then
			applyZone(zoneFor(root.Position))
		end
	end
	if minionsFolder then
		for index, object in ipairs(minionsFolder:GetChildren()) do
			if camPos and (object.Position - camPos).Magnitude < 90 then
				animateMinion(object, index, now)
			end
		end
	end
end)
