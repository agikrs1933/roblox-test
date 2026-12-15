-- 0.0.34 Animasi klien: kepakan/bob/ekor/rahang naga dan goyangan
-- minion dianimasikan di HP pemain (RenderStepped) agar mulus.
-- Server tetap memegang posisi/gameplay; klien hanya menambah
-- gerakan visual lokal di atas pivot server, tanpa mengubah data.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local dragonsRoot = Workspace:WaitForChild("PlayerDragons", 30)
local minionsFolder = Workspace:WaitForChild("Minions", 30)

local function animateDragon(model, index, now)
	if not model.Parent then
		return
	end
	local pivot = model:GetPivot()
	local ds = model:GetAttribute("DragonScale") or 1
	-- Kepakan sayap besar sinkron bob badan (visual lokal).
	local flap = math.sin(now * 12.57 + index * 1.4) * 1.30
	for _, side in ipairs({ -1, 1 }) do
		local wing = model:FindFirstChild(
			side < 0 and "LeftWing" or "RightWing")
		if wing then
			wing.CFrame = pivot
				* CFrame.new(1.85 * side * ds, 0.42 * ds, 0.38 * ds)
				* CFrame.Angles(0, math.rad(-14 * side),
					math.rad(-24 * side) + flap * side)
		end
	end
	-- Ekor bergelombang berdelay per segmen.
	for i = 1, 3 do
		local seg = model:FindFirstChild("TailSeg" .. i)
		if seg then
			local wave = math.sin(now * 7.5 - i * 1.1
				+ index * 1.4) * 0.65 * i
			seg.CFrame = pivot * CFrame.new(
				(0.35 + i * 0.22 + wave) * ds,
				(-0.35 + i * 0.30
					+ math.sin(now * 15.7 + index * 1.4 - i * 0.5)
						* 0.12) * ds,
				(1.05 + i * 0.28) * ds)
		end
	end
	-- Squash-stretch badan mengikuti kepakan.
	local body = model.PrimaryPart
	if body then
		local base = body:GetAttribute("BaseSize")
		if not base then
			base = body.Size
			body:SetAttribute("BaseSize", base)
		end
		local squash = 1 + math.sin(now * 11.0 + index * 1.4) * 0.14
		body.Size = Vector3.new(
			base.X * (2 - squash) ^ 0.5,
			base.Y * squash,
			base.Z * (2 - squash) ^ 0.5)
	end
end

local minionBase = {}
local function animateMinion(object, index, now)
	local visual = object:FindFirstChild("Visual")
	if not visual or object:GetAttribute("Alive") ~= true then
		return
	end
	-- Goyangan idle/jalan lokal: hop + waddle di atas posisi server.
	local base = minionBase[object]
	if not base then
		base = visual.CFrame
		minionBase[object] = base
	end
	local hop = math.abs(math.sin(now * 6.0 + index * 1.7)) * 0.35
	local roll = math.sin(now * 6.0 + index * 1.7) * 0.18
	visual.CFrame = CFrame.new(object.Position.X,
		object.Position.Y + hop, object.Position.Z)
		* (base - base.Position)
		* CFrame.Angles(0, 0, roll)
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if dragonsRoot then
		local folder = dragonsRoot:FindFirstChild(
			tostring(player.UserId))
		if folder then
			for index, model in ipairs(folder:GetChildren()) do
				if model:IsA("Model") then
					animateDragon(model, index, now)
				end
			end
		end
	end
	if minionsFolder then
		local camera = Workspace.CurrentCamera
		local camPos = camera and camera.CFrame.Position
		for index, object in ipairs(minionsFolder:GetChildren()) do
			-- Hanya minion dekat kamera yang dianimasikan lokal.
			if camPos and (object.Position - camPos).Magnitude < 90 then
				animateMinion(object, index, now)
			end
		end
	end
end)
