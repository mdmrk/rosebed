#!/usr/bin/env python3
"""Registers new subclasses in the `Kind` of their root class: register-kind.py FILE.zig...

oop.virtual reaches an override only when the root's `Kind` has a tag for the class and `init` sets
it. The root belongs to another unit, so the local model cannot add the tag: it is added here.
Prints what the model has to fix. Blocks are registered by port-local.sh (Blocks.zig sets their kind).
"""
import os
import re
import sys

files = {f[:-4]: os.path.join(d, f) for d, _, fs in os.walk("src/mc") for f in fs if f.endswith(".zig")}


def read(path):
    return open(path, encoding="utf-8").read()


def parent(source):
    m = re.search(r"^pub const Base = (\w+);", source, re.M)
    return m and m[1]


# class -> (kind, super, number of methods), from the Java
java = {f[0]: (f[3], f[4], int(f[6])) for f in (l.rstrip("\n").split("\t") for l in open("port/classes.tsv", encoding="utf-8"))
        if len(f) > 6 and f[6].isdigit()}
KIND = """pub const Kind = enum {{
    plain,

    pub fn Type(comptime k: Kind) type {{
        return switch (k) {{
            .plain => {name},
        }};
    }}
}};"""

for path in sys.argv[1:]:
    if not path.startswith("src/mc/") or not os.path.exists(path):
        continue
    name, source = os.path.basename(path)[:-4], read(path)
    what, above, methods = java.get(name, ("", "-", 0))
    if what != "class":
        continue
    if above in java and java[above][0] == "class" and not parent(source):
        print(f"{path}: error: {name} extends {above}: declare `pub const Base = {above};` and the field `base: {above}`")
        continue
    # Without other methods than <init> there is nothing to override.
    if above not in java and methods > 1 and any(up == name for _, up, _ in java.values()) and "pub fn Type(" not in source:
        print(f"{path}: error: {name} has subclasses, so oop.virtual needs a field `kind: Kind = .plain` and exactly this "
              f"(their tags are added later):\n{KIND.format(name=name)}")
        continue
    root = parent(source)
    seen = {name}
    while root in files and root not in seen and parent(read(files[root])):
        seen.add(root)
        root = parent(read(files[root]))
    if root not in files or root in ("Block", name):
        continue
    text = read(files[root])
    enum = re.search(r"^pub const Kind = enum \{\n(.*?)^\};", text, re.M | re.S)
    if not enum or "pub fn Type(" not in enum[1]:
        continue
    if re.search(r"^pub fn init\([^{]*\bkind: ", source, re.M | re.S):
        continue  # abstract: its subclasses say which kind they are
    own = re.search(rf"^ +\.(\w+) => (?:@import\(\"(?:[^\"]*/)?{name}\.zig\"\)|{name}\b)", enum[1], re.M)
    # Set after the parent's `init`, or passed to it.
    said = [a or b for a, b in re.findall(r"\bkind = \.(\w+)|\binit\((?:[^()]*, )?\.(\w+)[,)]", source)]
    tag = own[1] if own else re.sub(r"(?<=[a-z0-9])(?=[A-Z])", "_", name).lower()
    if not own and said and not re.search(rf"^    {said[-1]},", enum[1], re.M):
        tag = said[-1]
    if tag not in said:
        steps, up = "", name
        while up != root:
            steps, up = steps + ".base", parent(read(files[up]) if up != name else source)
        print(f"{path}: error: `init` must set `self{steps}.kind = .{tag};` after its parent's `init`, or the game never "
              f"reaches the overrides of {name} (the tag .{tag} is added to {root}.Kind for you)")
    if own:
        continue
    body = enum[1]
    at = re.search(r"\n\n    pub fn Type\(", body)
    if not at or "\n        };" not in body:
        continue
    where = os.path.relpath(path, os.path.dirname(files[root]))
    body = body[:at.start()] + f"\n    {tag}," + body[at.start():]
    end = body.rindex("\n        };")
    body = body[:end] + f'\n            .{tag} => @import("{where}"),' + body[end:]
    with open(files[root], "w", encoding="utf-8") as f:
        f.write(text[:enum.start(1)] + body + text[enum.end(1):])
