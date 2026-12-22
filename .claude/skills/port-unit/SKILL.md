---
name: port-unit
description: Port one work unit of Minecraft b1.7.3 Java (port/units.tsv) to idiomatic, bit-faithful Zig in src/mc, with markers, fixtures and status updates. Use when asked to port a unit/class, or by tools/port-loop.sh as "/port-unit <unit>".
---

# Port one unit

Argument: a unit name from `port/units.tsv` (default: `zig build port -- next`).

Your input is the dossier `port/logs/<unit>.brief.md` (the loop puts it in the prompt; if it
is missing: `tools/port-brief.sh <unit> > port/logs/<unit>.brief.md`). It holds the rules, the method list,
the Java sources and the Zig surface of what is already ported. **Read it once and work from
it.** From the loop, the rules, the test APIs, `oop.zig` and a worked example are here, below these
steps. Do not open `root.zig`, `units.tsv`, `manifest.tsv` or the scripts: registration is automatic and the
dossier has what they say. When you need the body of a function, print that function (`grep -n -A20`), not
the file. Do not read PLAN.md or PORTING.md, do not explore the repo, and do not read big files
(fixtures, legacy code) unless a concrete question needs one. Context is the budget: every
step re-reads all of it, so take few steps. Write all the files of the unit before the first
check, make independent tool calls together, and fix every reported error before checking again.

1. Write the Zig for every method in the list (`src/mc/<folder>/<Class>.zig`).
2. Write the fixture generator and the parity test. Use the shapes named in the rules
   or in the example.
3. Mark the unit `ported`, then get green with `tools/port-check.sh <Class>...`. It registers
   the new files in both `root.zig` (and the class in the `Kind` of its root class), formats, records those fixtures and runs all the checks, with short output; do not run them one by
   one.
4. Set the final statuses as the rules say (several `mark` calls in one command) and run
   `tools/port-check.sh` once more. The loop regenerates the report.
5. Self-review: go through the checklist at the end of the rules, method by method against
   the Java in the dossier, and fix what you find.

Do not commit: the loop commits. Finish with three short lines: what was verified, what is
only ported, what is blocked and why. The last line must be `UNIT: DONE` if the tree is green
and the port faithful as far as you can tell, or `UNIT: FAIL <reason>`.
