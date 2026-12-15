-- Tes 0.0.39 (Lune): parse semua src + logika GameConfig baru.
-- Jalankan dari root proyek: lune run tests/gold_hatch_0.0.39.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name)
	end
end

for _, file in ipairs({
	"src/GameConfig.lua",
	"src/MainServer.server.lua",
	"src/HudClient.client.lua",
	"src/AnimClient.client.lua",
}) do
	local ok, err = pcall(luau.load, fs.readFile(file))
	check("parse Luau " .. file, ok)
	if not ok then
		print("  " .. tostring(err))
	end
end

local colorStub = {
	fromRGB = function(r, g, b)
		return { R = r / 255, G = g / 255, B = b / 255 }
	end,
}
local configChunk = luau.load(fs.readFile("src/GameConfig.lua"), {
	environment = { Color3 = colorStub },
})
local Config = configChunk()

check("telur gold 8x Map1 (300->2400)", Config.GoldEggCostForMap(Config.GetMap(1)) == 2400)
check("telur gold 8x Map4 (2400->19200)", Config.GoldEggCostForMap(Config.GetMap(4)) == 19200)
local fakeRandom = {
	NextNumber = function(_, low, high)
		return (low + high) / 2
	end,
}
check("GoldPower tengah 1,6", math.abs(Config.RollGoldPower(fakeRandom) - 1.6) < 1e-9)
check("ClampGoldPower bawah 1,5", Config.ClampGoldPower(0.5) == 1.5)
check("ClampGoldPower atas 1,7", Config.ClampGoldPower(9) == 1.7)
check("ClampGoldPower korup 1,5", Config.ClampGoldPower(nil) == 1.5)
check("mesin gold World 4", Config.GoldMachineMapId == 4)
check("mesin gold 10 = 100%", Config.GoldMachineSuccessChance(10) == 1)
check("mesin gold 5 = 50%", Config.GoldMachineSuccessChance(5) == 0.5)
check("mesin gold 1 = 10%", math.abs(Config.GoldMachineSuccessChance(1) - 0.1) < 1e-9)
check("hatch 1-3 boleh", Config.IsHatchCountAllowed(1) and Config.IsHatchCountAllowed(3))
check(
	"hatch 5/10/0/pecahan ditolak",
	not Config.IsHatchCountAllowed(5)
		and not Config.IsHatchCountAllowed(10)
		and not Config.IsHatchCountAllowed(0)
		and not Config.IsHatchCountAllowed(2.5)
		and not Config.IsHatchCountAllowed("3")
)
check(
	"opsi 5/10/Max terkunci",
	Config.HatchCountOptions[4].Unlocked == false
		and Config.HatchCountOptions[5].Unlocked == false
		and Config.HatchCountOptions[6].Count == "Max"
		and Config.HatchCountOptions[6].Unlocked == false
)
check(
	"rarity key basic/secret",
	Config.RarityKey("Basic") == "basic" and Config.RarityKey("Secret") == "secret"
)
check(
	"rarity key god varian",
	Config.RarityKey("God", "Limited") == "god_limited"
		and Config.RarityKey("God", "Exclusive") == "god_exclusive"
		and Config.RarityKey("God", "aneh") == "god_normal"
)
check("God tetap terkunci", Config.GodTier.Enabled == false)
local chanceTotal = 0
for _, rarity in ipairs(Config.Rarities) do
	chanceTotal += rarity.Chance
end
check("total chance rarity ~100", math.abs(chanceTotal - 100) < 0.01)
check("warna elemen 6 map", #Config.ElementColors == 6)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tes 0.0.39 gagal")
end
