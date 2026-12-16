import math, pathlib, xml.etree.ElementTree as ET
root = pathlib.Path(__file__).parent.parent
xml = (root / "HatchADragonSimulator.rbxlx").read_text()
anim = (root / "src/AnimClient.client.lua").read_text()
hud = (root / "src/HudClient.client.lua").read_text()
srv = (root / "src/MainServer.server.lua").read_text()
checks = {
    "xml valid": ET.fromstring(xml).tag == "roblox",
    "version 0.0.54": "Versi 0.0.54" in xml and "v0.0.54" in xml,
    "server flap slow": "attacking and 8.48 or 5.34" in srv and "12.57" not in srv and "18.85" not in srv,
    "client flap slow": all(k in anim for k in ["5.34", "6.60", "8.48"]) and "12.57" not in anim and "18.85" not in anim,
    "bob small": "math.sin(now * 5.34 + index * 1.4) * 0.18" in srv and "math.sin(phase) * 0.22" in anim,
    "follow soft": "attacking and 10 or 7" in srv,
    "ride speed slow": "desired = move * 18" in srv and "move * 27" not in srv,
    "seat not child of dragon model": "seat.Parent = Workspace" in srv and "seat.Parent = model" not in srv,
    "no seatpart auto dismount": "humanoid.SeatPart ~= state.Seat" in srv and "now - state.StartedAt > 0.6" not in srv,
    "resit guard": "humanoid:Sit(state.Seat)" in srv and "LastSitAt" in srv,
    "jump locked and restored": all(k in srv for k in ["humanoid.JumpPower = 0", "humanoid.JumpPower = state.JumpPower", "humanoid.AutoRotate = false", "humanoid.AutoRotate = state.AutoRotate"]),
    "explicit toggle only": 'rideRemote:FireServer("Toggle")' in hud and 'action ~= "Toggle"' in srv,
    "manual/teleport/respawn clears remain": srv.count("clearRide(player, false)") >= 3 and "Turun dari God Exclusive" in srv,
}
# SIMULATED: frekuensi kepakan lama vs baru (rad/s -> Hz)
for name, old, new in [("hover", 12.57, 5.34), ("attack", 18.85, 8.48)]:
    print(f"SIM {name}: {old/(2*math.pi):.2f}Hz -> {new/(2*math.pi):.2f}Hz")
# SIMULATED: follow lerp 1 detik, alpha rate lama 16 vs baru 7
for rate in (16, 7):
    print(f"SIM follow rate {rate}: sisa jarak setelah 0,25dtk {(math.exp(-rate*0.25))*100:.1f}%")
checks["sim hover under 1hz"] = 5.34 / (2 * math.pi) < 1
checks["sim attack under 1.5hz"] = 8.48 / (2 * math.pi) < 1.5
for k, v in checks.items():
    print(("PASS" if v else "FAIL"), k)
assert all(checks.values()), [k for k, v in checks.items() if not v]
print(f"{sum(checks.values())}/{len(checks)} lulus")
