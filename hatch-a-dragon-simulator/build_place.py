#!/usr/bin/env python3
"""Builder prototipe v0.1 Hatch A Dragon Simulator.

Menghasilkan HatchADragonSimulator.rbxlx (format XML Roblox) dari source
Luau di folder src/. Hanya memakai Part bawaan Roblox, tanpa aset eksternal.

Jalankan:  python3 build_place.py
"""

import json
import re
import math
from pathlib import Path
from xml.sax.saxutils import escape
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "src"
OUTPUT = ROOT / "HatchADragonSimulator.rbxlx"

# Enum token Roblox yang dipakai (nilai standar format place XML).
MATERIAL = {
    "Plastic": 256,
    "SmoothPlastic": 272,
    "Neon": 288,
    "Wood": 512,
    "WoodPlanks": 528,
    "Concrete": 816,
    "Brick": 848,
    "Metal": 1088,
    "Grass": 1280,
    "Sand": 1296,
    "Ice": 1536,
    "Glass": 1568,
}
SHAPE = {"Ball": 0, "Block": 1, "Cylinder": 2, "Wedge": 3, "CornerWedge": 4}
FONT_SOURCE_SANS_BOLD = 18  # GothamBold
FONT_FREDOKA = 25  # FredokaOne, gaya simulator yang bulat

_counter = 0


def _ref():
    global _counter
    _counter += 1
    return f"RBX{_counter}"


def p_string(name, value):
    return f'<string name="{name}">{escape(str(value))}</string>'


def p_protected(name, value):
    return f'<ProtectedString name="{name}">{escape(str(value))}</ProtectedString>'


def p_bool(name, value):
    return f'<bool name="{name}">{"true" if value else "false"}</bool>'


def p_int(name, value):
    return f'<int name="{name}">{int(value)}</int>'


def p_float(name, value):
    return f'<float name="{name}">{float(value)}</float>'


def p_token(name, value):
    return f'<token name="{name}">{int(value)}</token>'


def p_vector3(name, x, y, z):
    return (f'<Vector3 name="{name}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z></Vector3>')


def p_cframe(name, x, y, z, rot=(0, 0, 0)):
    import math
    ax, ay, az = (math.radians(a) for a in rot)
    cx, sx = math.cos(ax), math.sin(ax)
    cy, sy = math.cos(ay), math.sin(ay)
    cz, sz = math.cos(az), math.sin(az)
    # R = Ry * Rx * Rz (konvensi CFrame.Angles Roblox)
    r = [
        [cy * cz + sy * sx * sz, -cy * sz + sy * sx * cz, sy * cx],
        [cx * sz, cx * cz, -sx],
        [-sy * cz + cy * sx * sz, sy * sz + cy * sx * cz, cy * cx],
    ]
    cells = "".join(
        f"<R{i}{j}>{r[i][j]}</R{i}{j}>" for i in range(3) for j in range(3))
    return (f'<CoordinateFrame name="{name}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>'
            f"{cells}</CoordinateFrame>")


def p_color(name, rgb):
    r, g, b = (c / 255.0 for c in rgb)
    return f'<Color3 name="{name}"><R>{r}</R><G>{g}</G><B>{b}</B></Color3>'


def p_vector2(name, x, y):
    return f'<Vector2 name="{name}"><X>{x}</X><Y>{y}</Y></Vector2>'


def p_udim2(name, xs, xo, ys, yo):
    return (f'<UDim2 name="{name}"><XS>{xs}</XS><XO>{xo}</XO>'
            f"<YS>{ys}</YS><YO>{yo}</YO></UDim2>")


class Item:
    def __init__(self, class_name, name, props=None, children=None):
        self.class_name = class_name
        self.name = name
        self.props = [p_string("Name", name)] + list(props or [])
        self.children = list(children or [])

    def add(self, child):
        self.children.append(child)
        return child

    def render(self, indent=1):
        pad = "\t" * indent
        lines = [f'{pad}<Item class="{self.class_name}" referent="{_ref()}">',
                 f"{pad}\t<Properties>"]
        lines += [f"{pad}\t\t{prop}" for prop in self.props]
        lines.append(f"{pad}\t</Properties>")
        for child in self.children:
            lines.append(child.render(indent + 1))
        lines.append(f"{pad}</Item>")
        return "\n".join(lines)


def part(name, size, pos, color, material="SmoothPlastic", shape="Block",
         anchored=True, can_collide=True, transparency=0.0, children=None,
         class_name="Part", rot=(0, 0, 0)):
    # 0.0.40 akar pohon melayang: sumbu panjang Cylinder Roblox
    # adalah X, bukan Y. Semua silinder tanpa rotasi eksplisit di
    # builder ini dimaksudkan tegak (batang/tiang/disc datar):
    # tukar Size X<->Y dan putar Z 90 agar sumbu panjang jadi Y.
    if shape == "Cylinder" and tuple(rot) == (0, 0, 0):
        size = (size[1], size[0], size[2])
        rot = (0, 0, 90)
    props = [
        p_bool("Anchored", anchored),
        p_bool("CanCollide", can_collide),
        p_bool("CanQuery", can_collide or name.startswith("Minion")),
        p_bool("CanTouch", can_collide or name.startswith("Minion")),
        p_cframe("CFrame", *pos, rot=rot),
        p_color("Color", color),
        p_token("Material", MATERIAL[material]),
        p_float("Reflectance", 0),
        p_token("Shape", SHAPE[shape]),
        p_vector3("Size", *size),
        p_token("TopSurface", 0),
        p_token("BottomSurface", 0),
        p_float("Transparency", transparency),
    ]
    return Item(class_name, name, props, children)


# 0.0.13: model Blender ditanam langsung sebagai MeshPart di file place
# (Mesh asset hasil upload GLB), tidak lagi dimuat async via LoadAsset
# yang gagal/lambat di HP pengguna sehingga hanya tiang yang terlihat.
MESH_IDS = {}
_mesh_ids_file = ROOT / "mesh_asset_ids.json"
if _mesh_ids_file.exists():
    MESH_IDS = json.loads(_mesh_ids_file.read_text())
# 0.0.35 tugas D: mesh ornamen/stand/gerbang/minion tema per map.
_orn_ids_file = ROOT / "blender-v0035-ornamen" / "mesh_ids_0035_ornamen.json"
if _orn_ids_file.exists():
    MESH_IDS.update(json.loads(_orn_ids_file.read_text()))
# 0.0.35: bagian naga berengsel (body/sayap/ekor/rahang terpisah).
_drg_ids_file = ROOT / "blender-v0035" / "mesh_ids_0035.json"
if _drg_ids_file.exists():
    MESH_IDS.update(json.loads(_drg_ids_file.read_text()))
# 0.0.39: 60 varian naga + props (minion/telur/mesin/ornamen).
for _f in ("blender-v0039-dragons/mesh_ids_0039.json",
           "blender-v0039-props/mesh_ids_0039_props.json"):
    _p = ROOT / _f
    if _p.exists():
        MESH_IDS.update(json.loads(_p.read_text()))
DRAGON39_BOUNDS = {}
_p = ROOT / "blender-v0039-dragons" / "bounds.json"
if _p.exists():
    DRAGON39_BOUNDS = json.loads(_p.read_text())
# 0.0.43: God Limited/Exclusive rig lentur hidup semua map
# (menggantikan mesh chibi 0.0.39 untuk 12 varian itu saja).
_god_ids = ROOT / "blender-god-hidup-export" / "mesh_ids_god_hidup.json"
if _god_ids.exists():
    MESH_IDS.update(json.loads(_god_ids.read_text()))
_shrine_ids = ROOT / "blender-overhaul053" / "mesh_ids_053.json"
if _shrine_ids.exists():
    MESH_IDS.update(json.loads(_shrine_ids.read_text()))
_god_bounds = ROOT / "blender-god-hidup-export" / "bounds.json"
if _god_bounds.exists():
    DRAGON39_BOUNDS.update(json.loads(_god_bounds.read_text()))
PROP39_BOUNDS = {}
_p = ROOT / "blender-v0039-props" / "bounds.json"
if _p.exists():
    PROP39_BOUNDS = json.loads(_p.read_text())
DRAGON_BOUNDS = {}
_drg_bounds_file = ROOT / "blender-v0035" / "bounds.json"
if _drg_bounds_file.exists():
    DRAGON_BOUNDS = json.loads(_drg_bounds_file.read_text())
# Bounds dunia GLB (x, y, z) dari perhitungan node hierarchy.
MESH_BOUNDS = {
    "eggstand_pink": (8.54, 9.25, 8.35),
    "eggstand_gold": (8.54, 9.25, 8.35),
    "gate": (14.5, 14.57, 5.3),
    "house": (13.01, 9.0, 13.01),
    "tree": (6.5, 8.5, 5.14),
    "pine": (5.0, 8.57, 5.0),
    "crystal_ice": (6.39, 8.0, 4.58),
    "galaxy_crystal": (6.39, 8.0, 4.58),
    "lavarock": (6.3, 6.3, 5.8),
    "coral": (5.4, 6.12, 4.75),
    "cloud": (7.5, 6.31, 3.95),
    "minion": (2.749, 3.137, 1.79),
    "minion_elite": (3.079, 3.514, 2.05),
    # 0.0.23 naga chibi imut: lebar x tinggi x panjang (bounds GLB)
    "dragon": (3.867, 3.693, 3.577),
    "dragon1": (3.867, 3.693, 3.577), "dragon2": (4.067, 3.72, 3.577),
    "dragon3": (4.267, 3.581, 3.577), "dragon4": (4.467, 3.497, 3.577),
    "dragon5": (4.667, 3.525, 3.577), "dragon6": (4.867, 3.45, 3.577),
    # 0.0.35 tugas D (blender-v0035-ornamen/bounds.json)
    "orn1": (7.432, 8.545, 6.8), "orn2": (8.033, 8.467, 6.8),
    "orn3": (8.404, 8.097, 7.3), "orn4": (8.03, 6.807, 6.8),
    "orn5": (9.048, 8.425, 6.267), "orn6": (8.903, 8.347, 8.627),
    "minion1": (2.84, 3.222, 1.803), "minion2": (2.84, 3.11, 1.831),
    "minion3": (2.84, 3.21, 1.803), "minion4": (2.96, 3.34, 1.803),
    "minion5": (2.84, 3.398, 1.803), "minion6": (3.009, 3.033, 1.997),
    "minion_elite1": (3.124, 3.556, 2.059), "minion_elite2": (3.124, 3.709, 2.059),
    "minion_elite3": (3.124, 3.831, 2.059), "minion_elite4": (3.256, 4.513, 2.059),
    "minion_elite5": (3.124, 4.646, 2.059), "minion_elite6": (3.309, 3.597, 2.226),
    "stand_pink": (14.2, 14.6, 13.34), "stand_gold": (14.2, 14.59, 13.34),
    "shrine053": (4.9155, 6.04, 5.1078),  # Blender 0.0.53, 2684 tris
    "gate_chain": (41.4, 40.02, 9.161),
}
for _k, _v in PROP39_BOUNDS.items():
    MESH_BOUNDS[_k] = tuple(_v["bounds_rbx"])


def mesh_part(name, key, x, z, height, rot_y=0, base_y=-0.3, center_y=None):
    bounds = MESH_BOUNDS.get(key, MESH_BOUNDS["dragon"])
    scale = height / bounds[1]
    size = tuple(round(b * scale, 3) for b in bounds)
    y = center_y if center_y is not None else base_y + height / 2
    props = [
        p_bool("Anchored", True),
        p_bool("CanCollide", False),
        p_bool("CanQuery", False),
        p_bool("CanTouch", False),
        p_cframe("CFrame", x, y, z, rot=(0, rot_y, 0)),
        p_color("Color", (255, 255, 255)),
        p_token("Material", MATERIAL["SmoothPlastic"]),
        p_vector3("Size", *size),
        p_float("Transparency", 0),
        (f'<Content name="MeshId"><url>rbxassetid://'
         f'{MESH_IDS[key]}</url></Content>'),
        '<Content name="TextureID"><null></null></Content>',
    ]
    return Item("MeshPart", name, props)


def mesh_part_at(name, key, size, pos):
    """MeshPart ukuran/posisi eksplisit (rakitan bagian naga 0.0.35)."""
    props = [
        p_bool("Anchored", True),
        p_bool("CanCollide", False),
        p_bool("CanQuery", False),
        p_bool("CanTouch", False),
        p_cframe("CFrame", pos[0], pos[1], pos[2]),
        p_color("Color", (255, 255, 255)),
        p_token("Material", MATERIAL["SmoothPlastic"]),
        p_vector3("Size", *size),
        p_float("Transparency", 0),
        (f'<Content name="MeshId"><url>rbxassetid://'
         f'{MESH_IDS[key]}</url></Content>'),
        '<Content name="TextureID"><null></null></Content>',
    ]
    return Item("MeshPart", name, props)


def dragon_template(key, label):
    """Rakit naga dari bagian terpisah berengsel (0.0.35): Body,
    LeftWing/RightWing (engsel bahu), TailSeg1-3, LowerJaw.
    Posisi pusat bagian relatif pusat naga dari bounds.json:
    x=cx, y=cz-dragon_cz, z=cy-dragon_cy (wajah -Z Roblox)."""
    d = DRAGON_BOUNDS[key]
    dc = d["center_blender"]
    names = {"body": "Body", "wingL": "LeftWing", "wingR": "RightWing",
             "tail1": "TailSeg1", "tail2": "TailSeg2",
             "tail3": "TailSeg3", "jaw": "LowerJaw"}
    children = []
    for part, pname in names.items():
        b = d["parts"][part]
        c = b["center_blender"]
        pos = (round(c[0] - dc[0], 3), round(c[2] - dc[2], 3),
               round(c[1] - dc[1], 3))
        children.append(mesh_part_at(pname, f"{key}_{part}",
                                     b["bounds_rbx"], pos))
    return Item("Model", label, children=children)


def _offset_values(hinge, center):
    """Vector3Value anak part: server mengubahnya jadi attribute
    PivotOffset/CenterOffset ter-skala untuk engsel generik."""
    return [
        Item("Vector3Value", "PivotOffsetValue",
             [p_vector3("Value", *hinge)]),
        Item("Vector3Value", "CenterOffsetValue",
             [p_vector3("Value", *center)]),
    ]


RARITY_KEYS39 = ["basic", "uncommon", "rare", "epic", "legendary",
                 "mythical", "secret", "god_normal", "god_limited",
                 "god_exclusive"]


def dragon_template39(map_id, rarity_key):
    """Template naga 0.0.38 dinormalisasi: skala rarity terbake
    dibagi keluar agar ScaleTo server (0,19-0,74) yang menentukan
    ukuran tampil berjenjang. Bagian Body/LeftWing/RightWing/
    Tail/LowerJaw + engsel bahu/pangkal ekor/rahang."""
    key = f"d{map_id}_{rarity_key}"
    d = DRAGON39_BOUNDS[key]
    norm = 1.0 / d["scale"]
    names = {"body": "Body", "wingL": "LeftWing", "wingR": "RightWing",
             "tail": "Tail", "jaw": "LowerJaw"}
    children = []
    for part_key, pname in names.items():
        b = d["parts"][part_key]
        size = tuple(round(v * norm, 4) for v in b["bounds_rbx"])
        pos = tuple(round(v * norm, 4)
                    for v in b["pos_rbx_rel_dragon_center"])
        hinge = tuple(round(v * norm, 4)
                      for v in b["hinge_rbx_rel_dragon_center"])
        center = tuple(round(pos[i] - hinge[i], 4) for i in range(3))
        item = mesh_part_at(pname, f"{key}_{part_key}", size, pos)
        item.children.extend(_offset_values(hinge, center))
        children.append(item)
    return Item("Model", f"DragonTemplate{map_id}_{rarity_key}",
                children=children)


MINION_RARITIES39 = ["common", "uncommon", "rare", "epic",
                     "legendary", "mythical", "elite"]


def minion_template39(map_id, rarity_key):
    """Template minion 0.0.39: bagian berengsel dalam koordinat
    root (tanah y=0). Nama bagian yang dicari AnimClient:
    Body/LeftArm/RightArm/LeftFoot/RightFoot/Ornament."""
    names = {"body": "Body", "armL": "LeftArm", "armR": "RightArm",
             "footL": "LeftFoot", "footR": "RightFoot",
             "ornament": "Ornament"}
    children = []
    for part_key, pname in names.items():
        key = f"minion{map_id}_{rarity_key}_{part_key}"
        b = PROP39_BOUNDS[key]
        pos = tuple(b["center_rbx_rel_root"])
        hinge = tuple(b["hinge_rbx_rel_root"])
        center = tuple(round(pos[i] - hinge[i], 4) for i in range(3))
        item = mesh_part_at(pname, key, tuple(b["bounds_rbx"]), pos)
        item.children.extend(_offset_values(hinge, center))
        children.append(item)
    return Item("Model", f"MinionTemplate{map_id}_{rarity_key}",
                children=children)


def props039(ws):
    """0.0.39 ornamen alam per map (hanya sesuai tema, di plaza/
    tepi luar pagar farming), mesin gold World 4, kubah kaca
    transparan native. Telur mesh dipasang di egg_stand."""
    czs = {1: 0, 2: -200, 3: -400, 4: -600, 5: -800, 6: -1000}
    # spot plaza depan (z cz+18..cz+64) & tepi samping luar pagar
    spots = [(-70, 48), (66, 56), (-64, -56), (72, -44)]  # 0.0.42 asimetris tepi
    for mid, cz in czs.items():
        keys = sorted(k for k in PROP39_BOUNDS
                      if k.startswith(f"orn{mid}_"))
        for i, key in enumerate(keys[:4]):
            dx, dz = spots[i % len(spots)]
            h = min(7.0, max(3.0, PROP39_BOUNDS[key]["bounds_rbx"][1] * 2.2))
            ws.add(mesh_part(f"O39_{key}", key, dx, cz + dz, h,
                             rot_y=(i * 53 + mid * 29) % 360))
    # Mesin gold World 4 di plaza (kanan), part jangkar prompt.
    mx, mz = 58, -600 + 44
    ws.add(part("GoldDragonMachine", (11, 1.2, 10), (mx, 0.6, mz),
                (235, 165, 45), "Metal", "Cylinder"))
    ws.add(mesh_part("GoldMachineMesh", "goldmachine", mx, mz,
                     PROP39_BOUNDS["goldmachine"]["bounds_rbx"][1] * 1.6))
    ws.add(part("GoldMachineDome", (7.5, 7.5, 7.5), (mx, 6.4, mz),
                (180, 230, 255), "Glass", "Ball", can_collide=False,
                transparency=0.72))
    ws.children.extend(sign(
        "GoldMachineSign", (mx, 4.2, mz + 8),
        "MESIN NAGA GOLD\n10 naga biasa = 100%\nkurang = peluang sebanding",
        board=(200, 140, 20)))


