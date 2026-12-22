#!/usr/bin/env python3
"""Fixes the mechanical Zig errors in the files a local model wrote.

  zig-autofix.py FILE...             what `zig ast-check` finds; prints the errors that are left
  zig-autofix.py --errors LOG FILE.. what the compiler said in LOG (`-`: stdin); exit 0 if it changed a file

Only errors with one possible answer are fixed. Used by tools/port-local.sh, so the model does not
spend a round on each of them.
"""
import os
import re
import subprocess
import sys

ERROR = re.compile(r"^(?:.*?):(\d+):(\d+): error: (.*)$")


KEYWORD = re.compile(r"(return|if|while|for|try|const|var|defer|errdefer|switch|else|comptime|break|continue|pub|fn)\b")


def balanced(text):
    return all(text.count(a) == text.count(b) for a, b in ("()", "[]", "{}"))


def splat(line):
    """`[_]T{v} ** n`, gone from Zig, as `@as([n]T, @splat(v))`; None if some `**` is not of that form."""
    while "**" in line:
        m = re.search(r"\[_\]((?:\[\w+\])*[\w.]+)\{([^{}]*)\} \*\* ([\w.]+|\([^()]*\))", line)
        if not m or not m[2].strip() or not balanced(m[2]) or "," in re.sub(r"\(.*\)", "", m[2]):
            return None
        line = f"{line[:m.start()]}@as([{m[3]}]{m[1]}, @splat({m[2].strip()})){line[m.end():]}"
    return line


def divide(line, start, end):
    """The int division whose expression is the bytes start..end of line, as the builtin of Java's `/`."""
    raw = line.encode()
    head, text, tail = raw[:start].decode(), raw[start:end].decode(), raw[end:].decode()
    if not balanced(text) or re.search(r"[\"']|//", text):
        return None
    m = re.fullmatch(r"([\w.\[\]()@*]+) /= (.+)", text)
    if m:
        return f"{head}{m[1]} = @divTrunc({m[1]}, {m[2]}){tail}"
    depth, at = 0, None
    for i, c in enumerate(text):
        depth += (c in "([{") - (c in ")]}")
        # Not the wrapping operators (`+%`), nor a dereference (`p.*`).
        if depth == 0 and (c == "/" or c == "%" and text[i - 1] not in "+-*" or c == "*" and text[i - 1] != "."):
            at = i
    if at is None or text[at] != "/":
        return None
    return f"{head}@divTrunc({text[:at].strip()}, {text[at + 1:].strip()}){tail}"


def remainder(line, start, end):
    """The same for `%`, where the compiler marks only the operand that is not a constant."""
    raw = line.encode()
    head, text, tail = raw[:start].decode(), raw[start:end].decode(), raw[end:].decode()
    if not balanced(text) or re.search(r"[\"']|//", text):
        return None
    if m := re.fullmatch(r" %= (.+);", tail):
        return f"{head}{text} = @rem({text}, {m[1]});"
    if tail.startswith(" % "):
        depth, rest = 0, tail[3:]
        for i, c in enumerate(rest):
            if depth == 0 and c in " ,;)]}":
                return f"{head}@rem({text}, {rest[:i]}){rest[i:]}"
            depth += (c in "([{") - (c in ")]}")
    elif m := re.search(r"(?<![*/%] )(?<![\w.])(\d+) % $", head):
        return f"{head[:m.start()]}@rem({m[1]}, {text}){tail}"
    return None


