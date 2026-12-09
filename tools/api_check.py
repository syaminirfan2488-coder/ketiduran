#!/usr/bin/env python3
"""
api_check.py - validates Roblox API usage against the public API dump.

Checks
  * Enum.Type.Item exists
  * Instance.new("Class") is a creatable class, game:GetService("X") is a service
  * properties written through prop tables (Builder.Part{...}, Kit.Frame{...},
    Kit.make("Class", {...}), Effects part{...}) exist on the class
  * for locals created with Instance.new / GetService / Kit.make: `x.Prop = v`,
    `x:Method(...)` and `x.Event:Connect` refer to real members

The dump is not shipped with the project. Download it once:
  curl -L -o Full-API-Dump.json https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/Full-API-Dump.json
Usage:  python3 tools/api_check.py path/to/Full-API-Dump.json
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from luau_check import lex, collect_files, ROOT, LuauSyntaxError  # noqa: E402

# Prop-table helpers in this project -> class they construct
PROP_HELPERS = {
    ("Builder", "Part"): "Part", ("Builder", "Deco"): "Part", ("Builder", "Wedge"): "WedgePart",
    ("Kit", "Frame"): "Frame", ("Kit", "Label"): "TextLabel", ("Kit", "Scroll"): "ScrollingFrame",
    ("Effects", "Part"): "Part", (None, "part"): "Part", (None, "piece"): "Part",
}


def load_api(path):
    data = json.load(open(path, encoding="utf-8"))
    classes = {}
    for cls in data["Classes"]:
        members = {}
        for m in cls.get("Members", []):
            members[m["Name"]] = m["MemberType"]
        classes[cls["Name"]] = {
            "super": cls.get("Superclass"),
            "members": members,
            "tags": {t for t in (cls.get("Tags") or []) if isinstance(t, str)},
        }
    enums = {e["Name"]: {i["Name"] for i in e["Items"]} for e in data["Enums"]}
    return classes, enums


def member_of(classes, cls, name):
    while cls and cls in classes:
        if name in classes[cls]["members"]:
            return classes[cls]["members"][name]
        cls = classes[cls]["super"]
    return None


def table_keys(tokens, start):
    """Top-level `name =` keys of the table constructor starting at tokens[start] == '{'."""
    keys = []
    depth = 0
    i = start
    while i < len(tokens):
        tok = tokens[i]
        if tok.kind == "op" and tok.value in ("{", "(", "["):
            depth += 1
        elif tok.kind == "op" and tok.value in ("}", ")", "]"):
            depth -= 1
            if depth == 0:
                break
        elif depth == 1 and tok.kind == "name" and i + 1 < len(tokens) and tokens[i + 1].kind == "op" and tokens[i + 1].value == "=" \
                and tokens[i - 1].kind == "op" and tokens[i - 1].value in ("{", ",", ";"):
            keys.append((tok.value, tok.line))
        i += 1
    return keys


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    classes, enums = load_api(sys.argv[1])
    errors = []
    for rel in collect_files():
        src = open(os.path.join(ROOT, rel), encoding="utf-8").read()
        try:
            tokens = lex(src)
        except LuauSyntaxError as e:
            errors.append(f"{rel}: {e}")
            continue
        types = {}  # local name -> class
        n = len(tokens)

        def tv(k):
            return tokens[k].value if 0 <= k < n else None

        for i, tok in enumerate(tokens):
            # Enum.X.Y
            if tok.kind == "name" and tok.value == "Enum" and tv(i + 1) == "." and tv(i + 3) == ".":
                enum_name, item = tv(i + 2), tv(i + 4)
                if enum_name not in enums:
                    errors.append(f"{rel}:{tok.line}: unknown enum Enum.{enum_name}")
                elif item not in enums[enum_name] and item not in ("GetEnumItems", "FromName", "FromValue"):
                    errors.append(f"{rel}:{tok.line}: unknown enum item Enum.{enum_name}.{item}")
            # Instance.new("Class")
            if tok.value == "Instance" and tv(i + 1) == "." and tv(i + 2) == "new" and tv(i + 3) == "(" and tokens[i + 4].kind == "string":
                cls = tokens[i + 4].value
                if cls not in classes:
                    errors.append(f"{rel}:{tok.line}: unknown class '{cls}'")
                elif "NotCreatable" in classes[cls]["tags"]:
                    errors.append(f"{rel}:{tok.line}: class '{cls}' is not creatable")
                # local x = Instance.new("Class")
                if tv(i - 1) == "=" and tokens[i - 2].kind == "name":
                    types[tokens[i - 2].value] = cls
            # GetService
            if tok.value == "GetService" and tv(i - 1) == ":" and tv(i + 1) == "(" and tokens[i + 2].kind == "string":
                svc = tokens[i + 2].value
                if svc not in classes or "Service" not in classes[svc]["tags"]:
                    errors.append(f"{rel}:{tok.line}: unknown service '{svc}'")
                if tv(i - 2) == "game" and tv(i - 3) == "=" and tokens[i - 4].kind == "name":
                    types[tokens[i - 4].value] = svc
            # Kit.make("Class", {props})
            if tok.value == "make" and tv(i - 1) == "." and tv(i - 2) in ("Kit", "make") or (tok.value == "make" and tv(i - 1) in ("=", "(", ",", "return") and tv(i + 1) == "("):
                if tv(i + 1) == "(" and i + 2 < n and tokens[i + 2].kind == "string":
                    cls = tokens[i + 2].value
                    if cls not in classes:
                        errors.append(f"{rel}:{tok.line}: unknown class '{cls}' in make()")
                    else:
                        if tv(i - 3) == "=" and tokens[i - 4].kind == "name" and tv(i - 1) == ".":
                            types[tokens[i - 4].value] = cls
                        if tv(i + 3) == "," and tv(i + 4) == "{":
                            for key, line in table_keys(tokens, i + 4):
                                if key == "Parent":
                                    continue
                                if member_of(classes, cls, key) is None:
                                    errors.append(f"{rel}:{line}: {cls} has no member '{key}'")
            # Prop-table helpers: Builder.Part({..}), Kit.Frame({..}), Kit.Button("x", {..}), part({..})
            if tok.kind == "name" and tv(i + 1) == "(":
                owner = tv(i - 2) if tv(i - 1) == "." else None
                cls = PROP_HELPERS.get((owner, tok.value))
                if cls is None and tv(i - 1) != "." and tv(i - 1) != ":":
                    cls = PROP_HELPERS.get((None, tok.value))
                table_start = None
                if cls and tv(i + 2) == "{":
                    table_start = i + 2
                if owner == "Kit" and tok.value == "Button":
                    cls = "TextButton"
                    # Kit.Button(text, {props}, fn)
                    j = i + 2
                    depth = 0
                    while j < n:
                        if tokens[j].kind == "op" and tokens[j].value in ("(", "{", "["):
                            depth += 1
                        elif tokens[j].kind == "op" and tokens[j].value in (")", "}", "]"):
                            if depth == 0:
                                break
                            depth -= 1
                        elif depth == 0 and tokens[j].value == "," and tokens[j].kind == "op":
                            if tv(j + 1) == "{":
                                table_start = j + 1
                            break
                        j += 1
                if cls and table_start is not None:
                    for key, line in table_keys(tokens, table_start):
                        if key == "Parent":
                            continue
                        if member_of(classes, cls, key) is None:
                            errors.append(f"{rel}:{line}: {cls} has no member '{key}' (prop table)")
        # member access on typed locals (second pass, types known)
        for i, tok in enumerate(tokens):
            if tok.kind != "name" or tok.value not in types:
                continue
            if tv(i - 1) in (".", ":"):
                continue  # it's a field of something else
            cls = types[tok.value]
            if tv(i + 1) in (".", ":") and i + 2 < n and tokens[i + 2].kind == "name":
                member = tokens[i + 2].value
                kind = member_of(classes, cls, member)
                if kind is None:
                    # child lookups like folder.Child are legal for Instances; only flag on obvious API use
                    if tv(i + 1) == ":" or tv(i + 3) == "=" and tv(i + 4) != "=":
                        errors.append(f"{rel}:{tokens[i + 2].line}: {cls} '{tok.value}' has no member '{member}'")
    for e in sorted(set(errors)):
        print("ERROR  " + e)
    print(f"\nAPI check: {len(set(errors))} error(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