def place_mesh_props(ws):
    """Semua prop Blender ikonik tertanam di Workspace (dulu placeAllProps
    di server via LoadAsset async)."""
    folder = ws.add(Item("Folder", "BlenderProps"))
    stands = [
        ("eggstand_pink", -40, 14), ("eggstand_gold", -40, -14),
        ("eggstand_pink", -58, -180), ("eggstand_gold", -58, -208),
        ("eggstand_pink", 230, -14), ("eggstand_gold", 245, -14),
        ("eggstand_gold", 275, -14), ("eggstand_pink", 290, -14),
    ]
    for cz in (-400, -600, -800, -1000):
        stands.append(("eggstand_pink", -58, cz + 20))
        stands.append(("eggstand_gold", -58, cz - 8))
    for x in (215, 245, 275, 305):
        stands.append(("eggstand_pink", x, -38))
        stands.append(("eggstand_gold", x, -64))
    # 0.0.22: stand mesh lama (telur besar seperti mangkuk terbalik)
    # tidak lagi dipasang; egg_stand() membangun telur tegak gaya
    # Pet Simulator di atas podium prompt.
    gates = [(0, -80), (0, -266)] + [(0, cz - 66)
                                     for cz in (-400, -600, -800)]
    for i, (x, z) in enumerate(gates):
        folder.add(mesh_part(f"Prop_gate_{i}", "gate", x, z, 13))
    for cz in (0, -200, -400, -600, -800, -1000):
        folder.add(mesh_part(f"Prop_farmgate_{cz}", "gate", 0, cz - 26, 10))
    folder.add(mesh_part("Prop_house_1", "house", 68, 34, 10, rot_y=90))
    folder.add(mesh_part("Prop_house_home", "house", 322, -16, 11,
                         rot_y=-90))
    trees = [(-76, 52), (76, -52), (-76, -52), (-76, 8), (76, 8),
             (204, 28), (316, 28), (204, -54), (316, -54)]
    for i, (x, z) in enumerate(trees):
        folder.add(mesh_part(f"Prop_tree_{i}", "tree", x, z, 8,
                             rot_y=x * 3 % 360))
    for i, (x, z) in enumerate([(202, -70), (318, -70), (198, 52),
                                (322, 52)]):
        folder.add(mesh_part(f"Prop_tree_home{i}", "tree", x, z, 9,
                             rot_y=15 if x < 260 else -15))
    themes = [("pine", -200, 11), ("lavarock", -400, 8.5),
              ("coral", -600, 8.5), ("cloud", -800, 8),
              ("galaxy_crystal", -1000, 9.5)]
    for key, cz, height in themes:
        # 0.0.29: sepasang prop tema simetris saja per map.
        for i, (dx, dz) in enumerate([(-72, 40), (72, 40)]):
            folder.add(mesh_part(f"Prop_{key}_{i}", key, dx, cz + dz,
                                 height, rot_y=dx + dz))
    folder.add(mesh_part("Prop_crystal_l", "crystal_ice", -46, -148, 8,
                         rot_y=20))
    folder.add(mesh_part("Prop_crystal_r", "crystal_ice", 46, -148, 8,
                         rot_y=-20))
    plaza = [("tree", 0), ("pine", -200), ("lavarock", -400),
             ("coral", -600), ("cloud", -800), ("galaxy_crystal", -1000)]
    for key, cz in plaza:
        # 0.0.17: prop plaza menjauh dari tengah + lebih kecil agar
        # tidak menutupi spawn/stand/gerbang dari kamera HP.
        for i, (dx, dz, h, r) in enumerate([(-56, 58, 6.5, 25),
                                            (56, 58, 6.5, -25)]):
            folder.add(mesh_part(f"Prop_plaza_{key}_{i}", key, dx, cz + dz,
                                 h, rot_y=r))
    return folder


def ui_corner(radius=14):
    return Item("UICorner", "UICorner", [p_udim("CornerRadius", 0, radius)])


def p_udim(name, scale, offset):
    return f'<UDim name="{name}"><S>{scale}</S><O>{offset}</O></UDim>'


def ui_stroke(color=(255, 255, 255), thickness=3):
    return Item("UIStroke", "UIStroke", [
        p_color("Color", color),
        p_float("Thickness", thickness),
        p_token("ApplyStrokeMode", 1),
    ])


def ui_gradient(top, bottom):
    def seq(c):
        return " ".join(str(round(v / 255, 4)) for v in c)
    return Item("UIGradient", "UIGradient", [
        (f'<ColorSequence name="Color">0 {seq(top)} 0 '
         f'1 {seq(bottom)} 0</ColorSequence>'),
        p_float("Rotation", 90),
    ])


def int_value(name, value):
    return Item("IntValue", name, [p_int("Value", value)])


def sign(name, pos, text, color=(255, 255, 255), board=(124, 77, 255)):
    label = Item("TextLabel", "SignText", [
        p_udim2("Size", 1, 0, 1, 0),
        p_float("BackgroundTransparency", 1),
        p_string("Text", text),
        p_color("TextColor3", color),
        p_token("Font", FONT_FREDOKA),
        p_bool("TextScaled", True),
        p_float("TextStrokeTransparency", 0.25),
    ])
    panel = Item("Frame", "Panel", [
        p_udim2("Size", 1, 0, 1, 0),
        p_color("BackgroundColor3", board),
        p_float("BackgroundTransparency", 0.08),
        p_int("BorderSizePixel", 0),
    ], [ui_corner(26), ui_stroke((255, 255, 255), 5),
        ui_gradient(board, tuple(max(0, c - 55) for c in board)), label])
    billboard = Item("BillboardGui", "SignGui", [
        p_udim2("Size", 7.2, 0, 2.0, 0),  # 0.0.48 papan besar terbaca ala Pet Sim
        p_vector3("StudsOffset", 0, 3.1, 0),
        p_bool("AlwaysOnTop", False),
        p_float("MaxDistance", 115),
    ], [panel])
    post = part(name + "Post", (0.7, 3.4, 0.7), (pos[0], 1.7, pos[2]),
                (146, 102, 66), "Wood", "Cylinder", can_collide=False)
    board_part = part(name, (10, 5, 0.6), pos, board, "SmoothPlastic",
                      transparency=1, can_collide=False, children=[billboard])
    return [post, board_part]


def breakable(name, size, pos, color, material, shape, health, gold,
              gems=0, respawn=8, can_collide=True):
    children = [
        int_value("MaxHealth", health),
        int_value("RewardGold", gold),
        int_value("RewardGems", gems),
        int_value("RespawnSeconds", respawn),
    ]
    is_coin = "Coin" in name
    if is_coin:
        # Koin pipih menghadap pemain dengan lingkaran dalam yang lebih terang.
        inner = tuple(min(255, c + 35) for c in color)
        children.append(part(name + "Inner", (size[0] * 0.68, 0.78, size[0] * 0.68),
                             pos, inner, "Neon", "Cylinder",
                             can_collide=False, rot=(90, 0, 0)))
        return part(name, (size[0], 0.7, size[0]), pos, color, "Metal",
                    "Cylinder", can_collide=False, children=children,
                    rot=(90, 0, 0))
    # Peti: tutup melengkung, pita emas, dan gembok.
    x, y, z = pos
    children.append(part(name + "Lid", (size[0], 1.5, size[2]),
                         (x, y + size[1] / 2 - 0.2, z),
                         tuple(max(0, c - 25) for c in color),
                         "WoodPlanks", "Cylinder", can_collide=False,
                         rot=(0, 0, 90)))
    children.append(part(name + "Band", (1.1, size[1] + 0.25, size[2] + 0.25),
                         pos, (255, 205, 60), "Metal", can_collide=False))
    children.append(part(name + "Lock", (1.3, 1.5, 0.5),
                         (x, y + 0.35, z + size[2] / 2 + 0.2),
                         (255, 225, 90), "Neon", "Ball", can_collide=False))
    return part(name, size, pos, color, material, shape,
                can_collide=can_collide, children=children)


def decor(ws):
    """Dekorasi pastel membulat gaya simulator untuk kedua dunia."""
    import math
    # Ubin jalan warna-warni berselang-seling menuju gerbang.
    tile_colors = [(255, 213, 128), (255, 183, 197), (168, 230, 207),
                   (170, 210, 255)]
    for i in range(11):
        ws.add(part(f"PathTile{i}", (11, 0.24, 8), (0, 0.12, 30 - i * 8),
                    tile_colors[i % 4], "SmoothPlastic", can_collide=False))
    # Pagar rendah membulat mengelilingi Dunia 1.
    for i in range(-3, 4):
        for x, z in [(i * 20, 62), (i * 20, -62)]:
            ws.add(part(f"FencePost{i}_{z}", (1.1, 3.2, 1.1), (x, 1.6, z),
                        (255, 255, 255), "SmoothPlastic", "Cylinder",
                        can_collide=False))
            ws.add(part(f"FenceBall{i}_{z}", (1.7, 1.7, 1.7), (x, 3.6, z),
                        (255, 138, 188), "SmoothPlastic", "Ball",
                        can_collide=False))
    for z in range(-40, 61, 20):
        for x in (-62, 62):
            ws.add(part(f"FencePost{x}_{z}", (1.1, 3.2, 1.1), (x, 1.6, z),
                        (255, 255, 255), "SmoothPlastic", "Cylinder",
                        can_collide=False))
            ws.add(part(f"FenceBall{x}_{z}", (1.7, 1.7, 1.7), (x, 3.6, z),
                        (255, 138, 188), "SmoothPlastic", "Ball",
                        can_collide=False))
    # Bunga-bunga kecil tersebar.
    flower_colors = [(255, 105, 180), (255, 215, 64), (186, 104, 255),
                     (255, 138, 101), (100, 220, 255)]
    spots = [(-20, 44), (20, 44), (-38, 34), (38, 34), (-24, -2), (24, -2),
             (-50, -34), (50, -34), (-34, -44), (34, -44), (-56, 4), (56, 4),
             ]
    for i, (x, z) in enumerate(spots):
        ws.add(part(f"FlowerStem{i}", (0.35, 1.6, 0.35), (x, 0.8, z),
                    (76, 175, 80), "SmoothPlastic", "Cylinder",
                    can_collide=False))
        ws.add(part(f"FlowerHead{i}", (1.7, 1.7, 1.7), (x, 2.0, z),
                    flower_colors[i % 5], "SmoothPlastic", "Ball",
                    can_collide=False))
        ws.add(part(f"FlowerCore{i}", (0.8, 0.8, 0.8), (x, 2.45, z),
                    (255, 248, 200), "Neon", "Ball", can_collide=False))
    # Awan membulat melayang.
    for i, (x, y, z, sc) in enumerate([(-45, 34, 20, 1.0), (40, 38, -15, 1.25),
                                       (-25, 42, -55, 0.9), (48, 36, 45, 0.85),
                                       (-40, 36, -130, 1.1), (42, 40, -160, 1.0)]):
        for j, (dx, dy, r) in enumerate([(0, 0, 7), (-6, -1, 5), (6, -1, 5.5)]):
            ws.add(part(f"Cloud{i}_{j}", (r * 2 * sc, r * 1.15 * sc, r * 1.5 * sc),
                        (x + dx * sc, y + dy * sc, z), (255, 255, 255),
                        "SmoothPlastic", "Ball", can_collide=False,
                        transparency=0.12))
    # Pelangi melengkung di belakang gerbang.
    rainbow = [(255, 90, 90), (255, 165, 60), (255, 225, 80),
               (110, 220, 120), (90, 170, 255), (175, 110, 255)]
    for band, color in enumerate(rainbow):
        radius = 30 - band * 2.2
        for step in range(9):
            ang = math.pi * step / 8
            x = math.cos(ang) * radius
            y = math.sin(ang) * radius * 0.72
            ws.add(part(f"Rainbow{band}_{step}", (4.6, 2.1, 2.1),
                        (x, y + 1, -60), color, "SmoothPlastic",
                        can_collide=False, rot=(0, 0, math.degrees(ang) - 90)))
    # Kristal es Dunia 2.
    for i, (x, z, h) in enumerate([(-34, -104, 7), (34, -104, 6),
                                   (-48, -140, 9), (48, -140, 8),
                                   (-20, -172, 6), (20, -172, 7)]):
        ws.add(part(f"Crystal{i}", (2.4, h, 2.4), (x, h / 2, z),
                    (140, 230, 255), "Neon", "Wedge", can_collide=False,
                    rot=(0, i * 40, 8)))
    # Gunung salju membulat Dunia 2.
    for i, (x, z, r) in enumerate([(-52, -168, 16), (52, -168, 18),
                                   (0, -182, 22)]):
        ws.add(part(f"SnowHill{i}", (r * 2, r * 0.9, r * 2), (x, 0, z),
                    (235, 246, 255), "SmoothPlastic", "Ball",
                    can_collide=False))


def egg_stand(ws, prefix, x, z, egg_color, spot_color, sign_text,
              locked=False):
    """0.0.35 stand telur ala target: SATU mesh Blender (podium emas
    bertingkat berlaurel + permata, 4 tiang emas, kanopi bergaris
    berenda bola, bunting, rak telur mini, peti kayu) + telur tegak
    berbintik besar di sarang (gold = emas metalik + mahkota +
    permata) + papan persen drop LENGKAP terbaca. Part bernama
    `prefix` tetap ada sebagai jangkar prompt hatch server."""
    is_gold = egg_color == (255, 205, 60)
    # Jangkar prompt (podium bawah, menyatu visual dengan mesh).
    ws.add(part(prefix, (7.2, 1.2, 7.2), (x, 0.6, z),
                (150, 150, 165) if locked else (235, 165, 45),
                "Metal", "Cylinder"))
    # 0.0.43 proporsi diperkecil thd karakter (~5 stud): stand
    # 14,6 -> 10,2 stud, telur 6,4 -> 3,6 stud (normal+gold).
    ws.add(mesh_part(prefix + "StallMesh",
                     "stand_gold" if is_gold else "stand_pink",
                     x, z, 10.2))
    # 0.0.39 telur mesh Blender 12 varian (biasa/gold per map,
    # termasuk podium mini + ornamen tema + mahkota gold).
    _m = re.search(r"(\d)$", prefix)
    _map = int(_m.group(1)) if _m else 1
    _key = f"{'egggold' if is_gold else 'egg'}{_map}"
    if _key in MESH_IDS:
        ws.add(mesh_part(prefix + "EggMesh", _key, x, z, 3.6,
                         base_y=0.9))
    else:
        ws.add(part(prefix + "Egg", (2.1, 2.7, 2.1), (x, 2.6, z),
                    (255, 205, 60) if is_gold else egg_color,
                    "Metal" if is_gold else "SmoothPlastic", "Ball",
                    can_collide=False))
    # Sorot cahaya lembut ke atas (penanda stand dari jauh).
    _beam = part(prefix + "Beam", (1.4, 7, 1.4), (x, 12.2, z),
                (255, 215, 80) if is_gold else (255, 140, 210),
                "Neon", "Cylinder", can_collide=False, transparency=0.88)
    _sparkles(_beam, (255, 225, 130) if is_gold else (255, 190, 230),
              rate=5 if is_gold else 3)
    _beam.children.append(Item("PointLight", "EggGlow", [
        p_color("Color", (255, 215, 120) if is_gold else (255, 170, 220)),
        p_float("Brightness", 0.7), p_float("Range", 16)]))
    ws.add(_beam)
    # Papan persen drop LENGKAP (rarity terlindungi pemilik, persis
    # GameConfig.Rarities) — besar, kontras, terbaca di HP.
    drop_text = ("TELUR GOLD - Naga Emas 1,5-1,7x\n" if is_gold else "PELUANG TETAS\n") \
        + "Basic 60% - Uncommon 25%\n" \
        + "Rare 13,5% - Epic 1,35%\n" \
        + "Legendary 0,135%\n" \
        + "Mythical 0,0135% - Secret 0,00135%"
    drop_label = Item("TextLabel", "DropText", [
        p_udim2("Size", 1, 0, 1, 0),
        p_float("BackgroundTransparency", 1),
        p_string("Text", drop_text),
        p_color("TextColor3", (255, 255, 255)),
        p_token("Font", FONT_FREDOKA),
        p_bool("TextScaled", True),
        p_float("TextStrokeTransparency", 0.35),
    ])
    drop_panel = Item("Frame", "Panel", [
        p_udim2("Size", 1, 0, 1, 0),
        p_color("BackgroundColor3", (52, 34, 110)),
        p_float("BackgroundTransparency", 0.05),
        p_int("BorderSizePixel", 0),
    ], [ui_corner(18), ui_stroke((255, 215, 80), 4), drop_label])
    drop_gui = Item("BillboardGui", "DropGui", [
        p_udim2("Size", 6.4, 0, 2.15, 0),
        p_vector3("StudsOffset", 0, 0, 0),
        p_bool("AlwaysOnTop", False),
        p_float("MaxDistance", 95),
    ], [drop_panel])
    ws.add(part(prefix + "DropBoard", (7, 2.4, 0.5), (x, 10.6, z + 4.2),
                (52, 34, 110), "SmoothPlastic", transparency=1,
                can_collide=False, children=[drop_gui]))
    ws.children.extend(sign(prefix + "Sign", (x, 2.3, z + 5.6), sign_text,
                            board=(90, 90, 110) if locked else (236, 64, 170)))


def _tree(ws, name, x, z, leaf, scale=1.0, trunk=(146, 102, 66), base_y=0):
    ws.add(part(name + "Trunk", (1.6 * scale, 6 * scale, 1.6 * scale),
                (x, base_y + 3 * scale, z), trunk, "Wood", "Cylinder",
                can_collide=False))
    for i, (dy, r) in enumerate([(7.5, 4.6), (10, 3.6), (12.2, 2.5)]):
        ws.add(part(f"{name}Leaf{i}", (r * 2 * scale, r * 1.5 * scale,
                    r * 2 * scale), (x, base_y + dy * scale, z), leaf,
                    "SmoothPlastic", "Ball", can_collide=False))
    for i, (dx, dy, dz) in enumerate([(-3, 8, -2), (3.2, 9, -1)]):
        ws.add(part(f"{name}Fruit{i}", (0.9, 0.9, 0.9),
                    (x + dx * scale, base_y + dy * scale, z + dz * scale),
                    (255, 90, 120), "Neon", "Ball", can_collide=False))


def _lamp(ws, name, x, z, color=(255, 225, 150)):
    ws.add(part(name + "Post", (0.55, 6.5, 0.55), (x, 3.25, z),
                (70, 75, 105), "Metal", "Cylinder", can_collide=False))
    ws.add(part(name + "Globe", (1.9, 1.9, 1.9), (x, 7.1, z), color,
                "Neon", "Ball", can_collide=False))
    ws.add(part(name + "Cap", (2.6, 1.1, 2.6), (x, 8.2, z),
                (124, 77, 255), "SmoothPlastic", "Cylinder",
                can_collide=False))


def _house(ws, name, x, z, wall, roof, scale=1.0):
    w, h, d = 16 * scale, 10 * scale, 14 * scale
    ws.add(part(name + "Walls", (w, h, d), (x, h / 2, z), wall,
                "SmoothPlastic"))
    ws.add(part(name + "RoofL", (w * 0.72, 1.2, d + 3),
                (x - w * 0.24, h + 2.6 * scale, z), roof, "SmoothPlastic",
                rot=(0, 0, 38)))
    ws.add(part(name + "RoofR", (w * 0.72, 1.2, d + 3),
                (x + w * 0.24, h + 2.6 * scale, z), roof, "SmoothPlastic",
                rot=(0, 0, -38)))
    ws.add(part(name + "Door", (3.4, 6, 0.6), (x, 3, z + d / 2 + 0.3),
                (120, 76, 48), "Wood", can_collide=False))
    ws.add(part(name + "Knob", (0.55, 0.55, 0.55),
                (x + 1.1, 3, z + d / 2 + 0.75), (255, 215, 80), "Neon",
                "Ball", can_collide=False))
    for i, dx in enumerate([-w * 0.32, w * 0.32]):
        ws.add(part(f"{name}Window{i}", (3.2, 3.2, 0.5),
                    (x + dx, h * 0.62, z + d / 2 + 0.28),
                    (255, 240, 180), "Neon", can_collide=False))
        ws.add(part(f"{name}Sill{i}", (4, 0.6, 1),
                    (x + dx, h * 0.62 - 2, z + d / 2 + 0.5),
                    (255, 255, 255), "SmoothPlastic", can_collide=False))
    ws.add(part(name + "Chimney", (2.2, 5, 2.2),
                (x + w * 0.3, h + 4.5 * scale, z - 2), (170, 120, 110),
                "Brick", can_collide=False))
    for i in range(2):
        ws.add(part(f"{name}Smoke{i}", (1.6 + i, 1.6 + i, 1.6 + i),
                    (x + w * 0.3 + i * 0.8, h + 8 + i * 1.8, z - 2),
                    (255, 255, 255), "SmoothPlastic", "Ball",
                    can_collide=False, transparency=0.35))


def _tower(ws, name, x, z, wall, roof, height=20):
    ws.add(part(name + "Body", (8, height, 8), (x, height / 2, z), wall,
                "SmoothPlastic", "Cylinder"))
    ws.add(part(name + "Roof", (11, 7, 11), (x, height + 3.2, z), roof,
                "SmoothPlastic", "Cylinder"))
    ws.add(part(name + "Spire", (0.5, 6, 0.5), (x, height + 9, z),
                (255, 215, 80), "Metal", "Cylinder", can_collide=False))
    ws.add(part(name + "Flag", (4.4, 2.2, 0.35), (x + 2.4, height + 10.6, z),
                (255, 105, 180), "SmoothPlastic", can_collide=False,
                rot=(0, 0, -6)))
    for i, dy in enumerate([height * 0.45, height * 0.72]):
        ws.add(part(f"{name}Window{i}", (2.2, 3.4, 0.5),
                    (x, dy, z + 4.05), (255, 240, 180), "Neon",
                    can_collide=False))


