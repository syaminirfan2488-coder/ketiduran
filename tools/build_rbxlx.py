#!/usr/bin/env python3
"""
build_rbxlx.py - builds a Roblox Studio place file (.rbxlx) from
default.project.json without needing Rojo installed.

Follows Rojo's file conventions:
  folder/                -> Folder
  folder/init.luau       -> folder becomes a ModuleScript
  folder/init.server.luau-> folder becomes a Script
  folder/init.client.luau-> folder becomes a LocalScript
  name.luau / .lua       -> ModuleScript
  name.server.luau       -> Script
  name.client.luau       -> LocalScript

Usage:  python3 tools/build_rbxlx.py [output.rbxlx]
Then in Roblox Studio: File > Open from File... and pick the .rbxlx.
"""

import json
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Property types for the $properties used in default.project.json
PROP_TYPES = {
    "EnableMouseLockOption": "bool", "CharacterUseJumpPower": "bool", "StreamingEnabled": "bool",
    "GlobalShadows": "bool", "CharacterAutoLoads": "bool", "RespectFilteringEnabled": "bool",
    "CharacterWalkSpeed": "float", "CharacterJumpPower": "float", "Gravity": "float",
    "FallenPartsDestroyHeight": "float", "Brightness": "float",
    "StreamingTargetRadius": "int", "StreamingMinRadius": "int",
}
ENUMS = {"Technology": {"Legacy": 0, "Voxel": 1, "Compatibility": 2, "ShadowMap": 3, "Future": 4, "Unified": 5}}

_ref = 0


def next_ref():
    global _ref
    _ref += 1
    return f"RBX{_ref:08X}"


def prop_xml(name, value):
    if name == "ClockTime":  # serialized as TimeOfDay
        h = int(value)
        m = int(round((value - h) * 60))
        return f'<string name="TimeOfDay">{h:02d}:{m:02d}:00</string>'
    if name in ENUMS:
        return f'<token name="{name}">{ENUMS[name][value]}</token>'
    kind = PROP_TYPES.get(name)
    if kind == "bool":
        return f'<bool name="{name}">{"true" if value else "false"}</bool>'
    if kind == "float":
        return f'<float name="{name}">{value}</float>'
    if kind == "int":
        return f'<int name="{name}">{int(value)}</int>'
    if isinstance(value, str):
        return f'<string name="{name}">{escape(value)}</string>'
    raise ValueError(f"Unknown property type for {name}")


def item(cls, name, props=(), source=None, children=()):
    parts = [f'<Item class="{cls}" referent="{next_ref()}"><Properties>',
             f'<string name="Name">{escape(name)}</string>']
    parts += list(props)
    if source is not None:
        # CDATA cannot contain "]]>", split it if it ever appears
        safe = source.replace("]]>", "]]]]><![CDATA[>")
        parts.append(f'<ProtectedString name="Source"><![CDATA[{safe}]]></ProtectedString>')
    parts.append("</Properties>")
    parts += list(children)
    parts.append("</Item>")
    return "".join(parts)


def script_class(filename):
    if filename.endswith((".server.luau", ".server.lua")):
        return "Script", filename.rsplit(".", 2)[0]
    if filename.endswith((".client.luau", ".client.lua")):
        return "LocalScript", filename.rsplit(".", 2)[0]
    if filename.endswith((".luau", ".lua")):
        return "ModuleScript", filename.rsplit(".", 1)[0]
    return None, None


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def build_path(path, name):
    """Returns the XML for a file or directory on disk."""
    if os.path.isfile(path):
        cls, base = script_class(os.path.basename(path))
        if not cls:
            return None
        return item(cls, name or base, source=read(path))
    entries = sorted(os.listdir(path))
    init = None
    for candidate, cls in (("init.server.luau", "Script"), ("init.client.luau", "LocalScript"),
                           ("init.luau", "ModuleScript"), ("init.server.lua", "Script"),
                           ("init.client.lua", "LocalScript"), ("init.lua", "ModuleScript")):
        if candidate in entries:
            init = (candidate, cls)
            break
    children = []
    for entry in entries:
        if init and entry == init[0]:
            continue
        child = build_path(os.path.join(path, entry), None if os.path.isfile(os.path.join(path, entry)) else entry)
        if child:
            children.append(child)
    if init:
        return item(init[1], name, source=read(os.path.join(path, init[0])), children=children)
    return item("Folder", name, children=children)


def build_node(name, node):
    """Returns XML for a project-tree node (a service or a child)."""
    if "$path" in node and "$className" not in node:
        return build_path(os.path.join(ROOT, node["$path"]), name)
    cls = node.get("$className", "Folder")
    props = [prop_xml(k, v) for k, v in node.get("$properties", {}).items()]
    children = []
    if "$path" in node:  # service whose children come from a folder
        folder = os.path.join(ROOT, node["$path"])
        for entry in sorted(os.listdir(folder)):
            full = os.path.join(folder, entry)
            child = build_path(full, None if os.path.isfile(full) else entry)
            if child:
                children.append(child)
    for key, child in node.items():
        if not key.startswith("$"):
            children.append(build_node(key, child))
    return item(cls, name, props=props, children=children)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "ProjectEclipse.rbxlx")
    project = json.loads(read(os.path.join(ROOT, "default.project.json")))
    services = [build_node(k, v) for k, v in project["tree"].items() if not k.startswith("$")]
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
           'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
           + "".join(services) + "</roblox>")
    with open(out, "w", encoding="utf-8") as f:
        f.write(xml)
    print(f"Wrote {out} ({len(xml):,} bytes)")


if __name__ == "__main__":
    main()
