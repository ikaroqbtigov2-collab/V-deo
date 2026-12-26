#!/usr/bin/env python3
"""Push the game/ folder into the open Rustudio place over MCP (edit mode only).

Mapping (Rojo-like):
  game/<Service>/<Folder...>/<Name>.server.luau -> Script
  game/<Service>/<Folder...>/<Name>.client.luau -> LocalScript
  game/<Service>/<Folder...>/<Name>.luau        -> ModuleScript
  directories                                   -> Folder (services are found, never created)

Usage: push.py [path-filter ...]     e.g. push.py Rules MatchService
Needs RS_CLIENT pointing at the guarded MCP client (rs.py). Never starts Play.
"""
import json, os, subprocess, sys, tempfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game")
CLIENT = os.environ.get("RS_CLIENT", "rs.py")


def call(tool, args):
    text = json.dumps(args)
    if len(text) < 100_000:
        r = subprocess.run([sys.executable, CLIENT, tool, text], capture_output=True, text=True)
    else:  # too long for a command line: the client reads "@file"
        with tempfile.NamedTemporaryFile("w", suffix=".json") as f:
            f.write(text)
            f.flush()
            r = subprocess.run([sys.executable, CLIENT, tool, "@" + f.name], capture_output=True, text=True)
    return r.returncode, (r.stdout + r.stderr).strip()


def lua_str(s):
    return json.dumps(s)  # JSON string literals are valid Luau strings for our ASCII-safe names


def classify(fname):
    if fname.endswith(".server.luau"):
        return fname[: -len(".server.luau")], "Script"
    if fname.endswith(".client.luau"):
        return fname[: -len(".client.luau")], "LocalScript"
    if fname.endswith(".luau"):
        return fname[: -len(".luau")], "ModuleScript"
    return None, None


def ensure(service, folders, name, cls):
    code = f"""
local parent = game:GetService({lua_str(service)})
for _, seg in {{{", ".join(lua_str(f) for f in folders)}}} do
	local c = parent:FindFirstChild(seg)
	if c == nil then
		c = Instance.new("Folder")
		c.Name = seg
		c.Parent = parent
	end
	parent = c
end
local inst = parent:FindFirstChild({lua_str(name)})
if inst and inst.ClassName ~= {lua_str(cls)} then
	inst:Destroy()
	inst = nil
end
if inst == nil then
	inst = Instance.new({lua_str(cls)})
	inst.Name = {lua_str(name)}
	inst.Parent = parent
end
return inst:GetFullName()
"""
    rc, out = call("run_luau", {"code": code, "target": "edit"})
    if rc != 0:
        raise RuntimeError(out)
    return json.loads(out)["returned"][0]


def main():
    filters = sys.argv[1:]
    pushed = 0
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames.sort()
        rel = os.path.relpath(dirpath, ROOT)
        parts = [] if rel == "." else rel.split(os.sep)
        if not parts:
            continue
        service, folders = parts[0], parts[1:]
        if not filenames and not dirnames and folders and not filters:
            # empty folder (e.g. ServerStorage/Assets): create it as a Folder
            ensure(service, folders[:-1], folders[-1], "Folder")
            print(f"{'Folder':12} {service}.{'.'.join(folders)}")
        for fname in sorted(filenames):
            name, cls = classify(fname)
            if cls is None:
                continue
            full = os.path.join(dirpath, fname)
            if filters and not any(f in full for f in filters):
                continue
            path = ensure(service, folders, name, cls)
            source = open(full, encoding="utf-8").read()
            rc, out = call("set_source", {"path": path, "source": source})
            status = "ok" if rc == 0 else f"FAIL {out[:200]}"
            print(f"{cls:12} {path:70} {status}")
            pushed += 1
    print(f"pushed {pushed} script(s)")


if __name__ == "__main__":
    main()
