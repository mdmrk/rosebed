#!/usr/bin/env python3
"""Fixes a name clash in the fixture generators a local model wrote: java-autofix.py FILE.java...

A generator has the name of the game's class it exercises, so importing that class does not compile
and its bare name means the generator. The import goes and the bare name becomes the full one.
"""
import os
import re
import sys

for path in sys.argv[1:]:
    if not os.path.exists(path):
        continue
    name = os.path.basename(path)[:-5]
    text = open(path, encoding="utf-8").read()
    new = re.sub(rf"^import net\.minecraft\.src\.{name};[ \t]*\n", "", text, flags=re.M)
    if new == text:
        continue  # not imported: a bare name may be meant for the generator
    # Strings and comments stay; so do the generator's own declaration and names already qualified.
    token = re.compile(rf'"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*.*?\*/|(?<![\w.$])(?<!class )(?<!public ){name}(?![\w$])', re.S)
    new = token.sub(lambda m: f"net.minecraft.src.{name}" if m[0] == name else m[0], new)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