def _fountain(ws, name, x, z):
    ws.add(part(name + "Basin", (13, 1.8, 13), (x, 0.9, z),
                (210, 225, 245), "SmoothPlastic", "Cylinder"))
    ws.add(part(name + "Water", (11.4, 0.7, 11.4), (x, 1.75, z),
                (110, 215, 255), "Neon", "Cylinder", can_collide=False,
                transparency=0.25))
    ws.add(part(name + "Pillar", (1.8, 6, 1.8), (x, 4.4, z),
                (225, 235, 250), "SmoothPlastic", "Cylinder",
                can_collide=False))
    ws.add(part(name + "TopBowl", (6, 1.1, 6), (x, 7.6, z),
                (210, 225, 245), "SmoothPlastic", "Cylinder",
                can_collide=False))
    ws.add(part(name + "Jet", (1.1, 4.6, 1.1), (x, 10.2, z),
                (170, 235, 255), "Neon", "Cylinder", can_collide=False,
                transparency=0.3))
    for i in range(2):
        import math
        ang = i * math.pi
        ws.add(part(f"{name}Drop{i}", (0.85, 1.5, 0.85),
                    (x + math.cos(ang) * 3.4, 8.6, z + math.sin(ang) * 3.4),
                    (170, 235, 255), "Neon", "Ball", can_collide=False,
                    transparency=0.25))


def decor2(ws):
    """Lapisan visual besar: plaza, bangunan, menara, air mancur, aurora."""
    import math
    # Plaza spawn melingkar berlapis
    for i, (r, color) in enumerate([(26, (255, 240, 214)),
                                    (20, (255, 213, 225)),
                                    (14, (205, 240, 255))]):
        ws.add(part(f"PlazaRing{i}", (r * 2, 0.22 + i * 0.05, r * 2),
                    (0, 0.11 + i * 0.03, 38), color, "SmoothPlastic",
                    "Cylinder", can_collide=False))
    _fountain(ws, "SpawnFountain", -24, 46)
    _fountain(ws, "HomeFountain", 260, 24)
    # Rumah & kios di Map 1
    _house(ws, "MeadowHouse", -50, 48, (255, 244, 224), (255, 120, 150), 0.9)
    _house(ws, "MeadowHouse2", 52, 52, (224, 242, 255), (124, 77, 255), 0.8)
    for i, (x, z, color) in enumerate([(-44, 18, (255, 150, 90)),
                                       (44, 18, (90, 210, 190))]):
        ws.add(part(f"Stall{i}Counter", (11, 3.4, 5), (x, 1.7, z),
                    (255, 250, 240), "WoodPlanks"))
        for j, dx in enumerate([-5, 5]):
            ws.add(part(f"Stall{i}Post{j}", (0.7, 8, 0.7),
                        (x + dx, 4, z - 2.4), (146, 102, 66), "Wood",
                        "Cylinder", can_collide=False))
        for j in range(5):
            ws.add(part(f"Stall{i}Awning{j}", (2.5, 0.5, 8),
                        (x - 5 + j * 2.5, 8.4, z),
                        color if j % 2 == 0 else (255, 255, 255),
                        "SmoothPlastic", can_collide=False, rot=(14, 0, 0)))
        for j, dx in enumerate([-3.4, 0, 3.4]):
            ws.add(part(f"Stall{i}Egg{j}", (1.9, 2.5, 1.9),
                        (x + dx, 4.7, z), (255, 200, 235), "SmoothPlastic",
                        "Ball", can_collide=False))
    # Menara gerbang kastel
    _tower(ws, "GateTowerL", -17, -54, (235, 232, 255), (124, 77, 255), 24)
    _tower(ws, "GateTowerR", 17, -54, (235, 232, 255), (124, 77, 255), 24)
    # Pohon besar & lampu di sepanjang jalan
    _tree(ws, "BigTreeL", -56, 24, (86, 204, 120), 1.25)
    _tree(ws, "BigTreeR", 56, 24, (255, 170, 210), 1.15)
    _tree(ws, "TreeA", -56, -44, (110, 220, 150), 1.0)
    _tree(ws, "TreeB", 56, -44, (86, 204, 120), 1.05)
    for i, (x, z) in enumerate([(-9, 30), (9, 30), (-9, 6), (9, 6),
                                (-9, -18), (9, -18), (-9, -38), (9, -38)]):
        _lamp(ws, f"PathLamp{i}", x, z)
    # Bukit & gunung latar Map 1
    for i, (x, z, r, color) in enumerate([
            (-78, -30, 26, (150, 230, 160)), (78, -30, 30, (140, 225, 170)),
            (-80, 45, 24, (170, 235, 180)), (80, 45, 26, (150, 230, 160))]):
        ws.add(part(f"Hill{i}", (r * 2, r * 0.85, r * 2), (x, -2, z), color,
                    "SmoothPlastic", "Ball", can_collide=False))
    for i, (x, z) in enumerate([(-70, -78), (0, -92), (70, -78)]):
        ws.add(part(f"Mountain{i}", (46, 52, 46), (x, 20, z),
                    (165, 180, 220), "SmoothPlastic", "Cylinder",
                    can_collide=False))
        ws.add(part(f"MountainSnow{i}", (20, 22, 20), (x, 40, z),
                    (255, 255, 255), "SmoothPlastic", "Cylinder",
                    can_collide=False))
    # Air terjun kecil dari bukit kiri
    ws.add(part("Waterfall", (7, 22, 1.2), (-63, 10, 18),
                (140, 225, 255), "Neon", can_collide=False, transparency=0.35))
    ws.add(part("WaterfallPool", (16, 0.8, 12), (-58, 0.4, 18),
                (140, 225, 255), "Neon", "Cylinder", can_collide=False,
                transparency=0.3))
    # Pulau melayang kecil dengan pohon
    for i, (x, y, z) in enumerate([(-58, 40, -34), (58, 44, -20),
                                   (34, 48, 34)]):
        ws.add(part(f"Island{i}Top", (17, 2.4, 17), (x, y, z),
                    (140, 230, 150), "SmoothPlastic", "Cylinder",
                    can_collide=False))
        ws.add(part(f"Island{i}Under", (11, 9, 11), (x, y - 5.4, z),
                    (190, 160, 140), "SmoothPlastic", "Cylinder",
                    can_collide=False))
        _tree(ws, f"IslandTree{i}", x, z, (255, 190, 220), 0.62, base_y=y + 1)
    # Dunia 2: kastel es, pinus salju, danau beku, aurora
    _tower(ws, "IceTowerL", -24, -176, (215, 240, 255), (90, 180, 255), 26)
    _tower(ws, "IceTowerR", 24, -176, (215, 240, 255), (90, 180, 255), 26)
    ws.add(part("IceCastleWall", (42, 15, 6), (0, 7.5, -178),
                (225, 245, 255), "SmoothPlastic"))
    ws.add(part("IceCastleGate", (11, 12, 1.4), (0, 6, -174.6),
                (90, 160, 230), "Neon", can_collide=False, transparency=0.25))
    for i, (x, z) in enumerate([(-52, -104), (52, -104), (-54, -150),
                                (54, -150), (-30, -168), (30, -168)]):
        ws.add(part(f"PineTrunk{i}", (1.4, 5, 1.4), (x, 2.5, z),
                    (110, 80, 60), "Wood", "Cylinder", can_collide=False))
        for j, (dy, r) in enumerate([(7, 5), (10.5, 3.8), (13.5, 2.6)]):
            ws.add(part(f"Pine{i}_{j}", (r * 2, 4.6, r * 2), (x, dy, z),
                        (70, 170, 150) if j < 2 else (235, 250, 255),
                        "SmoothPlastic", "Cylinder", can_collide=False))
    ws.add(part("FrozenLake", (34, 0.5, 22), (0, 0.26, -146),
                (190, 235, 255), "Neon", "Cylinder", can_collide=False,
                transparency=0.2))
    for i, color in enumerate([(110, 255, 190), (140, 220, 255),
                               (210, 140, 255)]):
        for step in range(6):
            x = -64 + step * 25.6
            y = 58 + i * 5 + math.sin(step * 0.9 + i) * 4
            ws.add(part(f"Aurora{i}_{step}", (17, 3.2, 0.8), (x, y, -196),
                        color, "Neon", can_collide=False, transparency=0.55,
                        rot=(0, 0, math.degrees(math.cos(step * 0.9 + i)) * 0.35)))
    for i, (x, z) in enumerate([(-12, -108), (12, -108), (-12, -132),
                                (12, -132)]):
        _lamp(ws, f"IceLamp{i}", x, z, (190, 240, 255))
    # World Home: rumah cozy besar + taman
    _house(ws, "HomeHouse", 260, -52, (255, 240, 230), (255, 105, 160), 1.35)
    _tree(ws, "HomeTreeL", 206, -6, (255, 170, 210), 1.2)
    _tree(ws, "HomeTreeR", 314, -6, (140, 230, 170), 1.2)
    for i, (x, z) in enumerate([(232, 30), (288, 30), (232, 2), (288, 2)]):
        _lamp(ws, f"HomeLamp{i}", x, z, (255, 215, 235))
    for i in range(9):
        ws.add(part(f"HomePath{i}", (9, 0.24, 6.4),
                    (260, 0.12, 42 - i * 6.4),
                    (255, 225, 238) if i % 2 == 0 else (225, 240, 255),
                    "SmoothPlastic", can_collide=False))


def _sparkles(parent_part, color=(255, 235, 170), rate=7):
    emitter = Item("ParticleEmitter", "Sparkles", [
        p_float("Rate", rate),
        ("<NumberRange name=\"Lifetime\">0.7 1.4</NumberRange>"),
        ("<NumberRange name=\"Speed\">1.2 2.4</NumberRange>"),
        p_float("SpreadAngle", 0),
        ("<Vector2 name=\"SpreadAngle\"><X>35</X><Y>35</Y></Vector2>"),
        (f'<ColorSequence name="Color">0 {color[0]/255} {color[1]/255} '
         f'{color[2]/255} 0 1 1 1 1 0</ColorSequence>'),
        p_float("LightEmission", 1),
    ])
    parent_part.children.append(emitter)
    return parent_part


def decor3(ws):
    """Kedalaman 3D: kontur tanah, rumput, batu, tangga, kilau partikel."""
    import math
    import random
    rng = random.Random(42)
    # Kontur tanah landai di tepi-tepi Map 1 dan World Home
    for i in range(12):
        ang = i / 12 * math.pi * 2
        x, z = math.cos(ang) * 58, math.sin(ang) * 58
        r = rng.uniform(7, 13)
        ws.add(part(f"Contour{i}", (r * 2, r * 0.42, r * 2), (x, -0.8, z),
                    (116, 208, 124), "SmoothPlastic", "Ball",
                    can_collide=False))
    for i in range(8):
        ang = i / 8 * math.pi * 2
        x, z = 260 + math.cos(ang) * 58, math.sin(ang) * 44
        r = rng.uniform(6, 11)
        ws.add(part(f"HomeContour{i}", (r * 2, r * 0.4, r * 2),
                    (x, -0.8, z), (216, 205, 250), "SmoothPlastic", "Ball",
                    can_collide=False))
    # Rumpun rumput dan batu kecil tersebar (hindari jalan tengah)
    for i in range(14):
        x = rng.uniform(-58, 58)
        z = rng.uniform(-58, 58)
        if abs(x) < 8 or (abs(x + 28) < 9 and abs(z - 8) < 9):
            continue
        h = rng.uniform(0.9, 1.7)
        ws.add(part(f"Grass{i}", (0.55, h, 0.55), (x, h / 2, z),
                    (74, 190, 96), "SmoothPlastic", "Wedge",
                    can_collide=False, rot=(rng.uniform(-14, 14), 0,
                                           rng.uniform(-14, 14))))
    for i in range(6):
        x = rng.uniform(-58, 58)
        z = rng.uniform(-58, 58)
        if abs(x) < 8:
            continue
        r = rng.uniform(0.7, 1.9)
        ws.add(part(f"Pebble{i}", (r * 1.5, r, r * 1.3), (x, r * 0.32, z),
                    (196, 200, 212), "SmoothPlastic", "Ball",
                    can_collide=False, rot=(0, rng.uniform(0, 180), 0)))
    # Batu pijakan timbul di sepanjang jalan
    for i in range(8):
        z = 34 - i * 10.8
        for j, dx in enumerate([-3.2, 3.2]):
            ws.add(part(f"StepStone{i}_{j}", (3.6, 0.55, 3.6),
                        (dx, 0.28, z), (255, 246, 230), "SmoothPlastic",
                        "Cylinder", can_collide=False))
    # Tangga naik ke stand telur dan pad Rebirth
    for name, x, z in [("EggStairs", -28, 15.5), ("RebirthStairs", 28, 15.5),
                       ("W2EggStairs", -40, -114.5)]:
        for step in range(3):
            ws.add(part(f"{name}{step}", (7 - step * 1.2, 0.55, 1.7),
                        (x, 0.28 + step * 0.5, z - step * 1.55),
                        (255, 255, 255), "SmoothPlastic", can_collide=False))
    # Rel pagar penghubung antar tiang (depan & belakang Map 1)
    for z in (62, -62):
        ws.add(part(f"FenceRail{z}", (124, 0.55, 0.55), (0, 2.5, z),
                    (255, 255, 255), "SmoothPlastic", can_collide=False))
    for x in (-62, 62):
        ws.add(part(f"FenceRail{x}", (0.55, 0.55, 124), (x, 2.5, 0),
                    (255, 255, 255), "SmoothPlastic", can_collide=False))
    # Gundukan salju dan bongkahan es Dunia 2
    for i in range(10):
        x = rng.uniform(-50, 50)
        z = rng.uniform(-172, -96)
        if abs(x) < 9:
            continue
        r = rng.uniform(2.5, 6)
        ws.add(part(f"SnowMound{i}", (r * 2, r * 0.55, r * 2), (x, -0.4, z),
                    (240, 250, 255), "SmoothPlastic", "Ball",
                    can_collide=False))
    for i in range(8):
        x = rng.uniform(-50, 50)
        z = rng.uniform(-170, -98)
        if abs(x) < 9:
            continue
        h = rng.uniform(1.6, 4.2)
        ws.add(part(f"IceShard{i}", (1.3, h, 1.3), (x, h / 2, z),
                    (175, 232, 255), "Neon", "Wedge", can_collide=False,
                    rot=(rng.uniform(-12, 12), rng.uniform(0, 180), 0)))
    # Kilau partikel di telur pajangan dan air mancur
    for child in list(ws.children):
        if child.name.endswith("Egg") and child.class_name == "Part":
            _sparkles(child, (255, 220, 245), 2)
        if child.name in ("SpawnFountainJet", "HomeFountainJet"):
            _sparkles(child, (190, 240, 255), 5)



def decor4(ws):
    """Finishing berkualitas: tepi pulau, trim bangunan, kanopi, bingkai."""
    # Tepi pulau berlapis tanah supaya map terasa pulau melayang
    for name, x, z, w, d in [("Meadow", 0, 0, 132, 132),
                             ("Frost", 0, -200, 122, 102),
                             ("Home", 260, 0, 132, 102)]:
        ws.add(part(name + "SoilEdge", (w, 3.2, d), (x, -2.4, z),
                    (168, 124, 88), "SmoothPlastic", can_collide=False))
        ws.add(part(name + "SoilUnder", (w * 0.72, 7, d * 0.72),
                    (x, -7.4, z), (140, 102, 76), "SmoothPlastic",
                    can_collide=False))
        ws.add(part(name + "Rim", (w + 1.6, 0.7, d + 1.6), (x, -0.35, z),
                    (255, 255, 255), "SmoothPlastic", can_collide=False))
    # Kotak-kotak rumput dua warna halus (pola simulator)
    for ix in range(6):
        for iz in range(6):
            if (ix + iz) % 2 == 0:
                continue
            ws.add(part(f"GrassTile{ix}_{iz}", (21.6, 0.14, 21.6),
                        (-54 + ix * 21.6, 0.07, -54 + iz * 21.6),
                        (122, 214, 128), "SmoothPlastic", can_collide=False))
    # Pinggiran jalan utama
    for side in (-1, 1):
        ws.add(part(f"PathBorder{side}", (0.9, 0.5, 92),
                    (5.6 * side, 0.25, -8), (255, 255, 255),
                    "SmoothPlastic", can_collide=False))
    # Trim rumah: alas, pilar sudut, bubungan atap, undakan pintu
    for name, x, z, w, d, h, roof in [
            ("MeadowHouse", -50, 48, 14.4, 12.6, 9, (255, 120, 150)),
            ("MeadowHouse2", 52, 52, 12.8, 11.2, 8, (124, 77, 255)),
            ("HomeHouse", 260, -52, 21.6, 18.9, 13.5, (255, 105, 160))]:
        ws.add(part(name + "Base", (w + 1.4, 1.1, d + 1.4), (x, 0.55, z),
                    (255, 255, 255), "SmoothPlastic", can_collide=False))
        ws.add(part(name + "Ridge", (1.5, 1.5, d + 3.4), (x, h + 4.6, z),
                    roof, "SmoothPlastic", "Cylinder", can_collide=False,
                    rot=(90, 0, 0)))
        ws.add(part(name + "Step", (5.4, 0.6, 2.6),
                    (x, 0.3, z + d / 2 + 1.6), (240, 235, 245),
                    "SmoothPlastic", can_collide=False))
        for sx in (-1, 1):
            ws.add(part(name + f"Corner{sx}", (1.1, h, 1.1),
                        (x + sx * w / 2, h / 2, z + d / 2),
                        (255, 255, 255), "SmoothPlastic", can_collide=False))
    # Cincin trim menara gerbang & kastel es
    for name, x, z, h, color in [
            ("GateTowerL", -17, -54, 24, (124, 77, 255)),
            ("GateTowerR", 17, -54, 24, (124, 77, 255)),
            ("IceTowerL", -24, -176, 26, (90, 180, 255)),
            ("IceTowerR", 24, -176, 26, (90, 180, 255))]:
        for i, frac in enumerate([0.32, 0.62, 0.92]):
            ws.add(part(f"{name}Ring{i}", (8.9, 0.9, 8.9),
                        (x, h * frac, z), color, "SmoothPlastic", "Cylinder",
                        can_collide=False))
    # Spanduk gerbang + kristal penanda
    ws.add(part("GateBanner", (13, 3.4, 0.5), (0, 14.6, -50.2),
                (236, 64, 170), "SmoothPlastic", can_collide=False))
    for side in (-1, 1):
        ws.add(part(f"GateCrystal{side}", (1.7, 4.6, 1.7),
                    (12.5 * side, 2.3, -47), (150, 225, 255), "Neon",
                    "Wedge", can_collide=False, rot=(0, 0, -8 * side)))
    # Kanopi stand telur utama: tiang + atap kerucut
    for prefix, x, z, color in [("EggStand", -28, 8, (236, 64, 170)),
                                ("World2EggStand", -40, -122, (90, 180, 255))]:
        for sx in (-1, 1):
            for sz in (-1, 1):
                ws.add(part(f"{prefix}CanopyPost{sx}_{sz}", (0.6, 10.5, 0.6),
                            (x + 5.4 * sx, 5.25, z + 5.4 * sz),
                            (255, 255, 255), "SmoothPlastic", "Cylinder",
                            can_collide=False))
        ws.add(part(prefix + "Canopy", (15.5, 3.6, 15.5), (x, 12, z),
                    color, "SmoothPlastic", "Cylinder", can_collide=False))
        ws.add(part(prefix + "CanopyTop", (2.2, 2.2, 2.2), (x, 14.6, z),
                    (255, 220, 90), "Neon", "Ball", can_collide=False))
    # Sorotan daun pohon besar (lapisan terang di atas)
    for name, x, z, color in [("BigTreeL", -56, 24, (140, 235, 160)),
                              ("BigTreeR", 56, 24, (255, 205, 230)),
                              ("HomeTreeL", 206, -6, (255, 205, 230)),
                              ("HomeTreeR", 314, -6, (180, 245, 195))]:
        ws.add(part(name + "Highlight", (7.5, 4.2, 7.5), (x - 1.6, 13.6, z - 1),
                    color, "SmoothPlastic", "Ball", can_collide=False))



