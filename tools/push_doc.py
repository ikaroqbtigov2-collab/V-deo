#!/usr/bin/env python3
"""Copy docs/JOGO.md into the open place as ServerStorage.GAME_DOC, so the notes survive with the place file.
Needs RS_CLIENT like push.py. Edit mode only."""
import os
import push

DOC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "JOGO.md")
text = open(DOC, encoding="utf-8").read()
assert "]==]" not in text
path = push.ensure("ServerStorage", [], "GAME_DOC", "ModuleScript")
rc, out = push.call("set_source", {"path": path, "source": "-- Copy of docs/JOGO.md (tools/push_doc.py). Do not edit here.\nreturn [==[\n" + text + "]==]\n"})
print("ok" if rc == 0 else f"FAIL {out[:200]}")
