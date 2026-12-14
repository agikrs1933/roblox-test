import importlib.util, math, pathlib
spec = importlib.util.spec_from_file_location(
    "helpers", pathlib.Path.home() /
    "workspace/roblox/hatch-a-dragon-simulator/build_place.py")
h = importlib.util.module_from_spec(spec); spec.loader.exec_module(h)
Item, part, sign = h.Item, h.part, h.sign
SRC = pathlib.Path(__file__).parent / "src"
OUTPUT = pathlib.Path(__file__).parent / "StarfallGarden.rbxlx"

def build():
    ws = Item("Workspace", "Workspace")
    # Pulau melayang utama
    ws.add(part("Island", (120, 4, 120), (0, -2, 0),
                (86, 120, 200), "SmoothPlastic", "Ball"))
    ws.add(part("IslandTop", (112, 1, 112), (0, -0.5, 0),
                (120, 210, 190), "SmoothPlastic"))
    ws.add(part("IslandUnder", (60, 30, 60), (0, -20, 0),
                (110, 90, 160), "SmoothPlastic", "Wedge", can_collide=False))
    ws.add(part("SpawnLocation", (10, 1, 10), (0, 0.5, 38),
                (255, 240, 200), "SmoothPlastic", class_name="SpawnLocation"))
    ws.children.extend(sign("WelcomeSign", (0, 4, 30),
                "Starfall Garden\nGambar rasi, panggil makhluk cahaya"))
    # Lingkaran 5 pad rasi bintang
    for i in range(5):
        ang = i / 5 * math.pi * 2 - math.pi / 2
        x, z = math.cos(ang) * 16, math.sin(ang) * 16 - 6
        ws.add(part(f"StarPad{i+1}", (7, 0.6, 7), (x, 0.3, z),
                    (90, 90, 160), "Neon", "Cylinder"))
        ws.add(part(f"PadStar{i+1}", (2.2, 2.2, 2.2), (x, 2.2, z),
                    (255, 240, 170), "Neon", "Ball", can_collide=False))
    ws.add(part("ConstellationRing", (40, 0.3, 40), (0, 0.05, -6),
                (70, 80, 170), "SmoothPlastic", "Cylinder",
                can_collide=False))
    ws.children.extend(sign("RasiSign", (0, 3.5, 16),
                "Injak pad kuning berurutan\nuntuk menggambar rasi"))
    # Kristal meteor
    crystals = ws.add(Item("Folder", "Crystals"))
    spots = [(-38, 20), (38, 20), (-42, -18), (42, -18), (-24, -40),
             (24, -40), (0, -48), (-48, 2), (48, 2), (-30, 36)]
    for i, (x, z) in enumerate(spots, 1):
        big = i in (7, 9)
        c = part(f"Crystal{i}", (4.5, 8, 4.5) if big else (3, 5.5, 3),
                 (x, 3 if big else 2.2, z),
                 (190, 140, 255) if big else (150, 200, 255),
                 "Neon", "Wedge", can_collide=False)
        c.children.append(h.int_value("MaxHealth", 160 if big else 40))
        c.children.append(h.int_value("RewardShards", 45 if big else 14))
        c.children.append(h.int_value("RespawnSeconds", 14 if big else 9))
        crystals.add(c)
    # Pohon bintang + pad tanam
    for i, (x, z) in enumerate([(-50, 38), (50, 38), (-52, -38),
                                (52, -38)], 1):
        ws.add(part(f"TreeTrunk{i}", (2.4, 9, 2.4), (x, 4.5, z),
                    (120, 90, 160), "Wood", "Cylinder", can_collide=False))
        ws.add(part(f"TreeTop{i}", (10, 10, 10), (x, 13, z),
                    (150, 230, 220), "SmoothPlastic", "Ball",
                    can_collide=False))
        ws.add(part(f"TreeStar{i}", (2, 2, 2), (x, 19, z),
                    (255, 240, 170), "Neon", "Ball", can_collide=False))
    ws.add(part("PlantPad", (10, 1, 10), (34, 0.5, 38),
                (120, 255, 190), "Neon", "Cylinder"))
    ws.children.extend(sign("PlantSign", (34, 3.5, 47),
                "Tanam Pohon Bintang\n150 Pecahan"))
    # Observatorium kubah
    h._house(ws, "Observatory", -40, 34, (240, 238, 255),
             (150, 140, 230), 1.0)
    ws.add(part("Dome", (13, 8, 13), (-40, 13, 34),
                (190, 200, 255), "Glass", "Ball", can_collide=False,
                transparency=0.35))
    # Pulau kecil + bintang melayang
    for i, (x, y, z) in enumerate([(-80, 18, -30), (82, 24, 10),
                                   (0, 32, -85)], 1):
        ws.add(part(f"MiniIsland{i}", (18, 3, 18), (x, y, z),
                    (120, 210, 190), "SmoothPlastic", "Ball",
                    can_collide=False))
        ws.add(part(f"MiniStar{i}", (3, 3, 3), (x, y + 5, z),
                    (255, 240, 170), "Neon", "Ball", can_collide=False))
    enrich(ws)
    ws.add(Item("Folder", "Creatures"))
    return ws