def decor5(ws):
    """Map sesuai target: gerbang lengkung chunky, plaza kotak-kotak,
    kanopi garis-garis. Clutter kecil dibuang agar tetap ringan."""
    import math
    drop_prefixes = ("Rainbow", "Grass", "Pebble", "Contour", "HomeContour",
                     "Flower", "FenceBall", "StepStone", "SnowMound",
                     "GateBeam", "GatePillar", "World2GateWall",
                     "EggStandCanopy", "World2EggStandCanopy")
    ws.children = [c for c in ws.children
                   if not c.name.startswith(drop_prefixes)]
    # Plaza kotak-kotak krem/pink di spawn
    for ix in range(5):
        for iz in range(5):
            color = (255, 243, 222) if (ix + iz) % 2 == 0 else (255, 222, 232)
            ws.add(part(f"PlazaTile{ix}_{iz}", (7.6, 0.3, 7.6),
                        (-15.2 + ix * 7.6, 0.15, 22 + iz * 7.6), color,
                        "SmoothPlastic", can_collide=False))
    # Gerbang lengkung chunky Map 1 (krem + pink seperti target)
    for i in range(9):
        ang = math.pi * i / 8
        x = math.cos(ang) * 10.5
        y = 9 + math.sin(ang) * 8.5
        ws.add(part(f"GateArch{i}", (4.6, 3.4, 3.6), (x, y, -52),
                    (255, 170, 200) if i % 2 else (255, 246, 235),
                    "SmoothPlastic", can_collide=False,
                    rot=(0, 0, math.degrees(ang) - 90)))
    for side in (-1, 1):
        ws.add(part(f"GateLeg{side}", (4.2, 10, 3.8), (10.5 * side, 5, -52),
                    (255, 246, 235), "SmoothPlastic", can_collide=False))
        ws.add(part(f"GateLegBase{side}", (5, 2.4, 4.6),
                    (10.5 * side, 1.2, -52), (255, 150, 190),
                    "SmoothPlastic", can_collide=False))
    # Kanopi garis-garis di stand telur (seperti target)
    for prefix, x, z, color in [("EggStand", -28, 8, (255, 130, 180)),
                                ("World2EggStand", -40, -122, (110, 200, 255))]:
        for j in range(5):
            ws.add(part(f"{prefix}Stripe{j}", (3.1, 0.6, 13),
                        (x - 6.2 + j * 3.1, 11.4, z),
                        color if j % 2 == 0 else (255, 255, 255),
                        "SmoothPlastic", can_collide=False, rot=(10, 0, 0)))
    # Gerbang lengkung es Map 2
    for i in range(9):
        ang = math.pi * i / 8
        x = math.cos(ang) * 11
        y = 9.5 + math.sin(ang) * 9
        ws.add(part(f"IceArch{i}", (4.8, 3.6, 3.8), (x, y, -176),
                    (190, 232, 255) if i % 2 else (225, 245, 255),
                    "SmoothPlastic", can_collide=False,
                    rot=(0, 0, math.degrees(ang) - 90)))
    for side in (-1, 1):
        ws.add(part(f"IceLeg{side}", (4.4, 10.5, 4), (11 * side, 5.25, -176),
                    (215, 240, 255), "SmoothPlastic", can_collide=False))



def decor6(ws):
    """Penyempurnaan sesuai contoh map: jalan kotak-kotak penuh,
    kubah menara pink, menara kristal es raksasa."""
    ws.children = [c for c in ws.children
                   if not c.name.startswith("PathTile")]
    # Jalan kotak-kotak krem-pink Map 1 (spawn ke gerbang)
    for row in range(12):
        for col in range(2):
            color = (255, 243, 222) if (row + col) % 2 == 0 else (255, 205, 222)
            ws.add(part(f"CheckerPath{row}_{col}", (5.4, 0.32, 7.4),
                        (-2.7 + col * 5.4, 0.16, 16 - row * 7.4), color,
                        "SmoothPlastic", can_collide=False))
    # Jalan kotak-kotak biru Map 2
    for row in range(10):
        for col in range(2):
            color = (205, 232, 255) if (row + col) % 2 == 0 else (120, 185, 245)
            ws.add(part(f"IceChecker{row}_{col}", (5.4, 0.32, 7.4),
                        (-2.7 + col * 5.4, 0.16, -102 - row * 7.4), color,
                        "SmoothPlastic", can_collide=False))
    for side in (-1, 1):
        ws.add(part(f"IcePathBorder{side}", (0.9, 0.55, 78),
                    (5.9 * side, 0.28, -200), (255, 255, 255),
                    "SmoothPlastic", can_collide=False))
    # Kubah pink di menara gerbang Map 1
    for name, x in [("GateTowerL", -17), ("GateTowerR", 17)]:
        ws.add(part(name + "Dome", (10.5, 6.5, 10.5), (x, 26.5, -54),
                    (255, 150, 190), "SmoothPlastic", "Ball",
                    can_collide=False))
    # Menara kristal es raksasa mengapit gerbang Map 2
    for side in (-1, 1):
        ws.add(part(f"GiantCrystal{side}", (4.6, 30, 4.6),
                    (19 * side, 15, -176), (140, 220, 255), "Neon",
                    "Wedge", can_collide=False, rot=(0, 20 * side, -4 * side)))
        ws.add(part(f"GiantCrystalSmall{side}", (3, 17, 3),
                    (14.5 * side, 8.5, -172), (175, 235, 255), "Neon",
                    "Wedge", can_collide=False, rot=(0, -15 * side, 7 * side)))



def design(ws):
    """Reset visual bersih sesuai referensi: sedikit bentuk besar rapi."""
    # Map 1: plaza kotak-kotak krem-pink berpinggiran putih
    for ix in range(-4, 5):
        for iz in range(-5, 6):
            color = (248, 232, 205) if (ix + iz) % 2 == 0 else (246, 205, 220)
            ws.add(part(f"PlazaTile{ix}_{iz}", (11, 0.24, 11),
                        (ix * 11, 0.12, iz * 11 + 4), color,
                        "SmoothPlastic", can_collide=False))
    ws.add(part("PlazaEdge", (84, 0.5, 112), (0, -0.05, 4),
                (255, 255, 255), "SmoothPlastic", can_collide=False))
    # Gerbang/rumah/pohon Map 1: model Blender dari server.
    # 0.0.26: pulau blob besar dihapus (menutupi layar di screenshot).
    # Map 2: jalan kotak-kotak biru berpinggiran salju
    for ix in range(-4, 5):
        for iz in range(-5, 6):
            color = (226, 242, 252) if (ix + iz) % 2 == 0 else (188, 222, 246)
            ws.add(part(f"FrostTile{ix}_{iz}", (11, 0.24, 11),
                        (ix * 11, 0.12, -200 + iz * 11), color,
                        "SmoothPlastic", can_collide=False))
    # Gerbang/pinus/kristal Map 2: model Blender dari server.

def extra_maps(ws):
    """Map 3-6 Patch 1: tema khas, sedikit bentuk besar, ringan HP."""
    themes = [
        # id, nama, center_z, base, tile_a, tile_b, egg, spot, accent, decor
        (3, "Crimson Inferno", -400, (165, 105, 92), (255, 214, 190),
         (235, 110, 80), (255, 120, 60), (255, 230, 180),
         (255, 90, 40), "lava"),
        (4, "Abyssal Tides", -600, (240, 225, 180), (225, 248, 255),
         (120, 205, 240), (70, 190, 235), (255, 255, 255),
         (255, 150, 180), "sea"),
        (5, "Skyward Horizons", -800, (245, 248, 255), (255, 244, 224),
         (190, 225, 255), (255, 235, 200), (255, 200, 230),
         (255, 210, 90), "sky"),
        (6, "Stellar Nexus", -1000, (112, 96, 185), (120, 100, 200),
         (70, 58, 140), (160, 120, 255), (255, 240, 190),
         (190, 140, 255), "galaxy"),
    ]
    hatch = {3: "1.200", 4: "2.400", 5: "4.800", 6: "9.600"}
    gold_hatch = {3: "9.600", 4: "19.200", 5: "38.400", 6: "76.800"}
    unlock = {3: "120.000", 4: "480.000", 5: "1.920.000",
              6: "7.680.000"}
    for (mid, name, cz, base, tile_a, tile_b, egg, spot, accent,
         decor) in themes:
        ws.add(part(f"World{mid}Baseplate", (170, 1, 145), (0, -0.5, cz),
                    base, "SmoothPlastic"))
        ws.add(part(f"World{mid}Spawn", (10, 1, 10), (0, 0.5, cz + 54),
                    (255, 255, 255), "Concrete", "Cylinder"))
        ws.children.extend(sign(f"World{mid}Sign", (0, 3.5, cz + 44),
                                f"Map {mid}\n{name}"))
        # Jalan kotak-kotak tema
        for ix in range(-4, 5):
            for iz in range(-5, 6):
                color = tile_a if (ix + iz) % 2 == 0 else tile_b
                ws.add(part(f"Tile{mid}_{ix}_{iz}", (11, 0.24, 11),
                            (ix * 11, 0.12, cz + iz * 11), color,
                            "SmoothPlastic", can_collide=False))
        # Stand telur biasa + gold, Rebirth, World Home, kembali
        egg_stand(ws, f"World{mid}EggStand", -58, cz + 20, egg, spot,
                  f"Telur Map {mid}\n{hatch[mid]} Gold")
        egg_stand(ws, f"GoldEggStand{mid}", -58, cz + 44,
                  (255, 205, 60), egg,
                  f"Telur GOLD Map {mid}\n{gold_hatch[mid]} Gold\nNaga Emas 1,5-1,7x")
        ws.add(part(f"World{mid}RebirthPad", (10, 1, 10),
                    (58, 0.5, cz + 20), (60, 230, 220), "Neon",
                    "Cylinder"))
        ws.children.extend(sign(f"World{mid}RebirthSign",
                                (58, 3.2, cz + 30),
                                "Rebirth\nDapat Rebirth Point\nuntuk Skill Tree"))
        ws.add(part(f"World{mid}HomePad", (9, 1, 9), (-66, 0.5, cz + 54),
                    (255, 138, 188), "Neon", "Cylinder"))
        ws.children.extend(sign(f"World{mid}HomePadSign",
                                (-66, 3.2, cz + 63), "World Home"))
        ws.add(part(f"World{mid}ReturnPad", (10, 1, 8), (66, 0.5, cz + 54),
                    (255, 200, 40), "Neon"))
        ws.children.extend(sign(f"World{mid}ReturnSign",
                                (66, 3.2, cz + 63), f"Ke Map {mid - 1}"))
        # Gerbang lengkung tema: model Blender dari server.
        if mid < 6:
            # Pad gerbang di belakang pagar farming, lewat celah tengah.
            ws.add(part(f"World{mid}GatePad{mid + 1}", (12, 1, 6),
                        (0, 0.5, cz - 63), (255, 200, 40), "Neon"))
            ws.children.extend(sign(f"Gate{mid}Sign", (16, 4, cz - 57),
                                    f"Map {mid + 1}\n{unlock[mid + 1]} Gold"))
        # Dekor tema: model Blender dari server.
    # Gerbang Map 2 -> Map 3
    ws.add(part("World2GatePad3", (12, 1, 6), (0, 0.5, -263),
                (255, 200, 40), "Neon"))
    ws.children.extend(sign("Gate2Sign", (16, 4, -257),
                            "Map 3 Crimson Inferno\n120.000 Gold"))


def _theme_area(ws, tag, cx, cz, accent, leaf, prop, hill,
                half_w=56, half_d=42):
    """0.0.3: bingkai bersih — lampu jalur, bukit latar, pulau melayang.
    Prop tema ikoniknya model Blender dari server, bukan part kecil."""
    # 0.0.29 terkonsep: hanya sepasang lampu simetris mengapit jalur;
    # bukit blob + pulau melayang acak dihapus (ornamen tidak jelas).
    for i, (dx, dz) in enumerate([(-13, 24), (13, 24)]):
        _lamp(ws, f"{tag}Lamp{i}", cx + dx, cz + dz,
              color=tuple(min(255, c + 60) for c in accent))

def patch2_visuals(ws):
    """Bingkai tema bersih tiap map + air mancur Map 1."""
    _theme_area(ws, "P2M1", 0, 0, (255, 130, 180), (90, 200, 110),
                "tree", (150, 225, 160), half_w=84, half_d=80)
    _theme_area(ws, "P2M2", 0, -200, (140, 225, 255), (70, 160, 150),
                "pine", (225, 243, 255), half_w=78, half_d=66)
    _theme_area(ws, "P2M3", 0, -400, (255, 110, 45), (70, 48, 52),
                "rock", (120, 70, 60), half_w=78, half_d=66)
    _theme_area(ws, "P2M4", 0, -600, (255, 150, 180), (255, 150, 180),
                "coral", (170, 225, 245), half_w=78, half_d=66)
    _theme_area(ws, "P2M5", 0, -800, (255, 210, 90), (255, 225, 240),
                "cloud", (210, 232, 255), half_w=78, half_d=66)
    _theme_area(ws, "P2M6", 0, -1000, (190, 140, 255), (120, 100, 200),
                "crystal", (80, 66, 150), half_w=78, half_d=66)
    _theme_area(ws, "P2Home", 260, -12, (190, 160, 255), (255, 170, 210),
                "tree", (215, 200, 255), half_w=58, half_d=62)
    # 0.0.29: air mancur tengah plaza dihapus, jalur bersih.

def _grand_sign(ws, tag, cx, z, text, board):
    """Papan nama map besar: dua tiang chunky + billboard lebar +
    bunting bola warna tema di atasnya."""
    for i, dx in enumerate((-14, 14)):
        ws.add(part(f"{tag}GrandPost{i}", (2.0, 11, 2.0),
                    (cx + dx, 5.5, z), (255, 255, 255),
                    "SmoothPlastic", "Cylinder", can_collide=False))
    label = Item("TextLabel", "SignText", [
        p_udim2("Size", 1, 0, 1, 0),
        p_float("BackgroundTransparency", 1),
        p_string("Text", text),
        p_color("TextColor3", (255, 255, 255)),
        p_token("Font", FONT_FREDOKA),
        p_bool("TextScaled", True),
        p_float("TextStrokeTransparency", 0.5),
    ])
    panel = Item("Frame", "Panel", [
        p_udim2("Size", 1, 0, 1, 0),
        p_color("BackgroundColor3", board),
        p_float("BackgroundTransparency", 0.05),
        p_int("BorderSizePixel", 0),
    ], [ui_corner(30), ui_stroke((255, 255, 255), 6),
        ui_gradient(board, tuple(max(0, c - 55) for c in board)), label])
    billboard = Item("BillboardGui", "SignGui", [
        p_udim2("Size", 8.5, 0, 1.9, 0),
        p_vector3("StudsOffset", 0, 0, 0),
        p_bool("AlwaysOnTop", False),
        p_float("MaxDistance", 160),
    ], [panel])
    ws.add(part(tag + "GrandBoard", (21, 4.8, 0.6), (cx, 9.3, z),
                board, "SmoothPlastic", transparency=1,
                can_collide=False, children=[billboard]))
    # 0.0.44 bola bunting dihapus (ornamen tidak perlu).


def _bunting(ws, tag, x1, x2, y, z, accent, accent2=(255, 255, 255)):
    """Rangkaian bola bendera melengkung (sag) di antara dua titik."""
    import math
    colors = [accent, accent2, (255, 215, 80), accent2]
    for i in range(6):
        t = i / 5
        x = x1 + (x2 - x1) * t
        yy = y - math.sin(t * math.pi) * 2.2
        ws.add(part(f"{tag}{i}", (1.5, 1.5, 1.5), (x, yy, z),
                    colors[i % 4], "Neon", "Ball", can_collide=False))


def _theme_cluster(ws, tag, x, z, kind, accent, accent2):
    """Kluster ornamen tema (ide tim AI): bunga, icicle, kubah magma,
    koral tabung, awan, planet bercincin, kristal melayang."""
    if kind == "flower":
        for i, (dx, dz, h) in enumerate([(-2.5, 0, 3.2), (0, 1.5, 4.4),
                                         (2.5, -0.5, 3.6)]):
            ws.add(part(f"{tag}Stem{i}", (0.55, h, 0.55),
                        (x + dx, h / 2, z + dz), (70, 185, 95),
                        "SmoothPlastic", "Cylinder", can_collide=False))
            ws.add(part(f"{tag}Head{i}", (2.6, 1.5, 2.6),
                        (x + dx, h + 0.6, z + dz), accent,
                        "SmoothPlastic", "Ball", can_collide=False))
            ws.add(part(f"{tag}Core{i}", (1.2, 1.2, 1.2),
                        (x + dx, h + 1.2, z + dz), (255, 225, 90),
                        "Neon", "Ball", can_collide=False))
    elif kind == "icicle":
        for i, (dx, dz, h) in enumerate([(-2.5, 0, 7), (0, 1, 10),
                                         (2.5, -0.5, 5.5)]):
            ws.add(part(f"{tag}Ice{i}", (2.6, h, 2.6),
                        (x + dx, h / 2, z + dz), (170, 230, 255),
                        "Glass", "Wedge", can_collide=False,
                        transparency=0.25, rot=(0, i * 40, 0)))
            ws.add(part(f"{tag}Tip{i}", (1.0, 1.0, 1.0),
                        (x + dx, h + 0.4, z + dz), (230, 250, 255),
                        "Neon", "Ball", can_collide=False))
    elif kind == "magma":
        ws.add(part(tag + "Dome", (8, 3.6, 8), (x, 1.2, z),
                    (255, 105, 35), "Neon", "Ball", can_collide=False))
        ws.add(part(tag + "Rock", (5, 4.5, 5), (x + 3.4, 1.8, z - 2),
                    (80, 55, 58), "SmoothPlastic", "Ball",
                    can_collide=False))
        for i, (dx, dy, dz) in enumerate([(-2, 4.6, 1), (1.5, 5.6, -1),
                                          (3.4, 5.2, -2)]):
            ws.add(part(f"{tag}Ember{i}", (0.95, 0.95, 0.95),
                        (x + dx, dy, z + dz), (255, 190, 60),
                        "Neon", "Ball", can_collide=False))
    elif kind == "coral":
        for i, (dx, dz, h, c) in enumerate([
                (-2.6, 0, 5.5, (255, 140, 175)), (0, 1.2, 7.5,
                (255, 165, 110)), (2.6, -0.6, 4.5, (190, 150, 255))]):
            ws.add(part(f"{tag}Tube{i}", (1.9, h, 1.9),
                        (x + dx, h / 2, z + dz), c, "SmoothPlastic",
                        "Cylinder", can_collide=False))
            ws.add(part(f"{tag}Tip{i}", (2.3, 1.1, 2.3),
                        (x + dx, h + 0.4, z + dz), (255, 245, 250),
                        "Neon", "Cylinder", can_collide=False))
        ws.add(part(tag + "Bubble", (1.4, 1.4, 1.4), (x + 1, 9.6, z),
                    (190, 240, 255), "Glass", "Ball", can_collide=False,
                    transparency=0.35))
    elif kind == "cloud":
        for i, (dx, dy, dz, r) in enumerate([(-3, 3.4, 0, 5.5),
                                             (0.5, 4.6, 1, 7),
                                             (3.6, 3.2, -0.5, 5)]):
            ws.add(part(f"{tag}Puff{i}", (r, r * 0.62, r),
                        (x + dx, dy, z + dz), (255, 255, 255),
                        "SmoothPlastic", "Ball", can_collide=False))
        ws.add(part(tag + "Star", (1.7, 1.7, 1.7), (x, 8.6, z),
                    (255, 215, 80), "Neon", "Ball", can_collide=False))
    elif kind == "planet":
        ws.add(part(tag + "Body", (7.5, 7.5, 7.5), (x, 6.5, z),
                    (150, 110, 255), "SmoothPlastic", "Ball",
                    can_collide=False))
        ws.add(part(tag + "Ring", (13, 0.55, 13), (x, 6.5, z),
                    (255, 215, 120), "Neon", "Cylinder",
                    can_collide=False, transparency=0.3, rot=(18, 0, 12)))
        ws.add(part(tag + "Moon", (2.2, 2.2, 2.2), (x + 6.5, 10.5, z),
                    (235, 240, 255), "Neon", "Ball", can_collide=False))
        ws.add(part(tag + "Stem", (0.8, 3, 0.8), (x, 1.5, z),
                    (110, 90, 190), "SmoothPlastic", "Cylinder",
                    can_collide=False))
    else:  # crystal melayang (World Home)
        ws.add(part(tag + "Shard", (3.2, 8, 3.2), (x, 6, z), accent,
                    "Glass", "Wedge", can_collide=False,
                    transparency=0.2, rot=(0, 30, 8)))
        ws.add(part(tag + "Shard2", (2.0, 5, 2.0), (x + 3, 4.2, z + 1),
                    accent2, "Glass", "Wedge", can_collide=False,
                    transparency=0.2, rot=(0, -20, -10)))
        ws.add(part(tag + "Orb", (1.5, 1.5, 1.5), (x, 11, z),
                    (255, 225, 150), "Neon", "Ball", can_collide=False))


