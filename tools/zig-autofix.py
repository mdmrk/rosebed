#!/usr/bin/env python3
"""Fixes the mechanical errors `zig ast-check` finds in the files a local model wrote, and prints the rest.

Unused parameters become `_`, a `var` that never changes becomes `const`, pointless discards go.
Used by tools/port-local.sh, so the model does not spend a round on each of them.
"""
import re
import subprocess
import sys

ERROR = re.compile(r"^(?:.*?):(\d+):(\d+): error: (.*)$")


def check(path):
    return subprocess.run(["zig", "ast-check", path], capture_output=True, text=True).stderr


def fix(path, out):
    lines = open(path, encoding="utf-8").read().split("\n")
    drop, changed = set(), False
    # Right to left, so that columns stay valid.
    found = sorted({(int(m[1]) - 1, int(m[2]) - 1, m[3]) for m in map(ERROR.match, out.splitlines()) if m}, reverse=True)
    for row, col, msg in found:
        raw = lines[row].encode()
        before, after = raw[:col].decode(), raw[col:].decode()
        if msg == "unused function parameter":
            new = before + re.sub(r"^(@\"[^\"]*\"|\w+)", "_", after)
        elif msg == "local variable is never mutated" and re.search(r"\bvar\s+$", before):
            new = re.sub(r"\bvar(\s+)$", r"const\1", before) + after
        elif msg.startswith("pointless discard of") and re.fullmatch(r"\s*_ = \w+;\s*(//.*)?", lines[row]):
            drop.add(row)
            changed = True
            continue
        else:
            continue
        changed |= new != lines[row]
        lines[row] = new
    if changed:
        with open(path, "w", encoding="utf-8") as f:
            f.write("\n".join(l for i, l in enumerate(lines) if i not in drop))
    return changed


for path in sys.argv[1:]:
    out = check(path)
    for _ in range(8):
        if not out or not fix(path, out):
            break
        out = check(path)
    if out:
        print("\n".join(out.splitlines()[:24]))
