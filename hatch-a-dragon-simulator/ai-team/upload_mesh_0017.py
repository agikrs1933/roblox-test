"""Upload GLB 0.0.17 sebagai Mesh via custom.roblox-assets + poll.
Resumable: hasil disimpan ai-team/mesh_ids_0017.json, yang sudah ada
di-skip. Kunci tidak pernah dicetak (surrogate Secure Vault)."""
import json, pathlib, sys, time, urllib.error, urllib.request, uuid
sys.path.insert(0, "/opt/muse/skills/custom-connector-setup/bin")
from dynamic_credentials import add_surrogate_to_request, read_json_response

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "ai-team" / "mesh_ids_0017.json"

ASSETS = {}
for name in ["eggstand_pink", "eggstand_gold", "tree", "pine",
             "lavarock", "coral", "cloud", "gate", "house",
             "minion", "minion_elite"]:
    ASSETS[name] = ROOT / "blender-props" / "optimized" / f"{name}_decimated.glb"
for name in ["crystal_ice", "galaxy_crystal"]:
    ASSETS[name] = ROOT / "blender-props" / "optimized" / f"{name}.glb"
for i in range(1, 7):
    ASSETS[f"dragon{i}"] = ROOT / "blender-dragons" / "v0017" / f"dragon{i}.glb"

# Operasi yang sudah dimulai lewat helper upload_asset.py (uji minion).
PENDING = {"minion": "d1907c6e-9e78-49ca-8def-f0664450cf8f"}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a):
        raise RuntimeError("redirect refused")


def call(req):
    add_surrogate_to_request(req, "custom.roblox-assets",
                             allowed_hosts=["apis.roblox.com"])
    try:
        with urllib.request.build_opener(NoRedirect()).open(
                req, timeout=120) as r:
            return r.status, read_json_response(r)
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read().decode(errors="replace")[:500]}


def poll(op_id, name):
    for _ in range(45):
        time.sleep(4)
        req = urllib.request.Request(
            f"https://apis.roblox.com/assets/v1/operations/{op_id}")
        status, result = call(req)
        if result.get("done"):
            resp = result.get("response") or {}
            asset_id = resp.get("assetId")
            state = (resp.get("moderationResult") or {}).get(
                "moderationState")
            print(name, "DONE", asset_id, state, flush=True)
            return str(asset_id) if asset_id else None
        if result.get("error"):
            print(name, "ERROR", json.dumps(result)[:300], flush=True)
            return None
    print(name, "TIMEOUT poll", flush=True)
    return None


def upload(name, path):
    boundary = uuid.uuid4().hex
    request = {"assetType": "Mesh",
               "displayName": f"Hatch A Dragon {name} 0.0.17",
               "description": "Hatch A Dragon Simulator 0.0.17 mesh",
               "creationContext": {"creator": {"userId": "2843132228"}}}
    body = (f"--{boundary}\r\nContent-Disposition: form-data; "
            f'name="request"\r\nContent-Type: application/json\r\n\r\n'
            f"{json.dumps(request)}\r\n").encode()
    body += (f"--{boundary}\r\nContent-Disposition: form-data; "
             f'name="fileContent"; filename="{path.name}"\r\n'
             f"Content-Type: model/gltf-binary\r\n\r\n").encode() \
        + path.read_bytes() + b"\r\n"
    body += f"--{boundary}--\r\n".encode()
    req = urllib.request.Request(
        "https://apis.roblox.com/assets/v1/assets", data=body,
        headers={"Content-Type":
                 f"multipart/form-data; boundary={boundary}"})
    status, result = call(req)
    print(name, "upload", status, flush=True)
    op = result.get("path") or result.get("operationId") or ""
    if not op:
        print(name, "NO-OP", json.dumps(result)[:300], flush=True)
        return None
    return poll(op.split("/")[-1], name)


done = json.loads(OUT.read_text()) if OUT.exists() else {}
for name, path in ASSETS.items():
    if done.get(name):
        print(name, "skip", done[name], flush=True)
        continue
    if name in PENDING:
        asset_id = poll(PENDING[name], name)
        if not asset_id:
            asset_id = upload(name, path)
    else:
        asset_id = upload(name, path)
    if asset_id:
        done[name] = asset_id
        OUT.write_text(json.dumps(done, indent=2))
print("RESULT", json.dumps(done))