def _rebirth_shrine(ws, tag, x, z):
    """Shrine Rebirth: 4 pilar + kristal cyan melayang di atas pad."""
    for i, (dx, dz) in enumerate([(-7, -7), (7, -7), (-7, 7), (7, 7)]):
        ws.add(part(f"{tag}Pillar{i}", (1.5, 7.5, 1.5),
                    (x + dx, 3.75, z + dz), (240, 250, 255),
                    "SmoothPlastic", "Cylinder", can_collide=False))
        ws.add(part(f"{tag}Cap{i}", (2.3, 2.3, 2.3),
                    (x + dx, 8.1, z + dz), (60, 230, 220),
                    "Neon", "Ball", can_collide=False))
    ws.add(part(tag + "Crystal", (2.8, 5.5, 2.8), (x, 11, z),
                (90, 240, 230), "Glass", "Wedge", can_collide=False,
                transparency=0.15, rot=(0, 45, 0)))
    ws.add(part(tag + "Ring", (15, 0.4, 15), (x, 0.22, z),
                (60, 230, 220), "Neon", "Cylinder", can_collide=False,
                transparency=0.45))


def _rainbow(ws, tag, cx, z, radius=36):
    import math
    rows = [(255, 105, 130), (255, 190, 80), (120, 225, 150),
            (110, 200, 255)]
    for r, color in enumerate(rows):
        rr = radius - r * 2.4
        for i in range(8):
            ang = math.pi * i / 7
            ws.add(part(f"{tag}Arc{r}_{i}", (3.6, 3.6, 3.6),
                        (cx + math.cos(ang) * rr, math.sin(ang) * rr,
                         z), color, "Neon", "Ball", can_collide=False,
                        transparency=0.15))


def patch9_ornaments(ws):
    """0.0.9: ornamen maksimal menyatu tema per map + World Home.
    Ide kluster dari konsultasi Groq + Gemini; bentuk besar sederhana,
    semua anchored non-collide agar ringan HP."""
    maps = [
        (1, 0, "Map 1\nDragon Meadow", (255, 130, 185),
         (120, 225, 150), "flower", (40, 14)),
        (2, -200, "Map 2\nFrost Dragon Peaks", (110, 200, 255),
         (225, 245, 255), "icicle", (58, -180)),
        (3, -400, "Map 3\nCrimson Inferno", (255, 115, 50),
         (255, 205, 90), "magma", (58, -380)),
        (4, -600, "Map 4\nAbyssal Tides", (70, 195, 240),
         (255, 150, 190), "coral", (58, -580)),
        (5, -800, "Map 5\nSkyward Horizons", (255, 200, 80),
         (255, 170, 215), "cloud", (58, -780)),
        (6, -1000, "Map 6\nStellar Nexus", (175, 130, 255),
         (255, 220, 130), "planet", (58, -980)),
    ]
    for mid, cz, name, accent, accent2, kind, rebirth in maps:
        tag = f"P9M{mid}"
        _grand_sign(ws, tag, 0, cz + 66, name, accent)
        _bunting(ws, tag + "FarmBunt", -9, 9, 10.6, cz - 26, accent,
                 accent2)
        # Karpet jalur tema dari spawn ke gerbang farming + titik cahaya.
        ws.add(part(tag + "Runner", (9, 0.16, 88), (0, 0.3, cz + 18),
                    accent, "SmoothPlastic", can_collide=False,
                    transparency=0.55))
        for i, dz in enumerate(range(-22, 60, 28)):
            for j, dx in enumerate((-5.4, 5.4)):
                ws.add(part(f"{tag}Dot{i}_{j}", (0.85, 0.85, 0.85),
                            (dx, 0.55, cz + dz), accent2, "Neon",
                            "Ball", can_collide=False))
        # Orb lentera melayang mengapit plaza.
        for i, (dx, dz) in enumerate([(-25, 44), (25, 44),
                                      (-25, 2), (25, 2)]):
            ws.add(part(f"{tag}Orb{i}", (1.4, 1.4, 1.4),
                        (dx, 5.6, cz + dz), accent, "Neon", "Ball",
                        can_collide=False))
        _theme_cluster(ws, tag + "ClusterL", -68, cz + 56, kind,
                       accent, accent2)
        _theme_cluster(ws, tag + "ClusterR", 68, cz + 56, kind,
                       accent, accent2)
        _theme_cluster(ws, tag + "ClusterF", -68, cz - 16, kind,
                       accent, accent2)
        _rebirth_shrine(ws, tag + "Shrine", rebirth[0], rebirth[1])
        if mid > 1:
            _fountain(ws, tag + "Fountain", 30, cz + 30)
        # Awan puffy / bintang langit.
        for i, (dx, dy, dz) in enumerate([(-58, 38, 30), (58, 42, -6)]):
            for j, (ox, r) in enumerate([(-3, 8), (4, 7)]):
                color = (255, 255, 255) if mid != 6 else (210, 190, 255)
                ws.add(part(f"{tag}Sky{i}_{j}", (r, r * 0.55, r),
                            (dx + ox, dy, cz + dz), color,
                            "SmoothPlastic", "Ball", can_collide=False,
                            transparency=0.18))
        # Ikon langit khas map.
        sky = {1: ((255, 225, 90), 9), 2: ((235, 245, 255), 8),
               3: ((255, 140, 60), 9), 4: ((170, 235, 255), 8),
               5: ((255, 215, 80), 10), 6: ((200, 170, 255), 9)}[mid]
        ws.add(part(tag + "SkyIcon", (sky[1], sky[1], sky[1]),
                    (-52, 46, cz - 40), sky[0], "Neon", "Ball",
                    can_collide=False, transparency=0.1))
        if mid == 6:
            ws.add(part(tag + "SkyRing", (17, 0.7, 17),
                        (-52, 46, cz - 40), (255, 220, 130), "Neon",
                        "Cylinder", can_collide=False, transparency=0.3,
                        rot=(16, 0, 10)))
    _rainbow(ws, "P9M1", 0, 74, radius=27)
    # --- World Home ---
    hx = 260
    _grand_sign(ws, "P9Home", hx, -76, "World Home\nSemua Telur Naga",
                (165, 125, 255))
    _rainbow(ws, "P9Home", hx, -84, radius=30)
    _bunting(ws, "P9HomeBunt", hx - 20, hx + 20, 11, 30,
             (255, 150, 210), (190, 220, 255))
    ws.add(part("P9HomeRunner", (9, 0.16, 96), (hx, 0.3, -14),
                (190, 155, 255), "SmoothPlastic", can_collide=False,
                transparency=0.55))
    for i, dz in enumerate(range(-58, 34, 28)):
        for j, dx in enumerate((-5.4, 5.4)):
            ws.add(part(f"P9HomeDot{i}_{j}", (0.85, 0.85, 0.85),
                        (hx + dx, 0.55, dz), (255, 205, 235), "Neon",
                        "Ball", can_collide=False))
    for i, (dx, dz) in enumerate([(-20, 28), (20, 28),
                                  (-20, -50), (20, -50)]):
        ws.add(part(f"P9HomeOrb{i}", (1.7, 1.7, 1.7),
                    (hx + dx, 6.8, dz), (200, 165, 255), "Neon",
                    "Ball", can_collide=False))
    _theme_cluster(ws, "P9HomeClusterL", hx - 56, 44, "crystal",
                   (190, 150, 255), (255, 170, 215))
    _theme_cluster(ws, "P9HomeClusterR", hx + 56, 44, "crystal",
                   (190, 150, 255), (255, 170, 215))
    _rebirth_shrine(ws, "P9HomeShrine", hx, 8)
    _fountain(ws, "P9HomeFountain", hx - 28, 20)
    _fountain(ws, "P9HomeFountain2", hx + 28, 20)
    # Cakram cahaya warna tema di bawah tiap stand telur (varian per map).
    stand_discs = [
        (-40, 14, (255, 130, 185)), (-40, -14, (255, 205, 60)),
        (-58, -180, (110, 200, 255)), (-58, -208, (255, 205, 60)),
    ]
    accents = {3: (255, 115, 50), 4: (70, 195, 240),
               5: (255, 200, 80), 6: (175, 130, 255)}
    for mid, cz in [(3, -400), (4, -600), (5, -800), (6, -1000)]:
        stand_discs.append((-58, cz + 20, accents[mid]))
        stand_discs.append((-58, cz - 8, (255, 205, 60)))
    for i, x in enumerate((215, 230, 245, 260, 275, 290, 305)):
        stand_discs.append((x, -14, (200, 165, 255)))
    for x in (215, 245, 275, 305):
        stand_discs.append((x, -38, (200, 165, 255)))
        stand_discs.append((x, -64, (255, 205, 60)))
    for i, (x, z, color) in enumerate(stand_discs):
        ws.add(part(f"P9StandDisc{i}", (11, 0.35, 11), (x, 0.2, z),
                    color, "Neon", "Cylinder", can_collide=False,
                    transparency=0.4))


def clean026(ws):
    """0.0.26 world ala Pet Simulator: plaza rapi, jalur berbingkai,
    kanopi stand bergaris, pohon tepi kecil, tanpa blob raksasa."""
    maps=[(1,0,(238,105,170),(92,190,112)),(2,-200,(92,175,235),(120,205,220)),
          (3,-400,(238,105,55),(190,105,80)),(4,-600,(65,185,225),(110,205,205)),
          (5,-800,(245,190,75),(170,205,240)),(6,-1000,(165,125,245),(125,105,205))]
    for mid,cz,accent,leaf in maps:
        # bingkai plaza + jalur tengah jelas spawn->farming
        for name,size,pos in [("N",(96,0.55,1.2),(0,0.32,cz+58)),("S",(96,0.55,1.2),(0,0.32,cz-24)),
                              ("W",(1.2,0.55,82),(-48,0.32,cz+17)),("E",(1.2,0.55,82),(48,0.32,cz+17))]:
            ws.add(part(f"C26Frame{mid}{name}",size,pos,(255,255,255),"SmoothPlastic",can_collide=False))
        for i in range(10):
            col=(250,238,214) if i%2==0 else accent
            ws.add(part(f"C26Path{mid}_{i}",(10,0.34,8),(0,0.34,cz+50-i*8),col,"SmoothPlastic",can_collide=False))
        for side in (-1,1):
            ws.add(part(f"C26PathEdge{mid}_{side}",(0.8,0.5,82),(5.6*side,0.4,cz+14),accent,"SmoothPlastic",can_collide=False))
        # kanopi bergaris di atas stand telur utama tiap map
        stands=[(-40,14),(-40,-14)] if mid==1 else [(-58,cz+20),(-58,cz-8)]
        for si,(x,z) in enumerate(stands):
            for px in (-4.6,4.6):
                for pz in (-4.6,4.6):
                    ws.add(part(f"C26CanopyPost{mid}_{si}_{px}_{pz}",(0.55,8.5,0.55),(x+px,4.25,z+pz),(255,255,255),"SmoothPlastic","Cylinder",can_collide=False))
            for j in range(5):
                col=accent if j%2==0 else (255,255,255)
                ws.add(part(f"C26Canopy{mid}_{si}_{j}",(2.3,0.55,11),(x-4.6+j*2.3,8.8,z),col,"SmoothPlastic",can_collide=False,rot=(0,0,7 if j<2 else -7 if j>2 else 0)))
            ws.add(part(f"C26CanopyTop{mid}_{si}",(1.6,1.6,1.6),(x,9.8,z),(255,220,90),"Neon","Ball",can_collide=False))

def concept030(ws):
    """0.0.30 ornamen terkonsep realistis per map: kluster tema 3D
    beridentitas jelas (bunga raksasa, kristal es, kubah magma, koral
    tabung, awan berbintang, planet bercincin) sepasang simetris di
    plaza + sepasang kecil mengapit masuk farming, di atas alas cakram
    warna tema. Tanpa pilar/bola generik tidak jelas."""
    maps=[(1,0,"flower",(255,130,190),(120,225,150)),
          (2,-200,"icicle",(170,230,255),(255,255,255)),
          (3,-400,"magma",(255,120,55),(255,205,80)),
          (4,-600,"coral",(255,140,175),(110,220,255)),
          (5,-800,"cloud",(255,215,110),(255,255,255)),
          (6,-1000,"planet",(190,140,255),(255,215,120))]
    for mid,cz,kind,accent,accent2 in maps:
        for side in (-1,1):
            x,z=34*side,cz+36
            ws.add(part(f"K30Base{mid}_{side}",(15,0.5,15),(x,0.28,z),
                        accent,"SmoothPlastic","Cylinder",can_collide=False))
            ws.add(part(f"K30BaseRing{mid}_{side}",(16.5,0.35,16.5),
                        (x,0.18,z),(255,255,255),"SmoothPlastic","Cylinder",
                        can_collide=False))
            _theme_cluster(ws,f"K30{mid}_{side}",x,z,kind,accent,accent2)
            x2,z2=15*side,cz-24
            ws.add(part(f"K30GateBase{mid}_{side}",(10,0.5,10),(x2,0.28,z2),
                        accent,"SmoothPlastic","Cylinder",can_collide=False))
            _theme_cluster(ws,f"K30G{mid}_{side}",x2,z2,kind,accent,accent2)



def progression032(ws):
    """0.0.32 jalur progresi jelas: panah chevron neon plaza ->
    farming -> gerbang tiap map (6 panah/map, ringan) + papan
    info plaza. Bentuk besar terbaca, tidak menutupi layar."""
    accents = {1:(255,130,190),2:(110,205,255),3:(255,120,55),
               4:(80,205,240),5:(255,210,90),6:(190,140,255)}
    for mid in range(1,7):
        cz = (mid-1)*-200
        accent = accents[mid]
        # chevron mengarah -Z: plaza(cz+38) ke farming(cz) ke gerbang
        for i, z in enumerate([cz+24, cz+12, cz-14, cz-28, cz-42, cz-54]):
            for side in (-1,1):
                ws.add(part(f"P32Arrow{mid}_{i}_{side}", (3.2,0.35,1.1),
                            (side*1.35, 0.55, z), accent, "Neon",
                            can_collide=False, rot=(0, side*38, 0)))
        ws.children.extend(sign(f"P32Info{mid}", (-20, 4.5, cz+52),
            f"MAP {mid}\nTelur - Farming - Gerbang\nIkuti panah warna!",
            board=accent))

def grand031(ws):
    """0.0.31 UPDATE BESAR ala Pet Simulator: plaza radial + patung
    naga pusat tiap map, medan bertingkat tepi, gerbang portal
    raksasa berpanel gembok, prop kartun tebal terkonsep tema.
    Bentuk besar sedikit, ringan HP; tidak menutupi jalur/layar."""
    maps = [
        (1, 0, (255, 130, 190), (255, 240, 214), (120, 225, 150), "Dragon Meadow"),
        (2, -200, (110, 205, 255), (235, 248, 255), (170, 230, 255), "Frost Dragon Peaks"),
        (3, -400, (255, 120, 55), (255, 224, 196), (255, 205, 80), "Crimson Inferno"),
        (4, -600, (80, 205, 240), (225, 250, 255), (255, 150, 180), "Abyssal Tides"),
        (5, -800, (255, 210, 90), (255, 248, 230), (255, 200, 230), "Skyward Horizons"),
        (6, -1000, (190, 140, 255), (150, 125, 225), (255, 215, 120), "Stellar Nexus"),
    ]
    for mid, cz, accent, cream, accent2, name in maps:
        cx, pz = 0, cz + 38
        # Plaza radial: cincin konsentris + jari-jari warna tema.
        for i, (r, col) in enumerate([(30, cream), (23, accent),
                                      (16, (255, 255, 255)), (9, accent2)]):
            ws.add(part(f"G31Plaza{mid}_{i}", (r * 2, 0.3 + i * 0.06, r * 2),
                        (cx, 0.30 + i * 0.05, pz), col, "SmoothPlastic",
                        "Cylinder", can_collide=False))
        for i in range(6):
            ang = i / 6 * 6.28318
            ws.add(part(f"G31Spoke{mid}_{i}", (2.2, 0.42, 26),
                        (cx + 17 * math.sin(ang), 0.42,
                         pz + 17 * math.cos(ang)),
                        accent if i % 2 == 0 else (255, 255, 255),
                        "SmoothPlastic", can_collide=False,
                        rot=(0, math.degrees(ang), 0)))
        # Patung naga pusat di podium bertingkat (mesh naga map ini).
        ws.add(part(f"G31StatueBase{mid}", (13, 1.6, 13), (cx, 0.8, pz),
                    accent, "SmoothPlastic", "Cylinder"))
        ws.add(part(f"G31StatueTrim{mid}", (14.5, 0.7, 14.5),
                    (cx, 0.35, pz), (255, 215, 80), "Neon", "Cylinder",
                    can_collide=False))
        ws.add(mesh_part(f"G31Statue{mid}", f"dragon{mid}", cx, pz, 9.5,
                         rot_y=180, base_y=1.6))
        ws.children.extend(sign(f"G31PlazaSign{mid}", (cx, 3.2, pz + 13),
                                f"Map {mid}\n{name}", board=accent))
        # Medan bertingkat rapi di kedua tepi plaza.
        for side in (-1, 1):
            for i in range(3):
                ws.add(part(f"G31Terrace{mid}_{side}_{i}",
                            (16 - i * 3, 1.1 + i * 0.9, 44 - i * 7),
                            (side * (66 - i * 2), 0.55 + i * 0.45, cz + 20),
                            cream if i % 2 == 0 else accent2,
                            "SmoothPlastic", can_collide=False))
            # Koin kartun tebal penanda plaza (dekor, bukan farming).
            ws.add(part(f"G31Coin{mid}_{side}", (5.2, 0.9, 5.2),
                        (side * 52, 4.6, cz + 46), (255, 205, 60),
                        "Metal", "Cylinder", can_collide=False,
                        rot=(90, 0, 0)))
            ws.add(part(f"G31CoinPost{mid}_{side}", (1.1, 3.6, 1.1),
                        (side * 52, 1.8, cz + 46), accent,
                        "SmoothPlastic", "Cylinder", can_collide=False))
    # Gerbang portal raksasa antar map + panel gembok mencolok.
    gates = [(1, -80, "30.000"), (2, -266, "120.000"),
             (3, -466, "480.000"), (4, -666, "1.920.000"),
             (5, -866, "7.680.000")]
    gate_accents = {1: (110, 205, 255), 2: (255, 120, 55),
                    3: (80, 205, 240), 4: (255, 210, 90),
                    5: (190, 140, 255)}
    for mid, gz, price in gates:
        accent = gate_accents[mid]
        for side in (-1, 1):
            ws.add(part(f"G31GateTower{mid}_{side}", (7, 24, 7),
                        (15 * side, 12, gz), (255, 250, 245),
                        "SmoothPlastic", "Cylinder"))
            ws.add(part(f"G31GateRoof{mid}_{side}", (9.5, 6, 9.5),
                        (15 * side, 27, gz), accent, "SmoothPlastic",
                        "Cylinder"))
            ws.add(part(f"G31GateOrb{mid}_{side}", (3.2, 3.2, 3.2),
                        (15 * side, 31.5, gz), (255, 220, 90), "Neon",
                        "Ball", can_collide=False))
            ws.add(part(f"G31GateTrim{mid}_{side}", (7.8, 1.4, 7.8),
                        (15 * side, 18, gz), accent, "Neon", "Cylinder",
                        can_collide=False))
        for i in range(5):
            t = i / 4
            ang = math.pi * t
            ws.add(part(f"G31GateArch{mid}_{i}", (5.2, 4.2, 4.4),
                        (math.cos(ang) * 15, 24 + math.sin(ang) * 6.5, gz),
                        accent if i % 2 == 0 else (255, 255, 255),
                        "SmoothPlastic", can_collide=False,
                        rot=(0, 0, math.degrees(ang) - 90)))
        # Tirai portal berkilau + panel gembok/harga.
        ws.add(part(f"G31Portal{mid}", (23, 21, 0.7), (0, 10.5, gz),
                    accent, "Neon", can_collide=False, transparency=0.55))
        ws.add(part(f"G31PortalCore{mid}", (15, 15, 0.6), (0, 9, gz - 0.5),
                    (255, 255, 255), "Neon", can_collide=False,
                    transparency=0.68))
        ws.add(part(f"G31Lock{mid}", (5.6, 6.4, 1.2), (0, 13.5, gz + 1.2),
                    (255, 205, 60), "Metal", can_collide=False))
        ws.add(part(f"G31LockHole{mid}", (1.5, 2.2, 0.7),
                    (0, 13.2, gz + 2.0), (90, 60, 20), "SmoothPlastic",
                    "Ball", can_collide=False))
        ws.children.extend(sign(f"G31GateSign{mid}", (0, 4.2, gz + 7),
                                f"Map {mid + 1}\n{price} Gold",
                                board=accent))