def enrich(ws):
    # Rumah pohon besar di timur pulau
    tx, tz = 46, -34
    ws.add(part("BigTreeTrunk", (5, 22, 5), (tx, 11, tz),
                (130, 95, 70), "Wood", "Cylinder"))
    ws.add(part("BigTreeTop", (20, 14, 20), (tx, 27, tz),
                (110, 220, 180), "SmoothPlastic", "Ball", can_collide=False))
    ws.add(part("TreeHouse", (12, 8, 12), (tx, 17, tz),
                (255, 240, 215), "WoodPlanks"))
    ws.add(part("TreeHouseRoof", (14, 5, 14), (tx, 23.5, tz),
                (255, 150, 190), "SmoothPlastic", "Wedge", can_collide=False))
    ws.add(part("TreeHouseDoor", (3, 5, 0.5), (tx, 15.5, tz + 6.2),
                (150, 100, 70), "Wood", can_collide=False))
    for i in range(6):
        ws.add(part(f"TreeStep{i}", (4, 0.6, 2.4),
                    (tx - 6 - i * 0.4, 2 + i * 2.2, tz + 8 - i * 1.2),
                    (180, 140, 100), "WoodPlanks"))
    ws.add(part("SwingSeat", (4, 0.4, 1.6), (tx - 12, 4, tz + 4),
                (255, 200, 120), "WoodPlanks"))
    ws.children.extend(sign("TreeHouseSign", (tx - 10, 3.5, tz + 14),
                "Rumah Pohon"))
    # Air terjun bintang ke kolam
    ws.add(part("Waterfall", (7, 20, 1), (-56, 8, -6),
                (140, 220, 255), "Glass", can_collide=False,
                transparency=0.35))
    ws.add(part("Pond", (22, 0.5, 16), (-44, 0.25, -6),
                (120, 210, 255), "Glass", "Cylinder", can_collide=False,
                transparency=0.25))
    for i, (x, z) in enumerate([(-48, -12), (-40, 0), (-44, -2)], 1):
        ws.add(part(f"Lily{i}", (2.6, 0.3, 2.6), (x, 0.65, z),
                    (110, 220, 150), "SmoothPlastic", "Cylinder",
                    can_collide=False))
        ws.add(part(f"LilyFlower{i}", (1, 0.8, 1), (x, 1.1, z),
                    (255, 170, 220), "Neon", "Ball", can_collide=False))
    # Air mancur bintang di dekat spawn
    ws.add(part("FountainBase", (12, 1.6, 12), (20, 0.8, 30),
                (200, 210, 255), "SmoothPlastic", "Cylinder"))
    ws.add(part("FountainWater", (10, 0.5, 10), (20, 1.7, 30),
                (140, 220, 255), "Glass", "Cylinder", can_collide=False,
                transparency=0.3))
    ws.add(part("FountainStar", (2.6, 2.6, 2.6), (20, 5.5, 30),
                (255, 240, 170), "Neon", "Ball", can_collide=False))
    ws.add(part("FountainPillar", (1.6, 4, 1.6), (20, 3, 30),
                (200, 210, 255), "SmoothPlastic", "Cylinder"))
    # Jembatan ke pulau mini barat + gerbang lengkung
    for i in range(7):
        ws.add(part(f"Bridge{i}", (5, 0.7, 4), (-58 - i * 4.2, 6 + i * 1.6, -28),
                    (200, 170, 130), "WoodPlanks"))
    # Lampu bintang dan bunga di sepanjang jalan
    for i, (x, z) in enumerate([(-12, 34), (12, 34), (-20, 12), (20, 12),
                                (-34, -30), (34, -30)], 1):
        ws.add(part(f"LampPost{i}", (0.5, 5, 0.5), (x, 2.5, z),
                    (90, 90, 140), "Metal", "Cylinder", can_collide=False))
        ws.add(part(f"LampStar{i}", (1.5, 1.5, 1.5), (x, 5.6, z),
                    (255, 240, 170), "Neon", "Ball", can_collide=False))
    flower_colors = [(255, 150, 200), (255, 220, 120), (180, 160, 255),
                     (140, 230, 255)]
    spots = [(-16, 26), (16, 26), (-28, 6), (28, 6), (-14, -24),
             (14, -24), (-36, 30), (36, -44), (-8, 44), (8, -34)]
    for i, (x, z) in enumerate(spots, 1):
        ws.add(part(f"FlowerStem{i}", (0.25, 1.4, 0.25), (x, 0.7, z),
                    (90, 200, 120), "SmoothPlastic", "Cylinder",
                    can_collide=False))
        ws.add(part(f"Flower{i}", (1.3, 1.3, 1.3), (x, 1.8, z),
                    flower_colors[i % 4], "Neon", "Ball", can_collide=False))
    # Teleskop observatorium
    ws.add(part("Telescope", (1.6, 7, 1.6), (-32, 8, 26),
                (220, 200, 140), "Metal", "Cylinder", can_collide=False,
                rot=(50, 0, 20)))
    ws.add(part("TelescopeBase", (3, 4, 3), (-32, 2, 26),
                (120, 110, 170), "Metal", can_collide=False))
    # Kios pasar kecil
    ws.add(part("Stall", (9, 4, 5), (44, 2, 18),
                (255, 240, 215), "WoodPlanks"))
    ws.add(part("StallRoof", (11, 0.6, 7), (44, 6.4, 18),
                (255, 150, 190), "SmoothPlastic", can_collide=False,
                rot=(0, 0, 8)))
    for i, dx in enumerate((-3, 0, 3), 1):
        ws.add(part(f"StallJar{i}", (1.4, 1.8, 1.4), (44 + dx, 4.9, 18),
                    flower_colors[i % 4], "Neon", "Ball", can_collide=False))
    ws.children.extend(sign("StallSign", (44, 3.5, 24), "Kios Bintang"))


