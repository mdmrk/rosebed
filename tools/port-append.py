#!/usr/bin/env python3
"""Adds the missing functions a local model sent to the stub of a class that another unit ports.

  port-append.py TARGET BODY    TARGET: src/mc/<folder>/<Class>.zig; BODY: a file with the functions

Prints what is wrong with BODY and changes nothing, or writes TARGET as committed plus the functions
it does not declare yet, each with a panic as its body. The imports they need are added here: the
types their signatures name, from the files that exist in src/mc.
"""
import os
import re
import subprocess
import sys

target, body = sys.argv[1:]
base = subprocess.run(["git", "show", f"HEAD:{target}"], capture_output=True, text=True, check=True).stdout
text = open(body, encoding="utf-8").read()
done = subprocess.run(["zig", "fmt", "--stdin"], input=text, capture_output=True, text=True)
if done.returncode == 0:
    text = done.stdout

IMPORT = re.compile(r"(?:pub )?const (\w+) = @import\(\"([^\"]+)\"\)(?:\.\w+)*;$")
FUNCTION = re.compile(r"((?:pub )?(?:inline )?fn (\w+)\(.*\{)(?:\n\s*_ = \w+;)*\n\s*(@panic\(\"TODO\(port[^\"]*\"\);)\n\}", re.S)

imports, functions, wrong = {}, [], []
items, open_item = [], []
for line in text.split("\n"):
    if line.strip() and not line.strip().startswith("//"):
        open_item.append(line)
        # A top-level declaration ends in column 0: `...;`, `field,` or the closing brace.
        if re.match(r"\S.*[;,}]$|\}", line):
            items.append("\n".join(open_item))
            open_item = []
for code in items + ["\n".join(open_item)]:
    if not code:
        continue
    if m := IMPORT.fullmatch(code):
        imports[m[1]] = code.removeprefix("pub ")
    elif (m := FUNCTION.fullmatch(code)) and "@panic" not in m[1]:
        head = m[1] if m[1].startswith("pub ") else "pub " + m[1]
        # The body uses no parameter: only those the signature itself needs keep their name.
        for name in re.findall(r"[(,]\s*(?:comptime )?(\w+): ", head):
            if len(re.findall(rf"\b{name}\b", head)) == 1:
                head = re.sub(rf"\b{name}: ", "_: ", head)
        functions.append((m[2], f"{head}\n    {m[3]}\n}}"))
    else:
        wrong.append(code.split("\n")[0])
if wrong or not functions:
    print(f"{target}: APPEND takes only functions, each with the body `@panic(\"TODO(port: <unit>)\")` (never an "
          "empty or invented one), no fields; its imports are added for you")
    print("\n".join(f"  not accepted: {line[:120]}" for line in wrong[:5]))
    sys.exit()


def declared(name):
    return re.search(rf"^(?:pub )?(?:const|var|(?:inline )?fn) {name}\b", base + added, re.M)


added = ""
for name, code in functions:
    if not declared(name):
        added += f"\n{code}\n"

files = {f[:-4]: os.path.join(d, f) for d, _, fs in os.walk("src/mc") for f in fs if f.endswith(".zig")}
lines = []
for name in sorted(set(re.findall(r"(?<![\w.\"])[A-Z]\w*", re.sub(r'"[^"]*"', "", added)))):
    if declared(name):
        continue
    if name in files:
        path = os.path.relpath(files[name], os.path.dirname(target))
        source = open(files[name], encoding="utf-8").read()
        inner = f".{name}" if not re.search(r"@This\(\)", source) and re.search(rf"^pub const {name}\b", source, re.M) else ""
        lines.append(f'const {name} = @import("{path}"){inner};')
    elif len(name) > 1:
        print(f"{target}: the type {name} has no file yet: send its stub whole with === FILE: src/mc/<folder>/{name}.zig")
for name in ("std", "java"):
    if re.search(rf"\b{name}\.", added) and not declared(name):
        lines.append(f'const {name} = @import("{name}");')

source = base.rstrip("\n").split("\n")
at = max((i + 1 for i, line in enumerate(source) if IMPORT.fullmatch(line)), default=0)
source[at:at] = lines
with open(target, "w", encoding="utf-8") as f:
    f.write("\n".join(source) + "\n" + added)