def rebuild033(ws):
    """0.0.33 BANGUN ULANG VISUAL TOTAL sesuai render target disetujui
    pemilik: plaza radial mint-pink, patung naga emas pusat, gerbang
    portal pusaran bergembok, pohon chunky pastel, bunga raksasa,
    pagar putih, jalur krem. Fondasi visual lama (design/patch2/
    clean026/concept030/grand031/progression032/mesh props lama)
    diganti total; gameplay/pad/stand tetap. Bentuk besar sedikit,
    ringan HP lambat."""
    themes = [
        (1, 0, (140, 235, 205), (255, 190, 220), (255, 120, 185),
         (95, 215, 130), (255, 170, 210), "Dragon Meadow"),
        (2, -200, (190, 235, 255), (255, 255, 255), (90, 190, 245),
         (150, 220, 235), (255, 255, 255), "Frost Dragon Peaks"),
        (3, -400, (255, 205, 160), (255, 150, 110), (245, 95, 45),
         (120, 80, 75), (255, 190, 90), "Crimson Inferno"),
        (4, -600, (170, 240, 235), (255, 235, 200), (60, 190, 230),
         (90, 210, 190), (255, 150, 185), "Abyssal Tides"),
        (5, -800, (255, 240, 205), (255, 205, 230), (250, 190, 70),
         (255, 255, 255), (255, 170, 215), "Skyward Horizons"),
        (6, -1000, (190, 165, 255), (130, 105, 220), (175, 120, 255),
         (110, 90, 190), (255, 220, 130), "Stellar Nexus"),
    ]
    for mid, cz, plaza_a, plaza_b, accent, leaf, blossom, name in themes:
        pz = cz + 38
        # Plaza radial: 16 irisan mint/pink bergantian (target).
        for i in range(16):
            ang = i / 16 * 6.28318
            col = plaza_a if i % 2 == 0 else plaza_b
            ws.add(part(f"R33Wedge{mid}_{i}", (13.5, 0.4, 36),
                        (17.5 * math.sin(ang), 0.42,
                         pz + 17.5 * math.cos(ang)), col,
                        "SmoothPlastic", can_collide=False,
                        rot=(0, math.degrees(ang), 0)))
        ws.add(part(f"R33PlazaRim{mid}", (74, 0.35, 74), (0, 0.22, pz),
                    (255, 255, 255), "SmoothPlastic", "Cylinder",
                    can_collide=False))
        # Patung naga EMAS di podium bertingkat berpermata.
        # 0.0.47: Map 1 patung DIPINDAH dari tengah plaza (0,38),
        # hanya 10 stud di depan spawn (0,48) sehingga memenuhi
        # layar dan mengagetkan saat login (screenshot pemilik
        # 2026-12-16), ke sisi kiri plaza (-50,30) ~53 stud dari
        # spawn, diperkecil (podium 17->11, patung 8,5->6 stud),
        # menghadap diagonal ke spawn/plaza. Konsep patung tetap.
        if mid == 1:
            sx, sz, srot = -50, 30, -110
            tier_d, gold_d, top_d, statue_h, statue_base = \
                11, 9, 7, 6.0, 2.55
            tier_y, gold_y, top_y = 0.7, 1.45, 2.2
            tier_h, gold_h, top_h = 0.8, 0.9, 0.7
        else:
            sx, sz, srot = 0, pz, 180
            tier_d, gold_d, top_d, statue_h, statue_base = \
                17, 13.5, 10.5, 8.5, 3.3
            tier_y, gold_y, top_y = 0.9, 1.9, 2.85
            tier_h, gold_h, top_h = 1.0, 1.1, 0.9
        ws.add(part(f"R33StatueTier{mid}", (tier_d, tier_h, tier_d),
                    (sx, tier_y, sz),
                    (245, 235, 215), "SmoothPlastic", "Cylinder"))
        ws.add(part(f"R33StatueGold{mid}", (gold_d, gold_h, gold_d),
                    (sx, gold_y, sz), (255, 200, 70), "Metal", "Cylinder",
                    can_collide=False))
        ws.add(part(f"R33StatueTop{mid}", (top_d, top_h, top_d),
                    (sx, top_y, sz), (255, 250, 240), "SmoothPlastic",
                    "Cylinder", can_collide=False))
        statue = mesh_part(f"R33Statue{mid}", f"dragon{mid}", sx, sz,
                           statue_h, rot_y=srot, base_y=statue_base)
        for prop in statue.props:
            pass
        statue.props = [p_color("Color", (255, 205, 80))
                        if '"Color"' in p else p for p in statue.props]
        statue.props = [p_token("Material", MATERIAL["Metal"])
                        if '"Material"' in p else p for p in statue.props]
        ws.add(statue)
        # 0.0.47: papan Map 1 ikut patung ke sisi kiri plaza agar
        # tidak lagi menempel di belakang spawn/kamera login.
        sign_pos = (-41, 3.4, 36) if mid == 1 else (0, 3.4, pz + 15)
        ws.children.extend(sign(f"R33PlazaSign{mid}", sign_pos,
                                f"Map {mid}\n{name}", board=accent))
        # Jalur krem lebar plaza -> farming -> gerbang, tepi aksen.
        ws.add(part(f"R33Path{mid}", (14, 0.35, 104), (0, 0.38, cz - 8),
                    (255, 232, 190), "SmoothPlastic", can_collide=False))
        for side in (-1, 1):
            ws.add(part(f"R33PathEdge{mid}_{side}", (1.1, 0.55, 104),
                        (7.4 * side, 0.45, cz - 8), accent, "Neon",
                        can_collide=False))
        # 0.0.35: pohon/bunga/rumah generik sama di semua map DIHAPUS,
        # diganti kluster ornamen beridentitas per map (ornaments035).
    # Gerbang portal PUSARAN bergembok antar map (target).
    gates = [(1, -80, "30.000", (175, 120, 255), (90, 225, 215)),
             (2, -266, "120.000", (90, 190, 245), (255, 170, 215)),
             (3, -466, "480.000", (245, 110, 60), (255, 210, 90)),
             (4, -666, "1.920.000", (70, 200, 235), (255, 150, 190)),
             (5, -866, "7.680.000", (250, 195, 80), (190, 150, 255))]
    for mid, gz, price, accent, swirl in gates:
        # 0.0.35: gerbang batu chunky + rantai + 3 gembok = SATU mesh
        # Blender (gate_chain); pusaran portal + panel harga tetap Part
        # agar warna aksen per map + teks harga jelas terbaca.
        ws.add(mesh_part(f"R33GateMesh{mid}", "gate_chain", 0, gz,
                         MESH_BOUNDS["gate_chain"][1]))
        # Pusaran: cakram konsentris + spiral bola neon.
        for i, (d, col, tr) in enumerate([(25, accent, 0.35),
                                          (19, swirl, 0.30),
                                          (13, (255, 190, 225), 0.25),
                                          (7.5, (255, 255, 255), 0.15)]):
            ws.add(part(f"R33Portal{mid}_{i}", (0.8, d, d),
                        (0, 14.1, gz - i * 0.35), col, "Neon", "Cylinder",
                        can_collide=False, transparency=tr,
                        rot=(0, 0, 90)))
        # Panel harga BESAR di depan gerbang (terbaca dari plaza).
        price_label = Item("TextLabel", "PriceText", [
            p_udim2("Size", 1, 0, 1, 0),
            p_float("BackgroundTransparency", 1),
            p_string("Text", f"MAP {mid + 1} TERKUNCI\n{price} Gold"),
            p_color("TextColor3", (255, 255, 255)),
            p_token("Font", FONT_FREDOKA),
            p_bool("TextScaled", True),
            p_float("TextStrokeTransparency", 0.3),
        ])
        price_panel = Item("Frame", "Panel", [
            p_udim2("Size", 1, 0, 1, 0),
            p_color("BackgroundColor3", (52, 34, 110)),
            p_float("BackgroundTransparency", 0.05),
            p_int("BorderSizePixel", 0),
        ], [ui_corner(22), ui_stroke((255, 215, 80), 5), price_label])
        price_gui = Item("BillboardGui", "PriceGui", [
            p_udim2("Size", 8.6, 0, 2.5, 0),
            p_vector3("StudsOffset", 0, 0, 0),
            p_bool("AlwaysOnTop", False),
            p_float("MaxDistance", 130),
        ], [price_panel])
        ws.add(part(f"R33GateSign{mid}", (13, 3.8, 0.6), (0, 5.2, gz + 9),
                    (52, 34, 110), "SmoothPlastic", transparency=1,
                    can_collide=False, children=[price_gui]))
        for side in (-1, 1):  # tiang panel harga emas
            ws.add(part(f"R33GateSignPost{mid}_{side}", (0.8, 5.2, 0.8),
                        (6.2 * side, 2.6, gz + 9), (235, 175, 55), "Metal",
                        "Cylinder", can_collide=False))
    # World Home: plaza radial ungu-pink + patung + pohon chunky.
    hx = 260
    for i in range(16):
        ang = i / 16 * 6.28318
        col = (205, 180, 255) if i % 2 == 0 else (255, 195, 225)
        ws.add(part(f"R33HomeWedge{i}", (13.5, 0.4, 36),
                    (hx + 17.5 * math.sin(ang), 0.42,
                     24 + 17.5 * math.cos(ang)), col, "SmoothPlastic",
                    can_collide=False, rot=(0, math.degrees(ang), 0)))
    ws.add(part("R33HomeStatueGold", (13.5, 1.1, 13.5), (hx, 1.4, 24),
                (255, 200, 70), "Metal", "Cylinder", can_collide=False))
    home_statue = mesh_part("R33HomeStatue", "dragon6", hx, 24, 8.5,
                            rot_y=180, base_y=2.0)
    home_statue.props = [p_color("Color", (255, 205, 80))
                         if '"Color"' in p else p
                         for p in home_statue.props]
    ws.add(home_statue)

def rebuild034(ws):
    """0.0.34 ROMBAK MAP 1 mengikuti referensi Pet Simulator +
    render target: plaza checker krem-pink, bukit latar berlapis,
    pelangi raksasa, pohon chunky besar, awan melayang, pagar
    bunga, lampu jalur, papan nama besar. Bentuk besar sedikit,
    ringan HP. Map lain menyusul setelah Map 1 memuaskan pemilik."""
    # Plaza checker krem-pink berpinggiran putih (spawn area).
    for ix in range(-5, 6):
        for iz in range(1, 7):  # 0.0.44 plaza mulai z=19, di luar pagar z=10
            color = (242, 226, 188) if (ix + iz) % 2 == 0 else (199, 132, 224)  # 0.0.49 checker ungu-krem render target
            ws.add(part(f"R34Tile{ix}_{iz}", (11, 0.3, 11),
                        (ix * 11, 0.55, iz * 11 + 8), color,
                        "SmoothPlastic", can_collide=False))
    ws.add(part("R34PlazaRim", (128, 0.4, 76), (0, 0.32, 50),
                (64, 214, 196), "SmoothPlastic", can_collide=False))  # 0.0.49 bingkai teal render
    # Bukit latar berlapis mengelilingi Map 1 (siluet Pet Sim).
    hills = [(-88, 30, 34, 20), (88, 30, 34, 20), (-92, -30, 38, 24),
             (92, -30, 38, 24), (-70, -78, 30, 18), (70, -78, 30, 18),
             (0, 96, 44, 22)]
    for i, (x, z, d, h) in enumerate(hills):
        ws.add(part(f"R34Hill{i}", (d, h, d), (x, h / 2 - 2, z),
                    (105, 205, 125) if i % 2 == 0 else (130, 220, 145),
                    "SmoothPlastic", "Ball", can_collide=False))
    # Pohon chunky besar + semak bunga pengapit jalur.
    for i, (x, z, s) in enumerate([(-64, 38, 1.45), (58, 28, 1.1),
                                   (-56, -26, 1.0), (66, -14, 1.35),
                                   (-38, 64, 0.9)]):
        ws.add(part(f"R34Trunk{i}", (3.2 * s, 11 * s, 3.2 * s),
                    (x, 5.5 * s, z), (160, 105, 70), "Wood",
                    "Cylinder", can_collide=False))
        for j, (dx, dy, r) in enumerate([(0, 14, 8.5), (-5.5, 11, 6),
                                         (5.5, 11.5, 6.4)]):
            col = (255, 175, 215) if (i + j) % 3 == 2 else (95, 215, 130)
            ws.add(part(f"R34Canopy{i}_{j}",
                        (r * 2 * s, r * 1.5 * s, r * 2 * s),
                        (x + dx * s, dy * s, z), col, "SmoothPlastic",
                        "Ball", can_collide=False))
    # 0.0.44 tiang lampu + bola lampu + semak bola dihapus.
    # Papan nama besar Map 1 di atas jalur masuk farming.
    for side in (-1, 1):
        ws.add(part(f"R34ArchPost{side}", (2.6, 16, 2.6),
                    (13 * side, 8, 10), (255, 150, 195),
                    "SmoothPlastic", "Cylinder", can_collide=False))
    ws.add(part("R34ArchBeam", (29, 3.2, 2.2), (0, 15.5, 10),
                (255, 120, 185), "SmoothPlastic", can_collide=False))
    ws.children.extend(sign("R34ArchSign", (0, 12.5, 11.5),
                            "DRAGON MEADOW\nAREA FARMING",
                            board=(236, 64, 170)))
    # Lantai farming kotak-kotak hijau muda.
    for ix in range(-6, 7):
        for iz in range(7):  # 0.0.44 lantai farming penuh z 10..-70
            color = (150, 232, 160) if (ix + iz) % 2 == 0 else (118, 216, 143)
            ws.add(part(f"R34FarmTile{ix}_{iz}", (11, 0.28, 11),
                        (ix * 11, 0.42, 5 - iz * 11), color,
                        "SmoothPlastic", can_collide=False))




def ornaments035(ws):
    """0.0.35 tugas D: ornamen TERKONSEP per map (mesh Blender
    blender-v0035-ornamen, 1 MeshPart per kluster kaya detail),
    simetris kiri-kanan, proporsional (tinggi 9-13 stud, di tepi
    plaza/jalur, tidak menutupi layar/jalan), identitas jelas:
    Map1 pohon daun-bunga sakura+bunga raksasa+jamur+kupu-kupu,
    Map2 pinus salju+kristal es+manusia salju,
    Map3 gunung lava+kolam lava+obsidian+api,
    Map4 koral+kerang mutiara+ombak+bintang laut,
    Map5 pulau awan+pilar langit+pelangi+bintang,
    Map6 planet bercincin+kristal+bulan sabit+komet.
    Plus: alas cakram tema, lampu jalur bertema, papan nama besar
    map. Area farming tetap HANYA minion (ornamen di luar pagar)."""
    maps = [
        (1, 0, "Map 1\nDragon Meadow", (255, 120, 185), (255, 215, 90)),
        (2, -200, "Map 2\nFrost Dragon Peaks", (90, 190, 245), (210, 245, 255)),
        (3, -400, "Map 3\nCrimson Inferno", (245, 110, 60), (255, 190, 80)),
        (4, -600, "Map 4\nAbyssal Tides", (70, 200, 235), (255, 150, 190)),
        (5, -800, "Map 5\nSkyward Horizons", (250, 195, 80), (255, 200, 230)),
        (6, -1000, "Map 6\nStellar Nexus", (175, 120, 255), (255, 220, 130)),
    ]
    gates_z = {1: -80, 2: -266, 3: -466, 4: -666, 5: -866, 6: None}
    # (dx, dz relatif cz, tinggi) — semua berpasangan simetris.
    spots = [(70, 16, 11), (78, -42, 12)]  # 0.0.41: 2 pasang simetris
    def _fit(key, h):
        bx, by, _bz = MESH_BOUNDS[key]
        return h if bx / by <= 1.05 else h * 1.05 * by / bx
    for mid, cz, name, accent, accent2 in maps:
        key = f"orn{mid}"
        for i, (dx, dz, h) in enumerate(spots):
            if False:
                continue  # Map 1: plaza padat R34 + stand gold (-40,-14)
            for side in (-1, 1):
                # 0.0.42 asimetris alami (pemilik: tidak perlu
                # simetris, yang penting enak dilihat).
                jx = ((mid * 13 + i * 7 + (3 if side > 0 else 0)) % 9) - 4
                jz = ((mid * 7 + i * 11 + (5 if side > 0 else 0)) % 13) - 6
                x, z = dx * side + jx, cz + dz + jz
                hh = h * (0.88 + ((mid + i + (1 if side > 0 else 0)) % 4) * 0.09)
                ws.add(mesh_part(f"O35Orn{mid}_{i}_{side}", key, x, z, _fit(key, hh),
                                 rot_y=side * (14 + (mid * 9 + i * 17) % 40)))
        # Pengapit gerbang portal (di luar jalur, menghadap plaza).
        gz = gates_z[mid]
        if gz is not None:
            for side in (-1, 1):
                x, z = 30 * side, gz + 7
                ws.add(mesh_part(f"O35GateOrn{mid}_{side}", key, x, z, _fit(key, 10.5),
                                 rot_y=-24 * side))
        # 0.0.44 lampu tiang+bola semua map dihapus.
        # Papan nama besar map di belakang spawn (identitas dari jauh).
        _grand_sign(ws, f"O35M{mid}", 0, cz + 68, name, accent)
    # World Home: campuran meadow + galaksi simetris + papan nama.
    hx = 260
    for i, (key, dx, dz, h) in enumerate([("orn1", -56, 38, 12),
                                          ("orn6", 56, 38, 12)]):
        ws.add(mesh_part(f"O35HomeOrn{i}", key, hx + dx, dz, _fit(key, h),
                         rot_y=18 if dx > 0 else -18))
    _grand_sign(ws, "O35Home", hx, -78, "World Home\nSemua Telur Naga",
                (165, 125, 255))