def compiled(path, log):
    """Fixes in path the first error of each line that the compiler reported in log."""
    lines = open(path, encoding="utf-8").read().split("\n")
    seen, changed = set(), False
    for i, text in enumerate(log):
        m = re.match(re.escape(path) + r":(\d+):(\d+): error: (.*)$", text)
        if not m or int(m[1]) in seen or int(m[1]) > len(lines):
            continue
        seen.add(int(m[1]))
        row, col, msg = int(m[1]) - 1, int(m[2]) - 1, m[3]
        line, new = lines[row], None
        if i + 1 >= len(log) or log[i + 1] != line:
            continue  # the log is of another version of the file
        if (d := re.match(r"(remainder )?division with ", msg)) and i + 2 < len(log):
            if under := re.fullmatch(r" *([~^]+)", log[i + 2]):
                new = (remainder if d[1] else divide)(line, under.start(1), under.end(1))
        elif re.match(r"expected integer type, found '(f32|f64|comptime_float)'", msg) and i + 2 < len(log):
            # Java's (double) of a float: @floatFromInt(<float>) is @floatCast(<float>).
            under = re.fullmatch(r" *([~^]+)", log[i + 2])
            if under and line[:under.start(1)].endswith("@floatFromInt("):
                new = line[:under.start(1) - len("@floatFromInt(")] + "@floatCast(" + line[under.start(1):]
        elif re.match(r"expected type 'i(32|64)', found 'u\1'", msg) and line[col:].startswith("@abs("):
            new = line[:col] + "java.Math.abs(" + line[col + len("@abs("):]
        elif msg.startswith("variable of type 'comptime_int'"):
            new = re.sub(r"\bvar (\w+) = ", r"var \1: i32 = ", line, count=1)
        elif re.match(r"value of type '.*' ignored", msg):
            before = next((l.strip() for l in reversed(lines[:row]) if l.strip()), "{")
            if (re.fullmatch(r"\s*[\w@].*\);", line) and balanced(line) and not KEYWORD.match(line.strip())
                    and (before.endswith((";", "{", "}")) or before.startswith("//"))):
                new = re.sub(r"^(\s*)", r"\1_ = ", line)
        elif msg == "cannot assign to constant" and (name := re.match(r"\w+", line[col:])):
            depth = len(line) - len(line.lstrip())
            for up in range(row - 1, -1, -1):
                if re.match(r"\s*(pub |inline |export )*fn ", lines[up]):
                    break
                decl = re.match(rf"(\s*)const {name[0]}\b(?=\s*[:=])", lines[up])
                if decl and len(decl[1]) <= depth:
                    lines[up] = lines[up].replace("const ", "var ", 1)
                    changed = True
                    break
        if new and new != line:
            lines[row], changed = new, True
    if changed:
        with open(path, "w", encoding="utf-8") as f:
            f.write("\n".join(lines))
    return changed


def check(path):
    return subprocess.run(["zig", "ast-check", path], capture_output=True, text=True).stderr


def add_import(name, path, lines, missing):
    """Notes in missing the import of a class file, std or java that path uses without importing it."""
    if name in missing or lines[0].startswith("//!"):
        return False
    if name in ("std", "java"):
        missing[name] = f'const {name} = @import("{name}");'
    elif name == "oop":
        missing[name] = 'const oop = @import("java").oop;'
    elif path.startswith("src/mc/") and name[0].isupper():
        for folder, _, files in os.walk("src/mc"):
            if f"{name}.zig" in files:
                source = open(f"{folder}/{name}.zig", encoding="utf-8").read()
                inner = "" if "@This()" in source or not re.search(rf"^pub const {name}\b", source, re.M) else f".{name}"
                missing[name] = f'const {name} = @import("{os.path.relpath(f"{folder}/{name}.zig", os.path.dirname(path))}"){inner};'
    return name in missing


def fix(path, out):
    lines = open(path, encoding="utf-8").read().split("\n")
    drop, changed, missing = set(), False, {}
    # Right to left, so that columns stay valid.
    found = sorted({(int(m[1]) - 1, int(m[2]) - 1, m[3]) for m in map(ERROR.match, out.splitlines()) if m}, reverse=True)
    for row, col, msg in found:
        raw = lines[row].encode()
        before, after = raw[:col].decode(), raw[col:].decode()
        if m := re.match(r"use of undeclared identifier '(\w+)'", msg):
            changed |= add_import(m[1], path, lines, missing)
            continue
        if msg == "unused function parameter":
            new = before + re.sub(r"^(@\"[^\"]*\"|\w+)", "_", after)
        elif msg == "local variable is never mutated" and re.search(r"\bvar\s+$", before):
            new = re.sub(r"\bvar(\s+)$", r"const\1", before) + after
        elif msg.startswith("pointless discard of") and re.fullmatch(r"\s*_ = \w+;\s*(//.*)?", lines[row]):
            drop.add(row)
            changed = True
            continue
        elif msg.startswith("binary operator '*' has whitespace"):
            new = splat(lines[row]) or lines[row]
        elif msg in ("unused local constant", "unused local variable") and lines[row].endswith(";") and balanced(lines[row]):
            name = re.match(r"@\"[^\"]*\"|\w+", after)[0]
            indent = re.match(r"\s*", lines[row])[0]
            new = f"{lines[row]}\n{indent}_ = {name}; // unused: is something of the Java missing?"
        else:
            continue
        changed |= new != lines[row]
        lines[row] = new
    if changed:
        with open(path, "w", encoding="utf-8") as f:
            f.write("\n".join([*missing.values(), *(l for i, l in enumerate(lines) if i not in drop)]))
    return changed


args = sys.argv[1:]
if args[:1] == ["--errors"]:
    log = (sys.stdin if args[1] == "-" else open(args[1], encoding="utf-8")).read().splitlines()
    sys.exit(0 if any([compiled(path, log) for path in args[2:]]) else 1)
for path in sys.argv[1:]:
    out = check(path)
    for _ in range(8):
        if not out or not fix(path, out):
            break
        out = check(path)
    if out:
        print("\n".join(out.splitlines()[:24]))