def hud():
    labels = []
    for name, pos, size, text, bg in [
            ("Shards", (0.5, -150, 0, 12), (0, 300, 0, 40),
             "Pecahan: 0", (120, 90, 220)),
            ("Info", (0.5, -190, 0, 56), (0, 380, 0, 32),
             "Makhluk: 0 | Pohon: 0 | Power: 5", (50, 55, 110)),
            ("Message", (0.5, -260, 1, -84), (0, 520, 0, 44),
             "", (40, 40, 80))]:
        labels.append(h.gui_label(name, pos, size, text, bg=bg))
    return Item("ScreenGui", "Hud", children=labels)

def build_place():
    lighting = Item("Lighting", "Lighting", [
        h.p_color("Ambient", (110, 115, 160)),
        h.p_color("OutdoorAmbient", (130, 140, 185)),
        h.p_float("Brightness", 1.1),
        h.p_float("ClockTime", 19.6),
        h.p_bool("GlobalShadows", False),
    ], [Item("Atmosphere", "Atmosphere", [
            h.p_float("Density", 0.25), h.p_float("Offset", 0.2),
            h.p_color("Color", (170, 180, 255)),
            h.p_color("Decay", (90, 90, 180)),
            h.p_float("Glare", 0.1), h.p_float("Haze", 0.8)]),
        Item("Sky", "Sky", [h.p_int("StarCount", 3000),
                            h.p_float("MoonAngularSize", 14)])])
    replicated = Item("ReplicatedStorage", "ReplicatedStorage",
                      children=[Item("RemoteEvent", "Notify")])
    server = Item("ServerScriptService", "ServerScriptService", children=[
        Item("Script", "MainServer", [
            h.p_protected("Source",
                          (SRC / "MainServer.server.lua").read_text())])])
    starter_gui = Item("StarterGui", "StarterGui", children=[hud()])
    starter_scripts = Item("StarterPlayerScripts", "StarterPlayerScripts",
        children=[Item("LocalScript", "HudClient", [
            h.p_protected("Source",
                          (SRC / "HudClient.client.lua").read_text())])])
    starter_player = Item("StarterPlayer", "StarterPlayer",
                          children=[starter_scripts])
    services = [build(), lighting, replicated, server, starter_gui,
                starter_player]
    body = "\n".join(h.render(s) if hasattr(h, "render") else s.render()
                     for s in services)
    return ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
            'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" '
            f'version="4">\n<External>null</External>\n'
            f'<External>nil</External>\n{body}\n</roblox>\n')

if __name__ == "__main__":
    import xml.etree.ElementTree as ET
    xml_text = build_place()
    ET.fromstring(xml_text)
    OUTPUT.write_text(xml_text, encoding="utf-8")
    print("OK", OUTPUT, OUTPUT.stat().st_size)