def nature046(ws):
    """0.0.46 pohon/ornamen/rumput/lantai lebih maksimal per tema
    (render blender-nature046): lantai checker Map 2 disamakan
    Map 3-6, pohon besar tema 2 per map asimetris diagonal,
    petak tanah/rumput datar + rumpun rumput tema di tepi plaza
    (di luar pagar farming; farming tetap hanya minion).
    Sedikit bentuk besar, ringan HP, tidak berlebihan."""
    czs = {1: 0, 2: -200, 3: -400, 4: -600, 5: -800, 6: -1000}
    # Lantai checker Map 2 (Frost) seperti Map 3-6.
    for ix in range(-4, 5):
        for iz in range(-5, 6):
            color = (225, 246, 255) if (ix + iz) % 2 == 0 else (175, 225, 250)
            ws.add(part(f"Tile2_{ix}_{iz}", (11, 0.24, 11),
                        (ix * 11, 0.12, -200 + iz * 11), color,
                        "SmoothPlastic", can_collide=False))
    tree_key = {1: "orn1_tree_fruit", 2: "orn2_tree_ice",
                3: "orn3_dead_tree", 4: "orn4_coral_pink",
                5: "orn5_tree_cloud", 6: "orn6_star_tree"}
    pine_key = {1: "orn1_pine", 2: "orn2_pine_snow",
                3: "orn3_lava_rock_big", 4: "orn4_coral_orange",
                5: "orn5_crystal_gold", 6: "orn6_crystal_purple"}
    grass_key = {1: "orn1_grass", 2: "orn2_grass_ice",
                 3: "orn3_mushroom_fire", 4: "orn4_seaweed_small",
                 5: "orn5_cloud_pink", 6: "orn6_grass_purple"}
    patch_col = {1: ((80, 205, 105), (255, 190, 220)),
                 2: ((185, 232, 252), (255, 255, 255)),
                 3: ((105, 72, 66), (255, 150, 80)),
                 4: ((120, 225, 205), (255, 195, 215)),
                 5: ((255, 232, 190), (255, 205, 230)),
                 6: ((140, 112, 220), (255, 226, 150))}
    for mid, cz in czs.items():
        jx = (mid * 7) % 5 - 2
        # Pohon besar tema: diagonal asimetris, tinggi 10-12.
        ws.add(mesh_part(f"N46Tree{mid}_A", tree_key[mid],
                         -76 + jx, cz + 66, 11.5,
                         rot_y=(mid * 41) % 360))
        ws.add(mesh_part(f"N46Tree{mid}_B", pine_key[mid],
                         82 - jx, cz - 58, 10.0,
                         rot_y=(mid * 67 + 30) % 360))
        # Petak tanah/rumput datar tepi plaza (asimetris).
        spots = [(-68, 30, 13), (70, 34, 11), (-58, 62, 10),
                 (62, 64, 12), (-82, 46, 11), (82, 54, 10)]
        for i, (dx, dz, d) in enumerate(spots):
            x = dx + ((mid * 11 + i * 7) % 7) - 3
            z = cz + dz + ((mid * 5 + i * 9) % 9) - 4
            col = patch_col[mid][i % 2]
            ws.add(part(f"N46Patch{mid}_{i}", (d, 0.22, d * 0.82),
                        (x, 0.11, z), col, "SmoothPlastic", "Cylinder",
                        can_collide=False))
        # Rumpun rumput tema kecil di tepi plaza (luar farming).
        tufts = [(-52, 24), (-64, 44), (54, 26), (68, 48),
                 (-46, 58), (48, 60), (-72, 58), (74, 22)]
        for i, (dx, dz) in enumerate(tufts):
            x = dx + ((mid * 13 + i * 17) % 9) - 4
            z = cz + dz + ((mid * 7 + i * 11) % 11) - 5
            h = 1.5 + ((mid + i) % 3) * 0.35
            ws.add(mesh_part(f"N46Grass{mid}_{i}", grass_key[mid],
                             x, z, h, rot_y=(i * 47 + mid * 23) % 360,
                             base_y=0.05))



def plaza049(ws):
    """0.0.49 PASANG render target plaza Map 1 yang disetujui
    pemilik (blender-plaza048): checker ungu-krem (rebuild034),
    jalur krem tepi pink neon (R33Path) + chevron emas, gerbang
    pink berbola emas, pelangi raksasa di belakang farming,
    bukit hijau tengah, awan putih melayang, bola cyan di pilar
    Rebirth. Bentuk besar sedikit (~85 part), ringan HP,
    farming tetap hanya minion (chevron = marka lantai jalur)."""
    import math
    # Chevron emas di jalur tengah spawn -> gerbang farming.
    for i, z in enumerate((42, 33, 24, 15, 6, -3, -12)):
        for side in (-1, 1):
            ws.add(part(f"R49Chevron{i}_{side}", (5.2, 0.32, 1.5),
                        (2.35 * side, 0.78, z), (255, 190, 45), "Neon",
                        can_collide=False, rot=(0, -38 * side, 0)))
    # Bola emas di puncak tiang gerbang + alas cakram pink.
    for side in (-1, 1):
        ws.add(part(f"R49GateBall{side}", (4.4, 4.4, 4.4),
                    (13 * side, 17.6, 10), (255, 214, 80), "Neon",
                    "Ball", can_collide=False))
        ws.add(part(f"R49GateBase{side}", (6.4, 0.7, 6.4),
                    (13 * side, 0.85, 10), (244, 140, 195),
                    "SmoothPlastic", "Cylinder", can_collide=False))
    # Pelangi raksasa belakang farming (render): 6 pita, segmen
    # kotak miring mengikuti lengkung, kaki di x +-46.
    bands = [(255, 90, 90), (255, 165, 60), (255, 225, 80),
             (110, 225, 140), (90, 190, 255), (190, 130, 255)]
    for r, color in enumerate(bands):
        rr = 46 - r * 2.7
        for i in range(11):
            ang = math.pi * (i + 0.5) / 11
            ws.add(part(f"R49Rainbow{r}_{i}", (10.5, 2.6, 2.6),
                        (math.cos(ang) * rr, math.sin(ang) * rr, -66),
                        color, "Neon", can_collide=False,
                        rot=(0, 0, math.degrees(ang) - 90)))
    # Bukit hijau tengah di bawah pelangi, belakang gerbang.
    ws.add(part("R49HillCenter", (96, 30, 34), (0, 1, -92),
                (105, 205, 125), "SmoothPlastic", "Ball",
                can_collide=False))
    # Awan putih melayang (render): 4 kluster 3 bola pipih.
    for i, (x, y, z, s) in enumerate([(-58, 42, -30, 1.2),
                                      (54, 46, -44, 1.0),
                                      (-34, 50, 26, 0.85),
                                      (66, 40, 18, 0.9)]):
        for j, (dx, dy, d) in enumerate([(0, 0, 13), (-7, -1, 9),
                                         (7, -0.6, 10)]):
            ws.add(part(f"R49Cloud{i}_{j}",
                        (d * s, d * 0.42 * s, d * 0.7 * s),
                        (x + dx * s, y + dy * s, z),
                        (255, 255, 255), "SmoothPlastic", "Ball",
                        can_collide=False))
    # Bola cyan menyala di puncak pilar Rebirth + cincin pad.
    ws.add(part("R49RebirthBall", (3.6, 3.6, 3.6), (40, 13.4, 6),
                (120, 235, 255), "Neon", "Ball", can_collide=False))
    ws.add(part("R49RebirthRing", (13.5, 0.5, 13.5), (40, 0.95, 14),
                (90, 220, 235), "Neon", "Cylinder", can_collide=False))


