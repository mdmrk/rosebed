#!/usr/bin/env python3
"""Reads the errors of a failed round and prints the names that do exist where one was made up.

  port-hints.py <ERRORS    Java: members of the game's classes (javap); Zig: those of the class file

Its output goes only to the local model and port/logs, never to the repo.
"""
import difflib
import os
import re
import subprocess
import sys

BIN = "../build-artifacts/minecraft/bin"
SRC = f"{BIN}/net/minecraft/src"
text = sys.stdin.read()
zig_files = {f[:-4]: os.path.join(d, f) for d, _, fs in os.walk("src/mc") for f in fs if f.endswith(".zig")}
wanted = {}  # (language, type) -> names looked for


def java_members(cls):
    found = {}
    while cls and os.path.exists(f"{SRC}/{cls}.class"):
        out = subprocess.run(["javap", "-p", "-cp", BIN, f"net.minecraft.src.{cls}"], capture_output=True, text=True).stdout
        out = out.replace("net.minecraft.src.", "").replace("java.lang.", "").replace("java.util.", "")
        for line in out.splitlines()[2:]:
            if m := re.search(r"(\w+)(?:\(.*\))?(?: throws .*)?;$", line):
                found.setdefault(line.strip(), m[1])
        up = re.search(r"\bclass \S+ extends (\w+)", out)
        cls = up and up[1]
    return found


def zig_members(name):
    """name: as the compiler prints it, `block.Blocks.id`."""
    outer, cls = ([""] + name.split("."))[-2:]
    path = zig_files.get(cls) or zig_files.get(outer) or f"/usr/lib/zig/std/{cls}.zig"
    if not os.path.exists(path):
        return {}
    source, pad = open(path, encoding="utf-8").read(), ""
    # A type inside the file, or a file that holds one enum.
    if inner := re.search(rf"^pub const {cls} = (?:struct|enum)\b.*?^\}};", source, re.M | re.S):
        source, pad = inner[0], "    "
    elif cls not in zig_files and path in zig_files.values():
        return {}
    found = {}
    for m in re.finditer(rf"^{pad}(?:pub (?:inline )?fn (\w+)\([^{{;]*|pub (?:const|var) (\w+)\b[^{{;]*|(\w+): [^=,\n]+|(\w+)(?=,$| = \d+,$))", source, re.M):
        found[" ".join(m[0].split()).removeprefix("pub ").removesuffix(" =")] = m[1] or m[2] or m[3] or m[4]
    return found


def zig_base(name, member):
    """Where up the chain of `base` fields member is declared: `.base.base`, and in which class."""
    cls, steps = name.split(".")[-1], ""
    while cls in zig_files and (up := re.search(r"^base: (\w+)", open(zig_files[cls], encoding="utf-8").read(), re.M)):
        cls, steps = up[1], steps + ".base"
        if member in zig_members(cls).values():
            return steps, cls
    return None


def show(title, name, members, most=8):
    near = sorted(members, key=lambda line: -difflib.SequenceMatcher(None, name.lower(), members[line].lower()).ratio())
    print(f"{title}. The closest that exist:")
    print("\n".join(f"  {line[:180]}" for line in near[:most]))


for m in re.finditer(r"symbol: +(variable|method|class) (\w+).*\n\s*location: (?:variable \w+ of type|class|package) ([\w.]+)", text):
    wanted.setdefault((m[1], "" if m[1] == "class" else m[3].split(".")[-1]), []).append(m[2])
for m in re.finditer(r"error: (?:no field(?: or member function)? named '(\w+)' in (?:struct |enum )?'([^']+)'"
                     r"|(?:root source file )?(?:struct|enum) '([^']+)' has no member named '(\w+)')", text):
    wanted.setdefault(("zig", m[2] or m[3]), []).append(m[1] or m[4])

for m in re.finditer(r"error: (\w+) has (?:private|protected) access in (\w+)", text):
    wanted.setdefault(("method", m[2]), []).append(m[1])

left = 10
for (language, cls), names in wanted.items():
    for name in dict.fromkeys(names):
        if left == 0:
            break
        if language == "zig":
            members = zig_members(cls)
        elif cls:
            own = re.search(rf"\bclass {cls} extends ([\w.]+)", "".join(
                open(f, encoding="utf-8").read() for f in set(re.findall(r"^(/\S+\.java):\d+: error", text, re.M)) if os.path.exists(f)))
            members = java_members(own[1].split(".")[-1] if own else cls)
            members = {line: n for line, n in members.items() if ("(" in line) == (language == "method")}
        else:
            members = {f[:-6]: f[:-6] for f in os.listdir(SRC) if f.endswith(".class") and "$" not in f}
        if language == "zig" and (up := zig_base(cls, name)):
            print(f"- `{name}` is declared in {up[1]}: from a {cls.split('.')[-1]}, write `{up[0]}.{name}`")
            left -= 1
            continue
        if members and name not in members.values():
            left -= 1
            show(f"- {cls or 'net.minecraft.src'} has no `{name}` you can use", name, members, 14 if language == "variable" else 8)

# An exception of the real game: what its code does there. The innermost frames say the most.
frames = re.findall(r"^\s+at net\.minecraft\.src\.[\w.$]+\.[\w<>$]+\((\w+)\.java:(\d+)\)", text, re.M)
for cls, line in list(dict.fromkeys(frames))[:3]:
    path = f"../build-artifacts/minecraft/src/net/minecraft/src/{cls}.java"
    if os.path.exists(path):
        source, at = open(path, encoding="utf-8").read().split("\n"), int(line) - 1
        print(f"- the game's {cls}.java, line {line}:")
        print("\n".join(("> " if i == at else "  ") + source[i] for i in range(max(0, at - 4), min(len(source), at + 3))))
