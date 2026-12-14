local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
local shards = gui:WaitForChild("Shards")
local info = gui:WaitForChild("Info")
local message = gui:WaitForChild("Message")
local stats = player:WaitForChild("leaderstats")
local function refresh()
	shards.Text = "Pecahan: " .. stats.Shards.Value
	info.Text = "Makhluk: " .. stats.Creatures.Value ..
		" | Pohon: " .. stats.Trees.Value ..
		" | Power: " .. (player:GetAttribute("Power") or 5)
end
for _, v in ipairs(stats:GetChildren()) do
	v.Changed:Connect(refresh)
end
player:GetAttributeChangedSignal("Power"):Connect(refresh)
refresh()
ReplicatedStorage:WaitForChild("Notify").OnClientEvent:Connect(
	function(text, color)
		message.Text = text
		message.TextColor3 = color
	end)