def overhaul052(ws):
    """0.0.52 TOTAL VISUAL OVERHAUL (audit ai-team/visual-audit-0.0.52.md):
    landmark tema + NPC pemandu hidup + firefly per world, semua di
    tepi plaza (farming tetap hanya minion), part sederhana ringan HP.
    Animasi orb/NPC/kristal + lighting per world di AnimClient."""
    themes = [
        (1, 0, (255, 150, 195), (120, 220, 140), (255, 235, 170)),
        (2, -200, (140, 220, 255), (220, 245, 255), (190, 240, 255)),
        (3, -400, (255, 120, 60), (120, 70, 60), (255, 180, 90)),
        (4, -600, (80, 210, 235), (255, 150, 180), (170, 245, 255)),
        (5, -800, (255, 210, 100), (255, 244, 214), (255, 240, 190)),
        (6, -1000, (190, 140, 255), (90, 70, 170), (225, 200, 255)),
    ]
    for mid, cz, accent, soft, glow in themes:
        # Landmark: pilar kembar + orb melayang berdenyut (klien).
        for i, sx in enumerate((-76, 76)):
            ws.add(part(f"OverhaulPillar{mid}_{i}", (3.2, 15, 3.2),
                        (sx, 7.5, cz + 62), soft, "SmoothPlastic",
                        "Cylinder"))
            ws.add(part(f"OverhaulPillarCap{mid}_{i}", (4.6, 1.4, 4.6),
                        (sx, 15.4, cz + 62), accent, "Neon", "Cylinder",
                        can_collide=False))
            orb = part(f"OverhaulOrb{mid}_{i}", (3.4, 3.4, 3.4),
                       (sx, 18.6, cz + 62), accent, "Neon", "Ball",
                       can_collide=False, transparency=0.15)
            _sparkles(orb, glow, rate=4)
            orb.children.append(Item("PointLight", "OrbLight", [
                p_color("Color", accent), p_float("Brightness", 0.8),
                p_float("Range", 22)]))
            ws.add(orb)
        # Kluster kristal tema asimetris di sudut plaza.
        for i, (x, z, h, tilt) in enumerate([
                (-70, cz + 30, 7, 14), (-66, cz + 26, 4.6, -18),
                (70, cz + 38, 6, -12), (74, cz + 33, 4, 20)]):
            ws.add(part(f"OverhaulCrystal{mid}_{i}", (1.8, h, 1.8),
                        (x, h / 2 - 0.4, z), accent, "Ice",
                        can_collide=False, transparency=0.12,
                        rot=(tilt, i * 35, tilt // 2)))
        # Jamur / karang / bunga tema + batu, tersebar tepi plaza.
        for i, (x, z) in enumerate([(-62, cz + 56), (64, cz + 24),
                                    (-58, cz + 20), (58, cz + 58)]):
            ws.add(part(f"OverhaulShroomStem{mid}_{i}", (1.1, 2.2, 1.1),
                        (x, 1.1, z), (255, 246, 230), "SmoothPlastic",
                        "Cylinder", can_collide=False))
            ws.add(part(f"OverhaulShroomCap{mid}_{i}", (3.2, 1.5, 3.2),
                        (x, 2.7, z), accent, "SmoothPlastic", "Ball",
                        can_collide=False))
            ws.add(part(f"OverhaulRock{mid}_{i}", (2.6, 1.7, 2.2),
                        (x + 4, 0.7, z + 2), soft, "Concrete", "Ball",
                        can_collide=False, rot=(0, i * 47, 0)))
        # Firefly / bara / gelembung / bintang lingkungan (rate rendah).
        for i, (x, z) in enumerate([(-48, cz + 40), (48, cz + 44)]):
            anchor = part(f"OverhaulFirefly{mid}_{i}", (30, 6, 30),
                          (x, 5, z), glow, "Neon", can_collide=False,
                          transparency=1)
            _sparkles(anchor, glow, rate=3)
            ws.add(anchor)
        # NPC pemandu naga kecil hidup (dianimasikan klien: napas,
        # kepala menoleh, tangan melambai saat pemain dekat).
        nx, nz = (18 if mid % 2 else -18), cz + 40
        npc = Item("Model", f"GuideNPC{mid}")
        npc.add(part("Body", (2.2, 2.6, 1.4), (nx, 2.2, nz), accent,
                     "SmoothPlastic", can_collide=False))
        npc.add(part("Head", (2.0, 1.9, 1.9), (nx, 4.6, nz),
                     (255, 224, 196), "SmoothPlastic", "Ball",
                     can_collide=False))
        npc.add(part("Hat", (2.7, 0.7, 2.7), (nx, 5.7, nz), accent,
                     "SmoothPlastic", "Cylinder", can_collide=False))
        npc.add(part("HatTop", (1.5, 1.3, 1.5), (nx, 6.5, nz), accent,
                     "SmoothPlastic", "Cylinder", can_collide=False))
        # 0.0.53 mulut bicara + pipi (dianimasikan klien).
        npc.add(part("Mouth", (0.55, 0.22, 0.18), (nx, 4.25, nz - 0.92),
                     (150, 70, 90), "SmoothPlastic", "Ball",
                     can_collide=False))
        for side, sx in (("Left", -1), ("Right", 1)):
            npc.add(part(side + "Cheek", (0.42, 0.3, 0.16),
                         (nx + sx * 0.62, 4.42, nz - 0.88),
                         (255, 170, 190), "SmoothPlastic", "Ball",
                         can_collide=False))
            npc.add(part(side + "Arm", (0.8, 2.4, 0.8),
                         (nx + sx * 1.6, 2.6, nz), accent,
                         "SmoothPlastic", "Cylinder", can_collide=False))
            npc.add(part(side + "Leg", (0.9, 1.2, 0.9),
                         (nx + sx * 0.6, 0.6, nz), (90, 80, 140),
                         "SmoothPlastic", "Cylinder", can_collide=False))
            npc.add(part(side + "Eye", (0.28, 0.36, 0.2),
                         (nx + sx * 0.42, 4.8, nz - 0.92), (40, 35, 60),
                         "SmoothPlastic", "Ball", can_collide=False))
        ws.add(npc)
        ws.children.extend(sign(f"GuideNPCSign{mid}", (nx, 8.2, nz),
                                "Pemandu Naga\nSelamat datang!",
                                board=accent))
    # World Home: orb pastel + firefly.
    for i, sx in enumerate((206, 314)):
        orb = part(f"OverhaulOrbHome_{i}", (3.4, 3.4, 3.4), (sx, 12, 40),
                   (255, 170, 225), "Neon", "Ball", can_collide=False,
                   transparency=0.15)
        _sparkles(orb, (255, 220, 245), rate=4)
        ws.add(orb)


def overhaul053(ws):
    """0.0.53: kupu-kupu/kunang tema per map (orbit+kepak klien),
    tepi plaza, ringan. Gestur/perilaku/VFX lain di klien+server."""
    themes = [
        (1, 0, (255, 150, 215)), (2, -200, (170, 230, 255)),
        (3, -400, (255, 170, 90)), (4, -600, (130, 235, 255)),
        (5, -800, (255, 225, 130)), (6, -1000, (215, 170, 255)),
    ]
    for mid, cz, color in themes:
        for i, (x, z) in enumerate([(-56, cz + 48), (56, cz + 34),
                                    (-30, cz + 64), (34, cz + 58)]):
            ws.add(part(f"OverhaulButterfly{mid}_{i}", (1.4, 0.16, 0.62),
                        (x, 4.2 + i * 0.7, z), color, "Neon",
                        can_collide=False, transparency=0.12))
        # Shrine telur kristal Blender orisinal (2684 tris,
        # asset Approved) di sudut plaza tiap map.
        if "shrine053" in MESH_IDS:
            ws.add(mesh_part(f"CrystalEggShrine{mid}", "shrine053",
                             62, cz + 52, 11, rot_y=-35, base_y=0))


def build_workspace():
    ws = Item("Workspace", "Workspace", [
        p_bool("StreamingEnabled", True),
        p_int("StreamingMinRadius", 70),
        p_int("StreamingTargetRadius", 85),
    ])

    # --- Dunia 1: Dragon Meadow ---
    ws.add(part("Baseplate", (185, 1, 185), (0, -0.5, 0),
                (110, 205, 118), "SmoothPlastic"))
    ws.add(part("SpawnLocation", (10, 1, 10), (0, 0.5, 48),
                (240, 240, 240), "Concrete", class_name="SpawnLocation"))
    ws.add(part("MainPath", (12, 0.2, 140), (0, 0.1, -12),
                (242, 222, 178), "SmoothPlastic", can_collide=False))

    # 0.0.48: 3 papan menumpuk di spawn -> 1 papan sambutan besar
    # di kiri spawn; misi sudah tampil di HUD atas-kiri.
    ws.children.extend(sign("WelcomeSign", (-24, 3.5, 44),
                "Hatch A Dragon Simulator\nVersi 0.0.54"))

    # Stand telur Map 1 (menu Hatch fisik di map)
    egg_stand(ws, "EggStand", -40, 14, (255, 110, 190), (255, 235, 250),
              "Telur Map 1\n300 Gold")

    # Pad Rebirth
    ws.add(part("RebirthPad", (10, 1, 10), (40, 0.5, 14),
                (60, 230, 220), "Neon"))
    ws.add(part("RebirthPillar", (2, 12, 2), (40, 6, 6),
                (40, 160, 200), "Ice"))
    ws.children.extend(sign("RebirthSign", (40, 3.5, 25),
                "Rebirth\nMulai 75.000 Gold\nDapat Rebirth Point"))

    # Gerbang dunia kedua (teleport per pemain; dinding hanya visual)
    ws.add(part("World2GatePad", (12, 1, 8), (0, 0.5, -74),
                (255, 200, 40), "Neon"))
    ws.add(part("World2GateWall", (15, 14, 1), (0, 7, -80),
                (150, 220, 255), "Glass", transparency=0.45))
    ws.children.extend(sign("GateSign", (16, 4, -57),
                "Dunia 2\nFrost Dragon Peaks\n30.000 Gold"))

    # Pohon/batu Map 1: model Blender dari server.

    # --- Dunia 2: Frost Dragon Peaks ---
    ws.add(part("World2Baseplate", (170, 1, 145), (0, -0.5, -200),
                (205, 238, 255), "SmoothPlastic"))
    ws.add(part("World2Spawn", (10, 1, 10), (0, 0.5, -146),
                (240, 250, 255), "Concrete"))
    ws.add(part("World2ReturnPad", (10, 1, 8), (66, 0.5, -146),
                (255, 200, 40), "Neon"))
    ws.children.extend(sign("World2Sign", (0, 3.5, -156),
                "Frost Dragon Peaks"))
    # Stand telur Map 2 + Rebirth Map 2 + pad ke World Home
    egg_stand(ws, "World2EggStand", -58, -180, (120, 220, 255),
              (255, 255, 255), "Telur Map 2\n600 Gold")
    ws.add(part("World2RebirthPad", (10, 1, 10), (58, 0.5, -180),
                (60, 230, 220), "Neon", "Cylinder"))
    ws.children.extend(sign("World2RebirthSign", (58, 3.2, -170),
                            "Rebirth\nDapat Rebirth Point\nuntuk Skill Tree"))
    ws.add(part("HomePad", (9, 1, 9), (62, 0.5, 52),
                (255, 138, 188), "Neon", "Cylinder"))
    ws.children.extend(sign("HomePadSign", (62, 3.2, 61), "World Home"))
    ws.add(part("World2HomePad", (9, 1, 9), (-66, 0.5, -146),
                (255, 138, 188), "Neon", "Cylinder"))
    ws.children.extend(sign("World2HomePadSign", (-66, 3.2, -137),
                            "World Home"))

    # --- World Home: semua telur Map 1 sampai akhir dalam satu tempat ---
    hx = 260
    ws.add(part("HomeBaseplate", (130, 1, 140), (hx, -0.5, -12),
                (232, 222, 255), "SmoothPlastic"))
    ws.add(part("HomeSpawn", (10, 1, 10), (hx, 0.5, 36),
                (255, 255, 255), "SmoothPlastic", "Cylinder"))
    ws.children.extend(sign("HomeSign", (hx, 3.4, 46),
                            "World Home\nSemua telur ada di sini"))
    egg_stand(ws, "HomeEggStand1", hx - 30, -14, (255, 110, 190),
              (255, 235, 250), "Telur Map 1\n300 Gold")
    egg_stand(ws, "HomeEggStand2", hx + 30, -14, (120, 220, 255),
              (255, 255, 255), "Telur Map 2\n600 Gold")
    egg_stand(ws, "GoldEggStand1", -40, 44, (255, 205, 60),
              (255, 110, 190), "Telur GOLD Map 1\n2.400 Gold\nNaga Emas 1,5-1,7x")
    egg_stand(ws, "GoldEggStand2", -58, -156, (255, 205, 60),
              (120, 220, 255), "Telur GOLD Map 2\n4.800 Gold\nNaga Emas 1,5-1,7x")
    egg_stand(ws, "HomeGoldEggStand1", hx - 15, -14, (255, 205, 60),
              (255, 110, 190), "Telur GOLD Map 1\n2.400 Gold")
    egg_stand(ws, "HomeGoldEggStand2", hx + 15, -14, (255, 205, 60),
              (120, 220, 255), "Telur GOLD Map 2\n4.800 Gold")
    home_eggs = [(3, (255, 120, 60), "1.200", "9.600"),
                 (4, (70, 190, 235), "2.400", "19.200"),
                 (5, (255, 235, 200), "4.800", "38.400"),
                 (6, (160, 120, 255), "9.600", "76.800")]
    for i, (map_id, color, price, gold_price) in enumerate(home_eggs):
        egg_stand(ws, f"HomeEggStand{map_id}", hx - 45 + i * 30, -38,
                  color, (255, 255, 255),
                  f"Telur Map {map_id}\n{price} Gold")
        egg_stand(ws, f"HomeGoldEggStand{map_id}", hx - 45 + i * 30, -64,
                  (255, 205, 60), color,
                  f"Telur GOLD Map {map_id}\n{gold_price} Gold")
    for i, dx in enumerate((-52, -26, 0, 26, 52), 3):
        ws.add(part(f"HomeReturnPad{i}", (9, 1, 9), (hx + dx, 0.5, 52),
                    (190, 160, 255), "Neon", "Cylinder"))
        ws.children.extend(sign(f"HomeReturnSign{i}", (hx + dx, 3.2, 61),
                                f"Ke Map {i}"))
    ws.add(part("HomeRebirthPad", (10, 1, 10), (hx, 0.5, 8),
                (60, 230, 220), "Neon", "Cylinder"))
    ws.children.extend(sign("HomeRebirthSign", (hx, 3.2, 17),
                            "Rebirth\nDapat Rebirth Point\nuntuk Skill Tree"))
    ws.add(part("HomeReturnPad1", (9, 1, 9), (hx - 34, 0.5, 36),
                (126, 217, 130), "Neon", "Cylinder"))
    ws.children.extend(sign("HomeReturnSign1", (hx - 34, 3.2, 45),
                            "Ke Map 1"))
    ws.add(part("HomeReturnPad2", (9, 1, 9), (hx + 34, 0.5, 36),
                (140, 220, 255), "Neon", "Cylinder"))
    ws.children.extend(sign("HomeReturnSign2", (hx + 34, 3.2, 45),
                            "Ke Map 2"))

    # --- Minion 0.0.4: rarity Common-Mythical, 10-30 per map ---
    # Jumlah aktif: Map1 10, Map2 14, Map3 18, Map4 22, Map5 26, Map6 30.
    # Rarity di-roll server tiap spawn/respawn; statistik dasar di sini
    # adalah basis Common, elite basis Legendary/Mythical terjamin.
    minions = ws.add(Item("Folder", "Minions"))
    minion_counts = {1: 10, 2: 14, 3: 18, 4: 22, 5: 26, 6: 30}
    for map_id, cz in [(1, 0), (2, -200), (3, -400), (4, -600),
                       (5, -800), (6, -1000)]:
        hp_mult = 1.8 ** (map_id - 1)
        gold_mult = 1.2 ** (map_id - 1)
        count = minion_counts[map_id]
        # 0.0.5: sebar deterministik DI DALAM area farming
        # (x -66..66, z cz-57..cz-30), grid jitter agar tidak bertumpuk.
        spots = []
        cols = 6
        rows = max(1, (count - 2 + cols) // cols)
        for i in range(count - 1):
            gx = -70 + (i % cols) * 28 + ((i * 37) % 7) - 3
            gz = cz + 2 - (i // cols) * (64 / max(1, rows - 1)) \
                - ((i * 23) % 5)
            spots.append((max(-74, min(74, gx)),
                          max(cz - 64, min(cz + 4, gz))))
        for i, (x, z) in enumerate(spots, 1):
            minions.add(part(
                f"Minion{map_id}_{i}", (2.0, 2.4, 2.0), (x, 1.2, z),
                (120, 190, 130), "SmoothPlastic", "Ball",
                can_collide=False,
                # 0.0.35: kaki visual di permukaan lantai farming
                # (Map 1 ubin 0,56; map lain FarmFloor 0,18).
                children=[mesh_part("Visual", f"minion{map_id}", x, z, 2.75,
                                    base_y=0.56 if map_id == 1
                                    else 0.18)] + [
                    int_value("MaxHealth", round(90 * hp_mult)),
                    int_value("RewardGold", round(45 * gold_mult)),
                    int_value("RewardGems", 0),
                    int_value("RespawnSeconds", 10),
                    int_value("MapId", map_id),
                    int_value("Elite", 0),
                    int_value("Damage", round(6 * hp_mult)),
                ]))
        minions.add(part(
            f"MinionElite{map_id}", (3.0, 3.7, 3.0), (-60, 1.85, cz - 58),
            (165, 110, 235), "SmoothPlastic", "Ball", can_collide=False,
            children=[mesh_part("Visual", f"minion_elite{map_id}", -60, cz - 58,
                                4, base_y=0.56 if map_id == 1
                                else 0.18)] + [
                int_value("MaxHealth", round(90 * hp_mult)),
                int_value("RewardGold", round(45 * gold_mult)),
                int_value("RewardGems", 0),
                int_value("RespawnSeconds", 25),
                int_value("MapId", map_id),
                int_value("Elite", 1),
                int_value("Damage", round(6 * hp_mult)),
            ]))

    # --- AREA FARMING kotak 0.0.5 (gaya Pet Simulator 99) ---
    # Plaza (spawn, stand telur, toko, Rebirth) di depan z > cz-26;
    # area farming berpagar di belakang: x -72..72, z cz-60..cz-26,
    # berisi HANYA minion. Celah masuk di tengah pagar depan,
    # celah gerbang di tengah pagar belakang (kecuali Map 6).
    # Kotak sama persis dengan FARM_ZONES di MainServer.
    farm_themes = {
        1: ((255, 150, 195), (150, 225, 150)),
        2: ((120, 205, 255), (215, 242, 255)),
        3: ((255, 120, 60), (215, 150, 125)),
        4: ((80, 200, 240), (250, 235, 195)),
        5: ((255, 205, 90), (235, 244, 255)),
        6: ((185, 140, 255), (130, 110, 205)),
    }
    for mid, cz in [(1, 0), (2, -200), (3, -400), (4, -600),
                    (5, -800), (6, -1000)]:
        accent, floor = farm_themes[mid]
        x1, x2, z1, z2 = -80, 80, cz - 70, cz + 10  # 0.0.39: 160x80=52% map
        # Lantai area farming + garis tema di tepi dalam.
        ws.add(part(f"FarmFloor{mid}", (x2 - x1, 0.18, z2 - z1),
                    (0, 0.09, (z1 + z2) / 2), floor, "SmoothPlastic",
                    can_collide=False))
        for name, size, pos in [
                ("South", (x2 - x1, 0.3, 1.0), (0, 0.25, z1 + 0.6)),
                ("North", (x2 - x1, 0.3, 1.0), (0, 0.25, z2 - 0.6)),
                ("West", (1.0, 0.3, z2 - z1), (x1 + 0.6, 0.25,
                                                (z1 + z2) / 2)),
                ("East", (1.0, 0.3, z2 - z1), (x2 - 0.6, 0.25,
                                                (z1 + z2) / 2))]:
            ws.add(part(f"FarmLine{mid}{name}", size, pos, accent,
                        "Neon", can_collide=False))
        # Pagar chunky: rel ganda warna tema + tiang bola putih.
        # Rel depan & belakang dua segmen, celah tengah 16 stud.
        gap = 8
        segments = []
        for zz, has_gap in [(z2, True), (z1, mid < 6)]:
            if has_gap:
                segments.append(((x1 - gap) / 2, zz, -gap - x1))
                segments.append(((gap + x2) / 2, zz, x2 - gap))
            else:
                segments.append((0, zz, x2 - x1))
        for i, (cxr, zz, length) in enumerate(segments):
            for j, ry in enumerate((1.1, 2.5)):
                ws.add(part(f"FarmRail{mid}_{i}_{j}",
                            (length, 0.55, 0.55), (cxr, ry, zz),
                            accent, "SmoothPlastic", "Cylinder"))
        for i, xx in enumerate((x1, x2)):
            for j, ry in enumerate((1.1, 2.5)):
                ws.add(part(f"FarmSideRail{mid}_{i}_{j}",
                            (z2 - z1, 0.55, 0.55), (xx, ry, (z1 + z2) / 2),
                            accent, "SmoothPlastic", "Cylinder",
                            rot=(0, 90, 0)))
        posts = []
        for x in range(x1, x2 + 1, 40):
            if abs(x) > gap:
                posts.append((x, z2))
            if mid == 6 or abs(x) > gap:
                posts.append((x, z1))
        for z in range(z1 + 27, z2, 27):
            posts += [(x1, z), (x2, z)]
        posts += [(-gap - 1, z2), (gap + 1, z2)]
        if mid < 6:
            posts += [(-gap - 1, z1), (gap + 1, z1)]
        for i, (x, z) in enumerate(posts):
            ws.add(part(f"FarmPost{mid}_{i}", (1.5, 3.6, 1.5),
                        (x, 1.8, z), (255, 255, 255), "SmoothPlastic",
                        "Ball"))
        # Gerbang masuk: dua tiang tinggi + papan AREA FARMING.
        for i, xx in enumerate((-gap - 1, gap + 1)):
            ws.add(part(f"FarmGatePost{mid}_{i}", (2.0, 6.5, 2.0),
                        (xx, 3.25, z2), accent, "SmoothPlastic", "Ball"))
        ws.children.extend(sign(
            f"FarmZone{mid}Sign", (0, 5.5, z2 + 2),
            "AREA FARMING\nLawan minion untuk Gold & Gems!",
            board=accent))
        # Pad Toko Gems di plaza, di luar area farming.
        shop_x = -34 if mid == 1 else 34
        shop_z = 52 if mid == 1 else cz + 48
        ws.add(part(f"GemShopPad{mid}", (10, 1, 10),
                    (shop_x, 0.5, shop_z), (190, 110, 255), "Neon",
                    "Cylinder"))
        ws.children.extend(sign(
            f"GemShopSign{mid}", (shop_x, 4, shop_z + 9),
            "TOKO GEMS\nKetuk tombol Toko di layar",
            board=(140, 70, 220)))

    extra_maps(ws)
    rebuild033(ws)
    rebuild034(ws)  # 0.0.34 rombak Map 1 referensi Pet Simulator
    ornaments035(ws)  # 0.0.35 ornamen tema per map (tugas D)
    props039(ws)  # 0.0.39 ornamen alam + mesin gold World 4
    nature046(ws)  # 0.0.46 pohon/rumput/lantai maksimal per tema
    plaza049(ws)  # 0.0.49 render target plaza Map 1 disetujui pemilik
    overhaul052(ws)  # 0.0.52 total visual overhaul per audit
    overhaul053(ws)  # 0.0.53 gestur/perilaku/VFX lanjutan
    return ws


def gui_label(name, pos, size, text, color=(255, 255, 255),
              bg=(30, 30, 50), bg_transparency=0.25):
    return Item("TextLabel", name, [
        p_udim2("Position", *pos),
        p_udim2("Size", *size),
        p_color("BackgroundColor3", bg),
        p_float("BackgroundTransparency", bg_transparency),
        p_int("BorderSizePixel", 0),
        p_string("Text", text),
        p_color("TextColor3", color),
        p_token("Font", FONT_FREDOKA),
        p_bool("TextScaled", True),
        p_float("TextStrokeTransparency", 0.45),
    ], [ui_corner(18), ui_stroke((255, 255, 255), 3)])


def gui_button(name, pos, size, text, bg):
    darker = tuple(max(0, c - 60) for c in bg)
    return Item("TextButton", name, [
        p_udim2("Position", *pos),
        p_udim2("Size", *size),
        p_color("BackgroundColor3", bg),
        p_float("BackgroundTransparency", 0),
        p_int("BorderSizePixel", 0),
        p_bool("AutoButtonColor", True),
        p_string("Text", text),
        p_color("TextColor3", (255, 255, 255)),
        p_token("Font", FONT_FREDOKA),
        p_bool("TextScaled", True),
        p_float("TextStrokeTransparency", 0.4),
    ], [ui_corner(22), ui_stroke((255, 255, 255), 4),
        ui_gradient(bg, darker)])


def gui_icon(asset_id, size=17):
    return Item("ImageLabel", "Icon", [
        p_udim2("Position", 0, 3, 0, 3),
        p_udim2("Size", 0, size, 0, size),
        p_float("BackgroundTransparency", 1),
        f'<Content name="Image"><url>rbxassetid://{asset_id}</url></Content>',
    ])


def build_hud():
    # 0.0.9: SATU BARIS KECIL di paling atas kanan — mata uang,
    # power, dan versi. Tidak menghalangi layar HP.
    def pill(name, x, width, bg, icon=None):
        item = gui_label(name, (0, x, 0, 0), (0, width, 0, 23),
                         "0", (255, 255, 255), bg, 0.08)
        # Sudut & garis lebih ramping untuk baris kecil.
        item.children = [ui_corner(11), ui_stroke((255, 255, 255), 2)]
        if icon:
            item.children.append(gui_icon(icon, 17))
        return item

    top_bar = Item("Frame", "TopBar", [
        p_vector2("AnchorPoint", 1, 0),
        p_udim2("Position", 1, -6, 0, 2),
        p_udim2("Size", 0, 346, 0, 23),
        p_float("BackgroundTransparency", 1),
        p_int("BorderSizePixel", 0),
    ], [
        pill("GoldLabel", 0, 92, (255, 183, 28), 118738526445098),
        pill("GemsLabel", 96, 80, (41, 182, 246), 70924370762886),
        pill("RebirthsLabel", 180, 66, (124, 77, 255), 82612900072530),
        pill("PowerLabel", 250, 58, (38, 42, 74)),
        pill("VersionLabel", 312, 34, (38, 42, 74)),
    ])
    top_bar.children[4].props = [
        prop if '"Text"' not in prop else p_string("Text", "v0.0.54")
        for prop in top_bar.children[4].props]

    notify = gui_label("NotifyLabel", (0.5, -170, 0, 52), (0, 340, 0, 40),
                       "", bg=(30, 34, 70), bg_transparency=0)  # 0.0.49 popup Rebirth solid
    notify.children = [ui_corner(14), ui_stroke((255, 255, 255), 2)]
    notify.props.append(p_bool("Visible", False))

    # Panel misi mungil satu-dua baris di kiri atas.
    mission = gui_label("MissionLabel", (0, 6, 0, 48), (0, 196, 0, 34),
                        "★ Misi: lawan minion!",
                        (255, 255, 255), (74, 48, 160), 0)  # 0.0.49 solid
    mission.children = [ui_corner(12), ui_stroke((255, 255, 255), 2)]

    # Reveal hatch besar di tengah layar (diisi HudClient).
    reveal_name = gui_label("RevealName", (0.5, -170, 0, 14),
                            (0, 340, 0, 46), "Dragon",
                            (255, 255, 255), (38, 44, 88), 0)  # 0.0.51 solid
    reveal_rarity = gui_label("RevealRarity", (0.5, -130, 0, 64),
                              (0, 260, 0, 36), "Basic",
                              (255, 255, 255), (38, 44, 88), 0)  # 0.0.51 solid
    reveal_power = gui_label("RevealPower", (0.5, -130, 0, 102),
                             (0, 260, 0, 30), "Power +5",
                             (255, 240, 190), (38, 44, 88), 0)  # 0.0.51 solid
    reveal = Item("Frame", "HatchReveal", [
        p_udim2("Position", 0.5, -190, 0.32, -72),
        p_udim2("Size", 0, 380, 0, 144),
        p_color("BackgroundColor3", (38, 42, 74)),
        p_float("BackgroundTransparency", 0),  # 0.0.49 solid
        p_int("BorderSizePixel", 0),
        p_bool("Visible", False),
    ], [ui_corner(26), ui_stroke((255, 215, 80), 5),
        reveal_name, reveal_rarity, reveal_power])

    gui = Item("ScreenGui", "HatchHud", [
        p_bool("IgnoreGuiInset", True),
        p_bool("ResetOnSpawn", False),
        p_int("DisplayOrder", 1),
    ], [top_bar, notify, mission, reveal])
    return gui

def script_item(class_name, name, source_path):
    source = source_path.read_text(encoding="utf-8")
    if not source.strip():
        raise ValueError(f"Source kosong: {source_path}")
    return Item(class_name, name, [p_protected("Source", source)])


def build_place():
    lighting = Item("Lighting", "Lighting", [
        p_color("Ambient", (150, 160, 180)),
        p_color("OutdoorAmbient", (175, 185, 205)),
        p_float("Brightness", 1.32),
        p_float("ClockTime", 13.4),
        p_float("GeographicLatitude", 0),
        p_float("EnvironmentDiffuseScale", 0.6),
        p_float("EnvironmentSpecularScale", 0.6),
        p_bool("GlobalShadows", False),
        p_float("ShadowSoftness", 0.35),
    ], [
        Item("Atmosphere", "Atmosphere", [
            p_float("Density", 0.11),
            p_float("Offset", 0.25),
            p_color("Color", (205, 225, 255)),
            p_color("Decay", (140, 175, 230)),
            p_float("Glare", 0.05),
            p_float("Haze", 0.4),
        ]),
        Item("BloomEffect", "Bloom", [
            p_float("Intensity", 0.22),
            p_float("Size", 24),
            p_float("Threshold", 0.82),
        ]),
        Item("ColorCorrectionEffect", "ColorCorrection", [
            p_float("Brightness", 0.03),
            p_float("Contrast", 0.10),
            p_float("Saturation", 0.34),
        ]),
        Item("SunRaysEffect", "SunRays", [
            p_float("Intensity", 0.07),
            p_float("Spread", 0.8),
        ]),
        Item("Sky", "Sky", [
            p_int("StarCount", 0),
            p_float("SunAngularSize", 16),
            p_float("MoonAngularSize", 8),
        ]),
    ])

    replicated = Item("ReplicatedStorage", "ReplicatedStorage", children=[
        script_item("ModuleScript", "GameConfig", SRC / "GameConfig.lua"),
        Item("RemoteEvent", "HatchEgg"),
        Item("RemoteEvent", "RequestRebirth"),
        Item("RemoteEvent", "Notify"),
        Item("RemoteEvent", "GemShop"),
        Item("RemoteEvent", "SkillTree"),
        Item("RemoteEvent", "OwnerDebug"),
        Item("RemoteEvent", "ClientErrorLog"),
        Item("RemoteEvent", "GoldMachine"),
        Item("RemoteEvent", "DragonEquipToggle"),
        Item("RemoteEvent", "RideGodExclusive"),
        Item("RemoteEvent", "OpenEggHatch"),
        Item("RemoteFunction", "DragonCollection"),
    ])

    server_scripts = Item("ServerScriptService", "ServerScriptService",
                          children=[
                              script_item("Script", "MainServer",
                                          SRC / "MainServer.server.lua"),
                          ])

    starter_gui = Item("StarterGui", "StarterGui", children=[
        build_hud(),
        script_item("LocalScript", "HudClient", SRC / "HudClient.client.lua"),
    ])

    starter_player = Item("StarterPlayer", "StarterPlayer", children=[
        Item("StarterCharacterScripts", "StarterCharacterScripts"),
        Item("StarterPlayerScripts", "StarterPlayerScripts", children=[
            script_item("LocalScript", "AnimClient",
                        SRC / "AnimClient.client.lua"),
        ]),
    ])

    dragon_templates = Item("Folder", "DragonTemplates", children=[
        dragon_template(f"dragon{i}", f"DragonTemplate{i}")
        for i in range(1, 7)
    ] + [
        dragon_template("dragon_secret", "DragonTemplateSecret"),
        dragon_template("dragon_god", "DragonTemplateGod"),
    ] + [
        dragon_template39(mid, rk)
        for mid in range(1, 7) for rk in RARITY_KEYS39
    ])
    minion_templates = Item("Folder", "MinionTemplates", children=[
        minion_template39(mid, rk)
        for mid in range(1, 7) for rk in MINION_RARITIES39
    ])
    server_storage = Item("ServerStorage", "ServerStorage",
                          children=[dragon_templates, minion_templates])
    services = [build_workspace(), lighting, replicated, server_scripts,
                starter_gui, starter_player, server_storage]
    body = "\n".join(service.render(1) for service in services)
    return ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
            'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" '
            'version="4">\n'
            "\t<External>null</External>\n"
            "\t<External>nil</External>\n"
            f"{body}\n</roblox>\n")


def main():
    xml_text = build_place()
    # Validasi XML sebelum menulis hasil akhir.
    root = ET.fromstring(xml_text)
    if root.tag != "roblox":
        raise ValueError("Root XML bukan <roblox>")
    OUTPUT.write_text(xml_text, encoding="utf-8")
    print(f"OK: {OUTPUT} ({OUTPUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
